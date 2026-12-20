import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_assets.dart';
import '../../core/localization/localization_service.dart';
import '../../data/models/movie.dart';
import '../../data/ratings/rating_repository.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../core/view_mode.dart';
import '../../widgets/localized_poster.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/movie_collection.dart';
import '../../widgets/movie_list_tile.dart';
import '../../widgets/wordmark.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/rating_label.dart';
import '../../widgets/section_header.dart';
import '../../widgets/delayed_skeleton.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../browse/browse_cubit.dart';
import '../browse/browse_tab.dart';
import '../details/movie_details_screen.dart';
import '../plays/plays_screen.dart';
import 'home_cubit.dart';
import 'recommendations_cubit.dart';
import '../assistant/assistant_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with SensitiveContentAware<HomeTab> {
  late final HomeCubit _cubit;
  late final RecommendationsCubit _recommendations;
  final RatingRepository _ratings = RatingRepository.instance;

  @override
  void initState() {
    super.initState();
    final repository = Services.movie;
    _cubit = HomeCubit(repository)..load();
    _recommendations = RecommendationsCubit(repository, _ratings)..refresh();
    _ratings.addListener(_onRatingsChanged);
  }

  void _onRatingsChanged() {
    _recommendations.refresh();
  }

  /// Every row on this page is judged by the filter, so a change to it reloads
  /// the feed rather than leaving the old rows up.
  @override
  void onSensitiveContentChanged() {
    _cubit.load(refresh: true);
    _recommendations.refresh();
  }

  @override
  void dispose() {
    _ratings.removeListener(_onRatingsChanged);
    _recommendations.close();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      bloc: _cubit,
      builder: (context, state) {
        if (state is HomeLoading) {
          return const DelayedSkeleton(child: _HomeSkeleton());
        }
        if (state is HomeFailure) {
          return ErrorView(
            message: state.message,
            onRetry: () => _cubit.load(),
            retryLabel: LocalizationService().t('retry'),
          );
        }

        final ready = state as HomeReady;
        return AppContent(
          centered: false,
          child: RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
            onRefresh: () => _cubit.load(refresh: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                const SliverToBoxAdapter(child: _HomeHeader()),
                SliverToBoxAdapter(
                    child: _HeroCarousel(movies: ready.feed.trending)),
                SliverToBoxAdapter(
                  child:
                      BlocBuilder<RecommendationsCubit, RecommendationsState>(
                    bloc: _recommendations,
                    builder: (context, state) {
                      if (state.isLoading && !state.hasMovies) {
                        return const Padding(
                          padding:
                              EdgeInsets.only(top: 18, left: 16, right: 16),
                          child: Skeleton(height: 24, width: 180),
                        );
                      }
                      final hasRows =
                          state.fromRatings.isNotEmpty || state.nearYourLikes.isNotEmpty;
                      if (!hasRows) return const SizedBox.shrink();
                      return Column(
                        children: [
                          if (state.fromRatings.isNotEmpty)
                            _MovieRow(
                              title: LocalizationService().t('from_your_ratings'),
                              movies: state.fromRatings,
                              prewarm: true,
                            ),
                          if (state.nearYourLikes.isNotEmpty)
                            _MovieRow(
                              title: LocalizationService().t('close_to_your_likes'),
                              movies: state.nearYourLikes,
                              prewarm: true,
                            ),
                        ],
                      );
                    },
                  ),
                ),
                if (ready.feed.trending.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _MovieRow(
                      title: LocalizationService().t('trending'),
                      movies: ready.feed.trending,
                      prewarm: true,
                      onSeeAll: () => _open(
                        context,
                        const BrowseSource.trending(),
                        LocalizationService().t('trending'),
                      ),
                    ),
                  ),
                if (ready.feed.topRated.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _MovieRow(
                      title: LocalizationService().t('top_rated'),
                      movies: ready.feed.topRated,
                      onSeeAll: () => _open(
                        context,
                        const BrowseSource.topRated(),
                        LocalizationService().t('top_rated'),
                      ),
                    ),
                  ),
                // The all-time list above and this one are a pair: most recent
                // first, so a 2026 app does not open on a list of 1994 films.
                SliverToBoxAdapter(
                  child: BlocBuilder<RecommendationsCubit, RecommendationsState>(
                    bloc: _recommendations,
                    builder: (context, state) {
                      if (state.recentTopRated.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return _MovieRow(
                        title: LocalizationService().t('recent_top_rated'),
                        movies: state.recentTopRated,
                        prewarm: true,
                      );
                    },
                  ),
                ),
                if (ready.feed.plays.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _MovieRow(
                      title: LocalizationService().t('plays'),
                      movies: ready.feed.plays,
                      onSeeAll: () => PlaysScreen.open(context),
                    ),
                  ),
                for (final row in ready.feed.rows)
                  SliverToBoxAdapter(
                    child: _MovieRow(
                      title: row.title,
                      movies: row.movies,
                      onSeeAll: () => _open(
                          context, BrowseSource.genre(row.genreId), row.title),
                    ),
                  ),
                const SliverToBoxAdapter(child: _AttributionFooter()),
              ],
            ),
          ),
        );
      },
    );
  }

  void _open(BuildContext context, BrowseSource source, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => BrowseTab(source: source, title: title)),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          // The rail carries the brand once there is a rail; a second wordmark
          // next to it just says the same thing twice.
          if (!Window.of(context).usesNavigationRail)
            StreamixWordmark(
              markSize: 30,
              gap: 10,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
            ),
          const Spacer(),
          // The assistant lives here because Home is where someone starts
          // when they do not know what to watch, which is the only moment
          // they would ask.
          IconButton(
            tooltip: LocalizationService().t('assistant_title'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AssistantScreen()),
            ),
            icon: Icon(
              Icons.auto_awesome_outlined,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const CollectionViewToggle(),
        ],
      ),
    );
  }
}

class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel({required this.movies});

  final List<Movie> movies;

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.88);
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.movies.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: Window.of(context).heroHeight,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.movies.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                final movie = widget.movies[index];
                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: _HeroCard(movie: movie),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.movies.length, (i) {
              final active = i == _index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: active ? 18 : 6,
                decoration: BoxDecoration(
                  color: active ? AppAssets.primary : Colors.white24,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => MovieDetailsScreen.open(context, movie),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PosterImage(
              url: movie.backdropUrl(size: 'w1280') ??
                  movie.posterUrl(size: 'w780'),
              borderRadius: 0,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    AppAssets.black.withValues(alpha: 0.55),
                    AppAssets.black.withValues(alpha: 0.95),
                  ],
                  stops: const [0.35, 0.7, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movie.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // The hero sits on artwork behind a dark scrim, so its
                    // text stays light in both themes.
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      RatingLabel(
                        label: movie.ratingLabel,
                        starSize: 16,
                        onArtwork: true,
                        textStyle: const TextStyle(fontSize: 13),
                      ),
                      if (movie.year != null)
                        Flexible(
                          child: Text(
                            '  ·  ${movie.year}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                        ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          LocalizationService().t('trending'),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovieRow extends StatefulWidget {
  const _MovieRow({
    required this.title,
    required this.movies,
    this.onSeeAll,
    this.prewarm = false,
  });

  final String title;
  final List<Movie> movies;
  final VoidCallback? onSeeAll;

  /// Whether this row is on the first screenful. Only those learn their Arabic
  /// posters ahead of time; the rows below let their cards ask when they are
  /// built, so a cold start does not open eighty requests at once.
  final bool prewarm;

  @override
  State<_MovieRow> createState() => _MovieRowState();
}

class _MovieRowState extends State<_MovieRow> {
  @override
  void initState() {
    super.initState();
    if (widget.prewarm && LocalizationService().isArabic) {
      LocalizedPoster.prewarm(widget.movies.map((movie) => movie.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final movies = widget.movies;
    final onSeeAll = widget.onSeeAll;
    final size = Window.of(context);
    final cardWidth = size.rowCardWidth;

    // The shelves are horizontal only in the poster layout. In the row layout
    // home follows the same choice as every other list in the app, so a person
    // who picked rows does not meet a wall of tiles on the first screen.
    return ValueListenableBuilder<CollectionView>(
      valueListenable: ViewModeService().notifier,
      builder: (context, view, _) {
        final asRows = view == CollectionView.list;
        return Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: size.gutter),
                child: SectionHeader(
                  title: title,
                  onSeeAll: onSeeAll,
                  actionLabel: LocalizationService().t('see_more'),
                ),
              ),
              if (asRows)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: size.gutter - 4),
                  child: Column(
                    children: [
                      for (final movie in movies) MovieListTile(movie: movie),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: MovieCard.heightForWidth(context, cardWidth) + 8,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: size.gutter),
                    itemCount: movies.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) =>
                        MovieCard(movie: movies[index], width: cardWidth),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AttributionFooter extends StatelessWidget {
  const _AttributionFooter();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 28, 16, 28),
      child: TmdbCredit(),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const Skeleton(height: 380, borderRadius: 18),
        const SizedBox(height: 24),
        const Skeleton(width: 140, height: 20),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) =>
                const Skeleton(width: 120, height: 180, borderRadius: 14),
          ),
        ),
        const SizedBox(height: 24),
        const Skeleton(width: 120, height: 20),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) =>
                const Skeleton(width: 120, height: 180, borderRadius: 14),
          ),
        ),
      ],
    );
  }
}
