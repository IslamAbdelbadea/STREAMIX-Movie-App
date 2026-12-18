import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';
import '../data/ratings/rating_repository.dart';

/// Five tappable stars. Tapping the current rating clears it.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.tmdbId,
    this.size = 30,
    this.showHint = true,
  });

  final int tmdbId;
  final double size;
  final bool showHint;

  @override
  Widget build(BuildContext context) {
    final repository = RatingRepository.instance;

    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final current = repository.ratingFor(tmdbId) ?? 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var star = 1; star <= RatingRepository.maxStars; star++)
                  IconButton(
                    onPressed: () => repository.setRating(tmdbId, star),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    constraints: const BoxConstraints(),
                    visualDensity: VisualDensity.compact,
                    tooltip: LocalizationService().t('rate_n_stars').replaceFirst('%n', '$star'),
                    icon: Icon(
                      star <= current ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: size,
                      // An unrated star is a control the person is meant to see and
                      // hit, so it takes the readable variant colour: the
                      // outline tone is a 1.3:1 hairline in both themes.
                      color: star <= current
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (showHint)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        current == 0
                            ? LocalizationService().t('rate_it')
                            : '${LocalizationService().t('your_rating')}: $current/5',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
