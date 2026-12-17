import 'package:flutter/material.dart';

import '../data/models/movie.dart';
import '../features/details/movie_details_screen.dart';
import 'poster_image.dart';

/// A poster with its title and key facts underneath.
///
/// The space under the poster is fixed: a two-line title and a one-line title
/// occupy the same height, so rows and grids never jump, and a long title is
/// always shown on two lines with an ellipsis rather than cut after one.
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

  static const double posterAspect = 2 / 3;
  static const double titleLineHeight = 1.35;

  /// The title style, with a line height set explicitly so two lines are a
  /// known height. Arabic ascenders and descenders are taller than Latin ones,
  /// which is why the box has to be measured rather than guessed.
  static TextStyle titleStyle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return (Theme.of(context).textTheme.bodySmall ?? const TextStyle()).copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w500,
      height: titleLineHeight,
    );
  }

  static TextStyle metaStyle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.2,
    );
  }

  /// Two lines of the title style at the current text scale.
  static double titleBoxHeight(BuildContext context) {
    final style = titleStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final size = scaler.scale(style.fontSize ?? 12);
    return (size * (style.height ?? titleLineHeight) * 2).ceilToDouble();
  }

  static double metaBoxHeight(BuildContext context) {
    final style = metaStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final size = scaler.scale(style.fontSize ?? 11);
    return (size * (style.height ?? 1.2)).ceilToDouble();
  }

  /// Total height a card needs for a given width.
  static double heightForWidth(BuildContext context, double width) =>
      width / posterAspect + 8 + metaBoxHeight(context) + 4 + titleBoxHeight(context);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap ?? () => MovieDetailsScreen.open(context, movie),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PosterImage(url: movie.posterUrl(), aspectRatio: posterAspect),
            const SizedBox(height: 8),
            if (showMeta) ...[
              SizedBox(
                height: metaBoxHeight(context),
                child: Row(
                  children: [
                    Icon(Icons.star_rounded, size: 14, color: scheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      movie.ratingLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (movie.year != null)
                      Flexible(
                        child: Text(
                          '  ·  ${movie.year}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: titleBoxHeight(context),
                child: Text(
                  movie.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  // A screen reader gets the whole title, not the clipped lines.
                  semanticsLabel: movie.title,
                  style: titleStyle(context),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
