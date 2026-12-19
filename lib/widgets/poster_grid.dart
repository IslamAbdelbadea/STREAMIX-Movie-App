import 'package:flutter/material.dart';

import '../data/models/movie.dart';
import 'movie_card.dart';
import 'skeleton.dart';
import 'delayed_skeleton.dart';

/// A poster grid that sizes its cells from the real column width.
///
/// A fixed aspect ratio is what cut long titles in half: the cell was shorter
/// than the card. Here the row height comes from [MovieCard.heightForWidth],
/// so every cell fits the poster plus two lines of title on any screen.
class PosterGrid extends StatelessWidget {
  const PosterGrid({
    super.key,
    required this.movies,
    this.onTapMovie,
    this.onLongPressMovie,
    this.selectedIds = const <int>{},
    this.controller,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
    this.maxCrossAxisExtent = 150,
    this.spacing = 12,
    this.skeletonCount = 0,
    this.physics,
    this.shrinkWrap = false,
  });

  final List<Movie> movies;
  final void Function(Movie movie)? onTapMovie;
  final void Function(Movie movie)? onLongPressMovie;

  /// Films drawn with a check and a tint while they are part of a selection.
  final Set<int> selectedIds;
  final ScrollController? controller;
  final EdgeInsets padding;
  final double maxCrossAxisExtent;
  final double spacing;
  final int skeletonCount;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - padding.horizontal;
        final columns = ((available + spacing) / (maxCrossAxisExtent + spacing))
            .ceil()
            .clamp(2, 8);
        final cellWidth = (available - spacing * (columns - 1)) / columns;
        final cellHeight = MovieCard.heightForWidth(context, cellWidth);

        final grid = GridView.builder(
          controller: controller,
          physics: physics,
          shrinkWrap: shrinkWrap,
          padding: padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: cellHeight,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 16,
          ),
          itemCount: movies.length + skeletonCount,
          itemBuilder: (context, index) {
            if (index >= movies.length) {
              return const Skeleton(borderRadius: 14);
            }
            final movie = movies[index];
            return MovieCard(
              movie: movie,
              width: cellWidth,
              selected: selectedIds.contains(movie.id),
              onTap: onTapMovie == null ? null : () => onTapMovie!(movie),
              onLongPress: onLongPressMovie == null
                  ? null
                  : () => onLongPressMovie!(movie),
            );
          },
        );

        // A grid of placeholders that appears for 80 ms reads as a flash of
        // broken layout. The same beat the other screens wait keeps it quiet.
        return movies.isEmpty && skeletonCount > 0
            ? DelayedSkeleton(child: grid)
            : grid;
      },
    );
  }
}
