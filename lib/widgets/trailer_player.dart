import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../core/localization/localization_service.dart';
import '../data/models/movie_details.dart';

/// What a playing video tells the player about itself.
enum TrailerEvent { error }

/// The part of YouTube the player depends on, narrowed to what it uses, so the
/// failure path can be driven in a test without an iframe.
abstract class TrailerHandle {
  Stream<TrailerEvent> get events;
  Widget view(BuildContext context);
  void dispose();
}

typedef TrailerHandleFactory = TrailerHandle Function(MovieVideo video);

/// The player vars every embed uses.
///
/// In youtube_player_iframe 5.x this single `origin` value is the page origin,
/// the iframe host and the player vars at once. YouTube refuses an embed whose
/// page claims to be youtube.com - error 152, which is what the package's
/// default produced for every video inside the app - and refuses one with no
/// origin at all (153). youtube-nocookie is a real YouTube host that is not
/// youtube.com, so the page has an origin YouTube accepts and the iframe still
/// loads from YouTube. Moving to the package's 6.x line splits these two and
/// lets the origin be the app's own id instead.
const trailerPlayerParams = YoutubePlayerParams(
  showFullscreenButton: true,
  mute: true,
  playsInline: true,
  showVideoAnnotations: false,
  // rel=0: no unrelated videos offered when this one ends.
  strictRelatedVideos: true,
  enableJavaScript: true,
  origin: 'https://www.youtube-nocookie.com',
);

/// The real thing: an embedded YouTube iframe.
class YoutubeTrailerHandle implements TrailerHandle {
  YoutubeTrailerHandle(MovieVideo video)
      : _controller = YoutubePlayerController.fromVideoId(
          videoId: video.key,
          autoPlay: true,
          params: trailerPlayerParams,
        ) {
    _subscription = _controller.listen((value) {
      if (value.error != YoutubeError.none && !_events.isClosed) {
        _events.add(TrailerEvent.error);
      }
    });
  }

  final YoutubePlayerController _controller;
  final StreamController<TrailerEvent> _events = StreamController<TrailerEvent>.broadcast();
  StreamSubscription<YoutubePlayerValue>? _subscription;

  @override
  Stream<TrailerEvent> get events => _events.stream;

  @override
  Widget view(BuildContext context) => YoutubePlayer(controller: _controller);

  @override
  void dispose() {
    _subscription?.cancel();
    _events.close();
    _controller.close();
  }
}

/// Whether the embedded player exists on this platform.
///
/// youtube_player_iframe is built on webview_flutter, which ships for android,
/// ios, macos and the web. On windows and linux there is no player at all, so
/// those builds hand the trailer to the system browser instead of mounting an
/// iframe that cannot exist.
bool trailerPlaysInline() {
  if (kIsWeb) return true;
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return true;
    default:
      return false;
  }
}

/// Plays a YouTube trailer inside the film screen.
///
/// Nothing leaves the app and nothing starts on its own: the poster is shown
/// first, and tapping play swaps in the embedded player in the same place,
/// muted. If a video refuses to play embedded - the owner disabled embedding,
/// or it is region locked - the next candidate is tried automatically. When
/// none of them play, the poster comes back with one way out: watch it on
/// YouTube.
class TrailerPlayer extends StatefulWidget {
  const TrailerPlayer({
    super.key,
    required this.videos,
    this.posterUrl,
    this.handleFactory,
  });

  /// Candidates, best first. Usually [MovieDetails.trailerCandidates].
  final List<MovieVideo> videos;

  /// The film's own poster, used behind the play button and in the fallback.
  final String? posterUrl;

  /// Test seam. Production always uses [YoutubeTrailerHandle].
  final TrailerHandleFactory? handleFactory;

  @override
  State<TrailerPlayer> createState() => _TrailerPlayerState();
}

class _TrailerPlayerState extends State<TrailerPlayer> {
  TrailerHandle? _handle;
  StreamSubscription<TrailerEvent>? _events;
  int _index = 0;
  bool _exhausted = false;

  MovieVideo get _video => widget.videos[_index];

  TrailerHandle _create(MovieVideo video) =>
      (widget.handleFactory ?? YoutubeTrailerHandle.new)(video);

  void _play() {
    if (widget.videos.isEmpty) return;
    // No player on this platform: the trailer opens where it can play.
    if (!trailerPlaysInline()) {
      _openOnYoutube(_video);
      return;
    }
    _open(_index);
  }

  void _open(int index) {
    final handle = _create(widget.videos[index]);
    setState(() {
      _index = index;
      _handle = handle;
      _exhausted = false;
    });
    _events = handle.events.listen((event) {
      if (event == TrailerEvent.error) _onError();
    });
  }

  /// A video failed. Try the next one; if there is none, show the way out.
  void _onError() {
    _release();
    final next = _index + 1;
    if (next < widget.videos.length) {
      _open(next);
      return;
    }
    setState(() {
      _handle = null;
      _exhausted = true;
    });
  }

  void _release() {
    _events?.cancel();
    _events = null;
    _handle?.dispose();
    _handle = null;
  }

  void _stop() {
    _release();
    setState(() {});
  }

  Future<void> _openOnYoutube(MovieVideo video) async {
    await launchUrl(Uri.parse(video.watchUrl), mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final handle = _handle;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: _exhausted
            ? _fallback(context)
            : handle != null
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      handle.view(context),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Material(
                          color: Colors.black54,
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
                            onPressed: _stop,
                            tooltip: LocalizationService().t('close'),
                          ),
                        ),
                      ),
                    ],
                  )
                : _posterWithPlay(context),
      ),
    );
  }

  Widget _posterWithPlay(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: _play,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _poster(context),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black54],
              ),
            ),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
              child: Icon(Icons.play_arrow_rounded, size: 30, color: scheme.onPrimary),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 10,
            child: Text(
              // The video's own name comes from TMDb in English ("Final
              // Trailer"), which is a Latin label on an Arabic page. The card
              // says what it is in the reader's language instead; the kind of
              // trailer is not worth a second script.
              LocalizationService().isArabic
                  ? LocalizationService().t('trailer')
                  : (_video.name.isEmpty
                      ? LocalizationService().t('trailer')
                      : _video.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Every video failed: the poster, one honest line, one way out.
  Widget _fallback(BuildContext context) {
    final video = _video;

    return Stack(
      fit: StackFit.expand,
      children: [
        _poster(context),
        const ColoredBox(color: Colors.black54),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.movie_outlined, color: Colors.white70, size: 26),
              const SizedBox(height: 8),
              Text(
                LocalizationService().t('trailer_unavailable'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _openOnYoutube(video),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(LocalizationService().t('watch_on_youtube')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _poster(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final poster = widget.posterUrl;

    if (poster == null) {
      return CachedNetworkImage(
        imageUrl: 'https://img.youtube.com/vi/${_video.key}/hqdefault.jpg',
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => ColoredBox(color: scheme.surfaceContainerHighest),
      );
    }

    if (poster.startsWith('assets/')) {
      return Image.asset(poster, fit: BoxFit.cover);
    }

    return CachedNetworkImage(
      imageUrl: poster,
      fit: BoxFit.cover,
      errorWidget: (_, __, ___) => ColoredBox(color: scheme.surfaceContainerHighest),
    );
  }
}
