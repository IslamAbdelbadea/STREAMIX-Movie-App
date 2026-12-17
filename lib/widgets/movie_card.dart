import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../data/models/movie.dart';
import '../features/details/movie_details_screen.dart';
import 'poster_image.dart';

/// A poster with its title and key facts underneath.
class MovieCard extends StatelessWidget {
  const MovieCard({
    super.key,
    required this.movie,
    this.width = 132,
    this.showMeta = true,
    this.onTap,
  });

  final Movie movie;
  final double width;
  final bool showMeta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap ?? () => MovieDetailsScreen.open(context, movie),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PosterImage(url: movie.posterUrl(), aspectRatio: 2 / 3),
            const SizedBox(height: 8),
            if (showMeta) ...[
              Row(
                children: [
                  const Icon(Icons.star_rounded, size: 14, color: AppAssets.primary),
                  const SizedBox(width: 4),
                  Text(
                    movie.ratingLabel,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppAssets.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (movie.year != null)
                    Text(
                      '  ·  ${movie.year}',
                      style: textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                movie.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
