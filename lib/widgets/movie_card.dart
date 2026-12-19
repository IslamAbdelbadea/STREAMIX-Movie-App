import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';
import '../core/localization/title_script.dart';
import '../data/models/movie.dart';
import '../features/details/movie_details_screen.dart';
import 'localized_poster.dart';
import 'rating_label.dart';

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
    this.onLongPress,
    this.selected = false,
  });

  final Movie movie;
  final double width;
  final bool showMeta;
  final VoidCallback? onTap;

  /// Long press starts a selection; the grid decides what that means.
  final VoidCallback? onLongPress;

  /// Drawn with a check and a tint while the card is part of a selection.
  final bool selected;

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
    // A title in a script nobody on this page can read falls back to the
    // original when that one is readable; the rows drop a card when neither is.
    final title = displayTitle(
          movie.title,
          movie.originalTitle,
          arabic: LocalizationService().isArabic,
        ) ??
        movie.title;

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap ?? () => MovieDetailsScreen.open(context, movie),
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                LocalizedPoster(movie: movie, aspectRatio: posterAspect),
                if (selected)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: scheme.primary.withValues(alpha: 0.22),
                        border: Border.all(color: scheme.primary, width: 2),
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.topEnd,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(Icons.check_circle_rounded,
                              size: 22, color: scheme.primary),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (showMeta) ...[
              SizedBox(
                height: metaBoxHeight(context),
                child: Row(
                  children: [
                    RatingLabel(label: movie.ratingLabel),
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
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  // A screen reader gets the whole title, not the clipped lines.
                  semanticsLabel: title,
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
