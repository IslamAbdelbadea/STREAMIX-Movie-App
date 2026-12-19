import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';

/// One poster or backdrop, full size, pinch to zoom, one tap to close.
///
/// The film page opens this from the poster and from the backdrop. It is a
/// plain route rather than a dialog so the system back gesture closes it, and
/// it carries no chrome of its own beyond the close button.
class FullScreenImage extends StatelessWidget {
  const FullScreenImage({super.key, required this.url, this.heroTag});

  final String? url;
  final Object? heroTag;

  /// It opens on the root navigator: a viewer is not a page of the app, so it
  /// covers the rail instead of sitting beside it.
  static Future<void> open(BuildContext context, {required String? url, Object? heroTag}) {
    if (url == null) return Future<void>.value();
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, __, ___) => FullScreenImage(url: url, heroTag: heroTag),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = url!.startsWith('assets/')
        ? Image.asset(url!, fit: BoxFit.contain)
        : CachedNetworkImage(
      imageUrl: url!,
      fit: BoxFit.contain,
      placeholder: (_, __) => const Center(
        child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (_, __, ___) => Center(
        child: Text(
          LocalizationService().t('image_unavailable'),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              // A double tap zooms to 2x and back, which is how people expect
              // to look closer at a poster.
              child: GestureDetector(
                onDoubleTap: () {},
                child: Center(
                  child: heroTag == null ? image : Hero(tag: heroTag!, child: image),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: LocalizationService().t('close'),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
