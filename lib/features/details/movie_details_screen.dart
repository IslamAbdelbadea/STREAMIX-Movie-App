import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import 'series_episodes.dart';
import '../../data/library/library_repository.dart';
import '../../data/models/movie.dart';
import '../../data/models/keyword.dart';
import '../../data/models/movie_details.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/view_mode.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/back_arrow.dart';
import '../browse/keyword_screen.dart';
import '../../widgets/delayed_skeleton.dart';
import '../shell/home_shell.dart';
import '../../widgets/actor_card.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/movie_list_tile.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/rating_label.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/star_rating.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../../widgets/full_screen_image.dart';
import '../../widgets/trailer_player.dart';
import '../../widgets/watch_providers_row.dart';
import 'movie_details_cubit.dart';

class MovieDetailsScreen extends StatefulWidget {
  const MovieDetailsScreen({super.key, required this.movie, this.isTv = false});

  final Movie movie;
  final bool isTv;

  /// Opens the details screen from anywhere that shows a movie.
  static Future<void> open(BuildContext context, Movie movie, {bool isTv = false}) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie, isTv: isTv)),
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
    _cubit = MovieDetailsCubit(Services.movie, widget.movie.id, isTv: widget.isTv)..load();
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

          if (state.hiddenByFilter) {
            return AppContent(maxWidth: 760, child: _HiddenByFilter(movie: movie));
          }

          // A pushed route: the shell's rail is not drawn under it, so there is
          // nothing for a rail inset to line up with. The column centres in the
          // window instead of hugging one edge with empty navy beside it.
          return AppContent(
            maxWidth: 760,
            child: CustomScrollView(
            slivers: [
              _BackdropAppBar(movie: movie),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _FilmHeader(
                    movie: movie,
                    isTv: widget.isTv,
                    actions: _Actions(movie: movie),
                  ),
                ),
              ),
              if (details != null && details.videos.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Align(
                      // A 16:9 card the width of a tablet is a wall of video,
                      // so it caps - but it lines up with the poster and the
                      // summary rather than floating in the middle.
                      alignment: AlignmentDirectional.centerStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: TrailerPlayer(
                          videos: details.trailerCandidates,
                          posterUrl: movie.posterUrl(size: 'w780'),
                        ),
                      ),
                    ),
                  ),
                ),
              if (details != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 22),
                    child: _ProvidersSection(
                      state: state,
                      movie: movie,
                      onRetry: _cubit.reloadProviders,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: StarRating(tmdbId: movie.id),
                ),
              ),
              if (state.isLoading)
                const SliverToBoxAdapter(
                  child: DelayedSkeleton(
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
                if (details.keywords.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _KeywordChips(keywords: details.keywords, isTv: widget.isTv),
                  ),
                if (details.seasons.isNotEmpty)
                  SliverToBoxAdapter(
                    child: SeriesEpisodes(tvId: movie.id, seasons: details.seasons),
                  ),
                if (details.collectionId != null)
                  SliverToBoxAdapter(
                    child: CollectionRow(
                      collectionId: details.collectionId!,
                      currentMovieId: movie.id,
                    ),
                  ),
                if (details.cast.isNotEmpty) SliverToBoxAdapter(child: _Cast(members: details.cast)),
                if ((state.similarFromModel ?? details.similar).isNotEmpty)
                  SliverToBoxAdapter(
                    child: _Similar(
                      movies: similarRow(
                        same: state.similarFromModel ?? details.similar,
                        cross: details.crossKind,
                      ),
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
            ),
          );
        },
      ),
    );
  }
}

/// What a title the content filter hides opens to, so a link, a search result
/// or a filmography entry can never bypass the setting.
class _HiddenByFilter extends StatelessWidget {
  const _HiddenByFilter({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: AppBackButton(fallbackRoute: MainScreen.routeName),
            ),
          ],
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(AppIcons.shield, size: 40, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(
                    t.t('hidden_by_filter'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t.t('hidden_by_filter_note'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BackdropAppBar extends StatelessWidget {
  const _BackdropAppBar({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    final image = movie.backdropUrl(size: 'w1280') ?? movie.posterUrl(size: 'w780');

    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
      // The bar sits over artwork, so the back arrow gets its own dark disc:
      // a navy arrow on a bright backdrop disappears in the light theme.
      leading: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
          ),
          child: const AppBackButton(
            fallbackRoute: MainScreen.routeName,
            color: Colors.white,
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: () => FullScreenImage.open(context, url: image),
              child: PosterImage(url: image, borderRadius: 0),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                    Theme.of(context).colorScheme.surface,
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

/// The film's poster and its title, side by side, under the backdrop.
///
/// The poster is the thing people recognise, so it is present on every layout
/// rather than only in the wide one. A Row follows the ambient text direction,
/// so the poster sits on the right in Arabic without a second layout.
class _FilmHeader extends StatelessWidget {
  const _FilmHeader({required this.movie, required this.actions, this.isTv = false});

  final Movie movie;
  final Widget actions;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final compact = Window.of(context).isCompact;
    // The poster and the text beside it should read as one block: a poster
    // much taller than its text leaves a dead gap under the meta line.
    final posterWidth = compact ? 96.0 : 116.0;
    final poster = movie.posterUrl(size: 'w500');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: posterWidth,
          child: Container(
            // A hairline frame, so the poster reads as a poster on a light page
            // and while its image is still loading.
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: GestureDetector(
              onTap: () => FullScreenImage.open(context, url: poster),
              child: PosterImage(url: poster, aspectRatio: 2 / 3, borderRadius: 12),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _MetaLine(movie: movie, isTv: isTv),
                const SizedBox(height: 12),
                actions,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The age certification TMDb holds for this title, drawn as a small outlined
/// pill in front of the year and the running time.
///
/// The value is the country's own mark - "R", "PG-13", "TV-MA" - so it is shown
/// as TMDb gives it rather than translated; a title TMDb holds no certification
/// for shows nothing at all instead of a guess.
class _CertificationPill extends StatefulWidget {
  const _CertificationPill({required this.id, required this.isTv});

  final int id;
  final bool isTv;

  @override
  State<_CertificationPill> createState() => _CertificationPillState();
}

class _CertificationPillState extends State<_CertificationPill> {
  String? _rating;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? rating;
    try {
      rating = await Services.movie.certification(widget.id, isTv: widget.isTv);
    } catch (_) {
      rating = null;
    }
    if (!mounted) return;
    setState(() {
      _rating = rating;
      _done = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rating = _rating;
    if (!_done || rating == null || rating.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          rating,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.movie, this.isTv = false});

  final Movie movie;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final facts = <String>[
      if (movie.year != null) '${movie.year}',
      if (movie.runtimeLabel != null) movie.runtimeLabel!,
      if (movie.hasVotes)
        LocalizationService().count('votes', movie.voteCount),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          movie.title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            RatingLabel(
              label: movie.ratingLabel,
              starSize: 18,
              textStyle: const TextStyle(fontSize: 15),
            ),
            if (facts.isNotEmpty)
              _CertificationPill(id: movie.id, isTv: isTv),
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
            children: Genres.names(movie.genreIds, arabic: LocalizationService().isArabic)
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
  const _Actions({required this.movie});

  final Movie movie;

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
          BidiText(
            text,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.55, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

/// What the title is about, one chip per keyword. TMDb does not translate
/// keywords, so the chips stay English on both pages; the heading does not.
class _KeywordChips extends StatelessWidget {
  const _KeywordChips({required this.keywords, required this.isTv});

  final List<Keyword> keywords;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LocalizationService().t('keywords'),
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final keyword in keywords)
                _KeywordChip(keyword: keyword, isTv: isTv),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.keyword, required this.isTv});

  final Keyword keyword;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => KeywordScreen.open(context, keyword, isTv: isTv),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            keyword.name,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
          ),
        ),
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

/// The similar row: the same-kind matches first, then the titles of the other
/// kind, with the cross-kind part held to a third of the row so the same-kind
/// matches stay the bulk of it.
@visibleForTesting
List<Movie> similarRow({required List<Movie> same, required List<Movie> cross}) {
  if (cross.isEmpty) return same;
  if (same.isEmpty) return cross;
  final cap = (same.length / 2).ceil();
  return [...same, ...cross.take(cap)];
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
            title: LocalizationService().t('similar_titles'),
            actionLabel: fromModel ? LocalizationService().t('from_your_model') : null,
          ),
          // Same rule as the home shelves: a strip in the poster layout, a
          // vertical list in the row layout.
          ValueListenableBuilder<CollectionView>(
            valueListenable: ViewModeService().notifier,
            builder: (context, view, _) {
              if (view == CollectionView.list) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      for (final movie in movies) MovieListTile(movie: movie),
                    ],
                  ),
                );
              }
              return SizedBox(
                height: 262,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: movies.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => MovieCard(movie: movies[index]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Where to watch, in one of four states. The page never leaves a silent gap
/// where the row should be: it shows a skeleton while it looks, the row when
/// there is something, and one honest line with a retry when there is not.
class _ProvidersSection extends StatelessWidget {
  const _ProvidersSection({
    required this.state,
    required this.movie,
    required this.onRetry,
  });

  final DetailsState state;
  final Movie movie;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = LocalizationService();
    final providers = state.providers;

    if (state.providersStatus == ProvidersStatus.ready && providers != null && !providers.isEmpty) {
      return WatchProvidersRow(providers: providers, tmdbId: movie.id, title: movie.title);
    }

    if (state.providersStatus == ProvidersStatus.loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 140,
              height: 14,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 56,
                    height: 56,
                    margin: const EdgeInsetsDirectional.only(end: 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final failed = state.providersStatus == ProvidersStatus.failed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(
            failed ? Icons.cloud_off_rounded : Icons.play_disabled_rounded,
            size: 18,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t.t(failed ? 'providers_failed' : 'providers_empty'),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
          if (failed)
            TextButton(
              onPressed: () => onRetry(),
              child: Text(t.t('retry')),
            ),
        ],
      ),
    );
  }
}
