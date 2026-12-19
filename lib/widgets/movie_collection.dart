import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';
import '../core/view_mode.dart';
import '../data/models/movie.dart';
import 'movie_list_tile.dart';
import 'poster_grid.dart';
import 'delayed_skeleton.dart';
import 'skeleton.dart';

/// A collection of films drawn in whichever layout the person chose.
///
/// One widget for both shapes keeps every screen on the same setting: search
/// results, a genre, the watchlist and a person's films all change together,
/// instead of each screen growing its own switch.
class MovieCollection extends StatelessWidget {
  const MovieCollection({
    super.key,
    required this.movies,
    this.onTapMovie,
    this.onLongPressMovie,
    this.selectedIds = const <int>{},
    this.controller,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
    this.physics,
    this.shrinkWrap = false,
    this.skeletonCount = 0,
    this.spacing = 12,
    this.maxCrossAxisExtent = 150,
  });

  final List<Movie> movies;
  final void Function(Movie movie)? onTapMovie;
  final void Function(Movie movie)? onLongPressMovie;
  final Set<int> selectedIds;
  final ScrollController? controller;
  final EdgeInsets padding;
  final ScrollPhysics? physics;
  final bool shrinkWrap;
  final int skeletonCount;
  final double spacing;
  final double maxCrossAxisExtent;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CollectionView>(
      valueListenable: ViewModeService().notifier,
      builder: (context, view, _) {
        if (view == CollectionView.grid) {
          return PosterGrid(
            movies: movies,
            onTapMovie: onTapMovie,
            onLongPressMovie: onLongPressMovie,
            selectedIds: selectedIds,
            controller: controller,
            padding: padding,
            physics: physics,
            shrinkWrap: shrinkWrap,
            skeletonCount: skeletonCount,
            spacing: spacing,
            maxCrossAxisExtent: maxCrossAxisExtent,
          );
        }

        if (movies.isEmpty && skeletonCount > 0) {
          // One placeholder per row, shaped like the row it stands in for,
          // behind the same short beat the rest of the app waits.
          return DelayedSkeleton(
            child: ListView.separated(
              controller: controller,
              physics: physics,
              shrinkWrap: shrinkWrap,
              padding: padding,
              itemCount: skeletonCount,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) => const _TileSkeleton(),
            ),
          );
        }

        return ListView.separated(
          controller: controller,
          physics: physics,
          shrinkWrap: shrinkWrap,
          padding: padding,
          itemCount: movies.length + skeletonCount,
          separatorBuilder: (_, __) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            if (index >= movies.length) {
              return const _TileSkeleton();
            }
            final movie = movies[index];
            return MovieListTile(
              movie: movie,
              selected: selectedIds.contains(movie.id),
              onTap: onTapMovie == null ? null : () => onTapMovie!(movie),
              onLongPress:
                  onLongPressMovie == null ? null : () => onLongPressMovie!(movie),
            );
          },
        );
      },
    );
  }
}

/// The switch itself: one icon button that flips the layout everywhere.
class CollectionViewToggle extends StatelessWidget {
  const CollectionViewToggle({super.key, this.iconColor});

  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    return ValueListenableBuilder<CollectionView>(
      valueListenable: ViewModeService().notifier,
      builder: (context, view, _) {
        final isList = view == CollectionView.list;
        return IconButton(
          // The icon shows what you get, the tooltip says what tapping does.
          icon: Icon(
            isList ? Icons.grid_view_rounded : Icons.view_list_rounded,
            color: iconColor ?? Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          tooltip: isList ? t.t('show_as_grid') : t.t('show_as_list'),
          onPressed: () => ViewModeService().toggle(),
        );
      },
    );
  }
}

/// The shape of a list row while its film is on its way: the poster box and
/// the two lines of text, not a blank block.
class _TileSkeleton extends StatelessWidget {
  const _TileSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Skeleton(width: 60, height: 90, borderRadius: 8),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                const Skeleton(height: 14, width: 180),
                const SizedBox(height: 8),
                const Skeleton(height: 11, width: 110),
                const SizedBox(height: 8),
                Skeleton(height: 10, width: 70, borderRadius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
