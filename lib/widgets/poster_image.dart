import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import 'skeleton.dart';

/// A rounded network image with a placeholder that does not jump around.
class PosterImage extends StatelessWidget {
  const PosterImage({
    super.key,
    required this.url,
    this.borderRadius = 14,
    this.fit = BoxFit.cover,
    this.aspectRatio,
  });

  final String? url;
  final double borderRadius;
  final BoxFit fit;
  final double? aspectRatio;

  @override
  Widget build(BuildContext context) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: _buildImage(),
    );
    if (aspectRatio == null) return image;
    return AspectRatio(aspectRatio: aspectRatio!, child: image);
  }

  Widget _buildImage() {
    final source = url;
    if (source == null) return const _PosterFallback();

    return CachedNetworkImage(
      imageUrl: source,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 220),
      placeholder: (context, _) => const Skeleton(),
      errorWidget: (context, _, __) => const _PosterFallback(),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppAssets.gray,
      alignment: Alignment.center,
      child: const Icon(Icons.movie_outlined, color: Colors.white24, size: 28),
    );
  }
}
