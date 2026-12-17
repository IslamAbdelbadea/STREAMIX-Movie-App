import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/localization/localization_service.dart';
import '../data/models/movie_details.dart';

/// Plays a YouTube trailer inside the film screen.
///
/// Nothing leaves the app: the poster is shown first, and tapping play swaps in
/// an embedded player in the same place. Close puts the poster back.
class TrailerPlayer extends StatefulWidget {
  const TrailerPlayer({super.key, required this.video});

  final MovieVideo video;

  @override
  State<TrailerPlayer> createState() => _TrailerPlayerState();
}

class _TrailerPlayerState extends State<TrailerPlayer> {
  WebViewController? _controller;
  bool _playing = false;

  void _play() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadRequest(Uri.parse(
        'https://www.youtube.com/embed/${widget.video.key}'
        '?autoplay=1&playsinline=1&rel=0&modestbranding=1',
      ));
    setState(() {
      _controller = controller;
      _playing = true;
    });
  }

  void _stop() {
    setState(() {
      _controller = null;
      _playing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: _playing && _controller != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  WebViewWidget(controller: _controller!),
                  Positioned(
                    top: 8,
                    right: 8,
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
