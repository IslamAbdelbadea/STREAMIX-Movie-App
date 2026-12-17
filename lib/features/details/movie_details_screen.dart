import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_assets.dart';
import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import '../../data/library/library_repository.dart';
import '../../data/models/movie.dart';
import '../../data/models/movie_details.dart';
import '../../data/tmdb/movie_repository.dart';
import '../../widgets/actor_card.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/star_rating.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import 'movie_details_cubit.dart';

class MovieDetailsScreen extends StatefulWidget {
  const MovieDetailsScreen({super.key, required this.movie});

  final Movie movie;

  /// Opens the details screen from anywhere that shows a movie.
  static Future<void> open(BuildContext context, Movie movie) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
    );
  }

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  late final MovieDetailsCubit _cubit;
  final LibraryRepository _library = LibraryRepository.instance;

  @override
  void initState() {
    super.initState();
    _cubit = MovieDetailsCubit(MovieRepository(), widget.movie.id)..load();
    _library.recordOpened(widget.movie);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<MovieDetailsCubit, DetailsState>(
        bloc: _cubit,
        builder: (context, state) {
          final details = state.details;
          final movie = details?.movie ?? widget.movie;

          return CustomScrollView(
            slivers: [
              _BackdropAppBar(movie: movie),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _MetaLine(movie: movie),
                ),
              ),
              SliverToBoxAdapter(child: _Actions(movie: movie, trailer: details?.trailer)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: StarRating(tmdbId: movie.id),
                ),
              ),
              if (state.isLoading)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Skeleton(height: 14),
                        SizedBox(height: 8),
                        Skeleton(height: 14),
                        SizedBox(height: 8),
                        Skeleton(height: 14),
                      ],
                    ),
                  ),
                ),
              if (state.error != null)
                SliverToBoxAdapter(
                  child: ErrorView(
                    message: state.error!,
                    onRetry: _cubit.load,
                    retryLabel: LocalizationService().t('retry'),
                  ),
                ),
              if (details != null) ...[
                if (movie.overview.isNotEmpty)
                  SliverToBoxAdapter(child: _Overview(text: movie.overview)),
                if (details.cast.isNotEmpty) SliverToBoxAdapter(child: _Cast(members: details.cast)),
                if ((state.similarFromModel ?? details.similar).isNotEmpty)
                  SliverToBoxAdapter(
                    child: _Similar(
                      movies: state.similarFromModel ?? details.similar,
                      fromModel: state.similarFromModel != null,
                    ),
                  ),
              ],
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 20, 16, 32),
                  child: TmdbCredit(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BackdropAppBar extends StatelessWidget {
  const _BackdropAppBar({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final image = movie.backdropUrl(size: 'w780') ?? movie.posterUrl(size: 'w500');

    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            PosterImage(url: image, borderRadius: 0),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                    AppAssets.black,
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final facts = <String>[
      if (movie.year != null) '${movie.year}',
      if (movie.runtimeLabel != null) movie.runtimeLabel!,
      if (movie.hasVotes) '${movie.voteCount} votes',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          movie.title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppAssets.white,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.star_rounded, size: 18, color: AppAssets.primary),
            const SizedBox(width: 4),
            Text(
              movie.ratingLabel,
              style: const TextStyle(
                color: AppAssets.primary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            if (facts.isNotEmpty)
              Expanded(
                child: Text(
                  '   ·   ${facts.join('   ·   ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                ),
              ),
          ],
        ),
        if (movie.genreIds.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: Genres.names(movie.genreIds)
                .map((name) => Chip(
                      label: Text(name, style: const TextStyle(fontSize: 12)),
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                      side: BorderSide.none,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ))
                .toList(),
          ),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.movie, this.trailer});

  final Movie movie;
  final MovieVideo? trailer;

  @override
  Widget build(BuildContext context) {
    final library = LibraryRepository.instance;

    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final inWatchlist = library.isInWatchlist(movie.id);
        final isFavorite = library.isFavorite(movie.id);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: trailer == null
                        ? null
                        : () => launchUrl(
                              Uri.parse(trailer!.watchUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppAssets.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      disabledBackgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      trailer == null
                          ? LocalizationService().t('no_trailer')
                          : LocalizationService().t('watch_trailer'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _RoundAction(
                icon: inWatchlist ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                active: inWatchlist,
                tooltip: inWatchlist
                    ? LocalizationService().t('remove_from_watchlist')
                    : LocalizationService().t('add_to_watchlist'),
                onTap: () => library.toggleWatchlist(movie),
              ),
              const SizedBox(width: 8),
              _RoundAction(
                icon: isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                active: isFavorite,
                tooltip: isFavorite
                    ? LocalizationService().t('remove_from_favorites')
                    : LocalizationService().t('add_to_favorites'),
                onTap: () => library.toggleFavorite(movie),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LocalizationService().t('summary'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.55, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _Cast extends StatelessWidget {
  const _Cast({required this.members});

  final List<CastMember> members;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: LocalizationService().t('cast')),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: members.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => ActorCard(member: members[index]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Similar extends StatelessWidget {
  const _Similar({required this.movies, this.fromModel = false});

  final List<Movie> movies;
  final bool fromModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: LocalizationService().t('similar_movies'),
            actionLabel: fromModel ? LocalizationService().t('from_your_model') : null,
          ),
          SizedBox(
            height: 246,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: movies.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => MovieCard(movie: movies[index]),
            ),
          ),
        ],
      ),
    );
  }
}
