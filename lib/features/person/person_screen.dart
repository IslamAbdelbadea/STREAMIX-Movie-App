import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/view_mode.dart';
import '../../data/models/media_item.dart';
import '../../data/models/movie.dart';
import '../../data/models/person.dart';

import '../../widgets/back_arrow.dart';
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

class _PersonScreenState extends State<PersonScreen> {
  late final PersonCubit _cubit;
  int _tab = 0;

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

          final list = _tab == 0 ? credits.acting : credits.crew;
          return AppContent(
            maxWidth: 900,
            centered: false,
            alignWithRail: true,
            child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(person: credits.person)),
              SliverToBoxAdapter(child: _tabs(credits)),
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

  Widget _tabs(PersonCredits credits) {
    final t = LocalizationService();
    final labels = [
      '${t.t('acting')} (${credits.acting.length})',
      '${t.t('crew')} (${credits.crew.length})',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _tab == i
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _tab == i
                          ? Theme.of(context).colorScheme.onPrimary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            if (i != labels.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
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
      centered: false,
      alignWithRail: true,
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
                  Text(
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

class _CreditRow extends StatelessWidget {
  const _CreditRow({required this.credit});

  final Credit credit;

  @override
  Widget build(BuildContext context) {
    final movie = _movieFor(credit);
    final note = credit.character.isNotEmpty ? credit.character : credit.job;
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
                credit.role,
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
