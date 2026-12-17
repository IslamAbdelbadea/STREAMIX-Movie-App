import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../core/localization/localization_service.dart';
import '../data/models/movie_details.dart';

/// Plays a YouTube trailer inside the film screen.
///
/// Nothing leaves the app and nothing starts on its own: the poster is shown
/// first, and tapping play swaps in the embedded player in the same place,
/// muted. Close puts the poster back and stops playback.
class TrailerPlayer extends StatefulWidget {
  const TrailerPlayer({super.key, required this.video});

  final MovieVideo video;

  @override
  State<TrailerPlayer> createState() => _TrailerPlayerState();
}

class _TrailerPlayerState extends State<TrailerPlayer> {
  YoutubePlayerController? _controller;

  void _play() {
    setState(() {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: widget.video.key,
        autoPlay: false,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          mute: true,
          playsInline: true,
          showVideoAnnotations: false,
          strictRelatedVideos: true,
        ),
      );
    });
  }

  void _stop() {
    _controller?.close();
    setState(() => _controller = null);
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = _controller;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: controller != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  YoutubePlayer(controller: controller),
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
            : GestureDetector(
                onTap: _play,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl:
                          'https://img.youtube.com/vi/${widget.video.key}/hqdefault.jpg',
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) =>
                          ColoredBox(color: scheme.surfaceContainerHighest),
                    ),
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
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.play_arrow_rounded, size: 30, color: scheme.onPrimary),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 10,
                      child: Text(
                        widget.video.name.isEmpty
                            ? LocalizationService().t('trailer')
                            : widget.video.name,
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
              ),
      ),
    );
  }
}
