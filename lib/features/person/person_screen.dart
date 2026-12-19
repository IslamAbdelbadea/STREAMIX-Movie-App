import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../core/view_mode.dart';
import '../../data/models/media_item.dart';
import '../../data/models/movie.dart';
import '../../data/models/person.dart';

import '../../widgets/back_arrow.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/delayed_skeleton.dart';
import '../../widgets/movie_card.dart';
import '../shell/home_shell.dart';
import '../../widgets/movie_list_tile.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../details/movie_details_screen.dart';
import 'person_cubit.dart';

class PersonScreen extends StatefulWidget {
  const PersonScreen({super.key, required this.personId, this.personName = ''});

  final int personId;
  final String personName;

  static Future<void> open(BuildContext context, int personId, {String name = ''}) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PersonScreen(personId: personId, personName: name)),
    );
  }

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> with SensitiveContentAware<PersonScreen> {
  late final PersonCubit _cubit;
  int _tab = 0;
  CreditSort _sort = CreditSort.newest;
  CreditFilter _filter = CreditFilter.all;

  @override
  void initState() {
    // The grid/list choice is app-wide, so this screen has to repaint when it
    // changes rather than waiting for the next visit.
    ViewModeService().notifier.addListener(_onLayoutChanged);
    super.initState();
    _cubit = PersonCubit(Services.person, widget.personId)..load();
  }

  void _onLayoutChanged() {
    if (mounted) setState(() {});
  }

  /// A filmography is a list of titles, and the filter judges each of them.
  @override
  void onSensitiveContentChanged() => _cubit.load();

  @override
  void dispose() {
    ViewModeService().notifier.removeListener(_onLayoutChanged);
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.personName),
        leading: const AppBackButton(fallbackRoute: MainScreen.routeName),
      ),
      body: BlocBuilder<PersonCubit, PersonState>(
        bloc: _cubit,
        builder: (context, state) {
          if (state.isLoading) {
            return const DelayedSkeleton(child: _PersonLoading());
          }

          if (state.error != null) {
            return ErrorView(message: state.error!, onRetry: _cubit.load, retryLabel: t.t('retry'));
          }

          final credits = state.credits;
          if (credits == null || credits.isEmpty) {
            return EmptyView(message: t.t('no_results'), icon: Icons.person_off_outlined);
          }

          // Three groups, in this order. A group the filter empties is hidden
          // rather than shown as an empty heading.
          final groups = <(String, List<Credit>)>[
            (t.t('acting'), credits.acting),
            (t.t('crew'), credits.crew),
            (t.t('self_group'), credits.self),
          ];
          final shown = <int>[
            for (var i = 0; i < groups.length; i++)
              if (PersonCredits.arrange(groups[i].$2, filter: _filter).isNotEmpty) i,
          ];
          final active = shown.contains(_tab) ? _tab : (shown.isEmpty ? 0 : shown.first);
          final list = PersonCredits.arrange(groups[active].$2,
              filter: _filter, sort: _sort);
          return AppContent(
            maxWidth: 900,
            child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(person: credits.person)),
              SliverToBoxAdapter(child: _tabs(groups, shown, active)),
              SliverToBoxAdapter(child: _controls()),
              if (list.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(message: t.t('no_results'), icon: Icons.movie_filter_outlined),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  sliver: ViewModeService().isList
                      ? SliverList.separated(
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 2),
                          itemBuilder: (context, index) =>
                              _CreditRow(credit: list[index]),
                        )
                      : SliverGrid(
                          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 150,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 18,
                            mainAxisExtent: MovieCard.heightForWidth(
                                  context,
                                  (MediaQuery.sizeOf(context).width - 32 - 24) / 3,
                                ) +
                                22,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _CreditPoster(credit: list[index]),
                            childCount: list.length,
                          ),
                        ),
                ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 20, 16, 28),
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

  /// The order and the narrowing of the filmography. Both sit under the tabs
  /// because they act on whichever tab is open.
  Widget _controls() {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    Widget pill(String label, bool selected, VoidCallback onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        );

    final filters = <(CreditFilter, String)>[
      (CreditFilter.all, t.t('filter_all')),
      (CreditFilter.movies, t.t('films')),
      (CreditFilter.series, t.t('series')),
      (CreditFilter.tvProgrammes, t.t('filter_tv')),
      (CreditFilter.animation, t.t('animation')),
    ];

    final sortLabel = switch (_sort) {
      CreditSort.newest => t.t('sort_newest'),
      CreditSort.topRated => t.t('sort_rating'),
      CreditSort.popular => t.t('sort_popular'),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in filters) ...[
                    pill(f.$2, _filter == f.$1, () => setState(() => _filter = f.$1)),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<CreditSort>(
            tooltip: t.t('sort_by'),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (context) => [
              for (final s in CreditSort.values)
                PopupMenuItem<CreditSort>(
                  value: s,
                  child: Text(switch (s) {
                    CreditSort.newest => t.t('sort_newest'),
                    CreditSort.topRated => t.t('sort_rating'),
                    CreditSort.popular => t.t('sort_popular'),
                  }),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 5),
                  Text(
                    sortLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs(List<(String, List<Credit>)> groups, List<int> shown, int active) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          for (final i in shown) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  decoration: BoxDecoration(
                    color: active == i
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${groups[i].$1} (${groups[i].$2.length})',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active == i
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            if (i != shown.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// The order and the narrowing of the filmography. Both sit under the tabs
  /// because they act on whichever tab is open.

}

/// The person page while it loads, drawn in the shape of the page that is
/// coming: the photo block and the text beside it on the same leading edge,
/// the two tab buttons, then poster cells at the grid's real column width.
class _PersonLoading extends StatelessWidget {
  const _PersonLoading();

  @override
  Widget build(BuildContext context) {
    return AppContent(
      maxWidth: 900,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          const padding = 32.0;
          const spacing = 12.0;
          final columns = (((width - padding) / 150).floor()).clamp(2, 12);
          final cell = (width - padding - (columns - 1) * spacing) / columns;
          final posterHeight = MovieCard.heightForWidth(context, cell);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Skeleton(width: 96, height: 144, borderRadius: 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Skeleton(height: 18, width: 170),
                          const SizedBox(height: 10),
                          const Skeleton(height: 12, width: 130),
                          const SizedBox(height: 6),
                          const Skeleton(height: 12, width: 150),
                          const SizedBox(height: 12),
                          const Skeleton(height: 10),
                          const SizedBox(height: 6),
                          const Skeleton(height: 10),
                          const SizedBox(height: 6),
                          const Skeleton(height: 10, width: 220),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Row(
                  children: [
                    Expanded(child: Skeleton(height: 42, borderRadius: 12)),
                    SizedBox(width: 10),
                    Expanded(child: Skeleton(height: 42, borderRadius: 12)),
                  ],
                ),
                const SizedBox(height: 18),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: columns * 2,
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 150,
                    crossAxisSpacing: spacing,
                    mainAxisSpacing: 18,
                    mainAxisExtent: posterHeight + 22,
                  ),
                  itemBuilder: (context, index) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(height: posterHeight, borderRadius: 12),
                      const SizedBox(height: 6),
                      Skeleton(height: 10, width: cell * 0.7),
                    ],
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

class _Header extends StatelessWidget {
  const _Header({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = LocalizationService();
    // The role, the date and the place are read on an Arabic page too, so they
    // go through the same layer as every other label.
    String roleLabel(String department) {
      switch (department.toLowerCase()) {
        case 'acting':
          return t.t('acting');
        case 'directing':
          return t.t('directing');
        case 'writing':
          return t.t('writing');
        case 'production':
          return t.t('production');
        default:
          return t.t('crew');
      }
    }

    final facts = [
      if (person.knownFor.isNotEmpty) roleLabel(person.knownFor),
      if (person.birthday != null) t.formatDate(person.birthday),
      if (person.placeOfBirth != null && t.localizePlace(person.placeOfBirth).isNotEmpty)
        t.localizePlace(person.placeOfBirth),
    ];
    final biography = t.cleanBiography(person.biography);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: PosterImage(url: person.photoUrl, borderRadius: 14, aspectRatio: 2 / 3),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final fact in facts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      fact,
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
                if (biography.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  BidiText(
                    biography,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A credit as the app's own film model, so both layouts draw the same film.
Movie _movieFor(Credit credit) => Movie(
      id: credit.id,
      title: credit.title,
      posterPath: credit.posterPath,
      releaseDate: credit.year == null ? null : '${credit.year}-01-01',
      voteAverage: credit.voteAverage,
    );

/// What the credit was for, in the app's language. TMDb sends the job in
/// English; a job this table does not know is shown as TMDb sent it rather
/// than guessed at.
String creditJobLabel(LocalizationService t, String job) {
  const known = {
    'Director': 'job_director',
    'Writer': 'job_writer',
    'Screenplay': 'job_writer',
    'Story': 'job_writer',
    'Producer': 'job_producer',
    'Executive Producer': 'job_exec_producer',
    'Director of Photography': 'job_dop',
    'Editor': 'job_editor',
    'Original Music Composer': 'job_music',
    'Novel': 'job_novel',
    'Author': 'job_novel',
  };
  final key = known[job];
  return key == null ? job : t.t(key);
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({required this.credit});

  final Credit credit;

  @override
  Widget build(BuildContext context) {
    final movie = _movieFor(credit);
    final note = credit.character.isNotEmpty
        ? credit.characterLabel(LocalizationService())
        : creditJobLabel(LocalizationService(), credit.job);
    return MovieListTile(
      movie: movie,
      note: note,
      onTap: () => MovieDetailsScreen.open(
        context,
        movie,
        isTv: credit.type == MediaType.tv,
      ),
    );
  }
}

class _CreditPoster extends StatelessWidget {
  const _CreditPoster({required this.credit});

  final Credit credit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final movie = _movieFor(credit);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MovieCard(
          movie: movie,
          width: double.infinity,
          onTap: () => MovieDetailsScreen.open(
            context,
            movie,
            isTv: credit.type == MediaType.tv,
          ),
        ),
        if (credit.role.isNotEmpty)
          SizedBox(
            height: 16,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                credit.character.isNotEmpty
                    ? credit.characterLabel(LocalizationService())
                    : creditJobLabel(LocalizationService(), credit.job),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11, height: 1.2),
              ),
            ),
          ),
      ],
    );
  }

}
