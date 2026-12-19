import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';
import '../core/localization/title_script.dart';
import '../core/theme/app_theme.dart';
import '../data/models/movie.dart';
import '../features/details/movie_details_screen.dart';
import 'localized_poster.dart';
import 'rating_label.dart';
import 'bidi_text.dart';
import 'movie_card.dart';

/// One film as a row: poster on the leading edge, then its title, its facts and
/// the first two lines of its overview.
///
/// This is the other half of the grid/list choice. It shows more of a film than
/// a tile can, which is the reason to offer it, and it uses the same poster
/// widget so Arabic artwork still applies.
class MovieListTile extends StatelessWidget {
  const MovieListTile({
    super.key,
    required this.movie,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.note,
  });

  final Movie movie;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  /// A line that is not the overview, such as the role someone played. It is
  /// only used when the film has no overview of its own.
  final String? note;

  static const double posterWidth = 68;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final note = movie.overview.trim().isNotEmpty
        ? movie.overview.trim()
        : (this.note ?? '').trim();

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap ?? () => MovieDetailsScreen.open(context, movie),
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: posterWidth,
              child: Stack(
                children: [
                  LocalizedPoster(
                    movie: movie,
                    borderRadius: AppRadius.sm,
                    aspectRatio: MovieCard.posterAspect,
                  ),
                  if (selected)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          color: scheme.primary.withValues(alpha: 0.22),
                          border: Border.all(color: scheme.primary, width: 2),
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.topEnd,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(Icons.check_circle_rounded,
                                size: 18, color: scheme.primary),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayTitle(movie.title, movie.originalTitle,
                            arabic: LocalizationService().isArabic) ??
                        movie.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    semanticsLabel: displayTitle(movie.title, movie.originalTitle,
                            arabic: LocalizationService().isArabic) ??
                        movie.title,
                    style: MovieCard.titleStyle(context).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _Meta(movie: movie),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    BidiText(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final style = MovieCard.metaStyle(context);
    final parts = <String>[
      if (movie.year != null) '${movie.year}',
      if (movie.runtimeLabel != null) movie.runtimeLabel!,
    ];

    return Row(
      children: [
        RatingLabel(label: movie.ratingLabel),
        if (parts.isNotEmpty)
          Expanded(
            child: Text(
              '  ·  ${parts.join(' · ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
      ],
    );
  }
}
