import 'package:flutter/material.dart';

import '../../core/localization/localization_service.dart';
import '../../core/localization/title_script.dart';
import '../../core/services.dart';
import '../../data/models/movie_details.dart';
import '../../widgets/delayed_skeleton.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/skeleton.dart';
import '../details/movie_details_screen.dart';
import '../../widgets/bidi_text.dart';

/// The seasons of a series and the episodes inside the one being looked at.
///
/// TMDb keeps episodes off the series response, so the chosen season is asked
/// for when it is chosen. The picker is a row of chips, one per season, in
/// order, and the episodes below it carry the number, the name, the date and
/// how long each one runs.
class SeriesEpisodes extends StatefulWidget {
  const SeriesEpisodes({super.key, required this.tvId, required this.seasons});

  final int tvId;
  final List<TvSeason> seasons;

  @override
  State<SeriesEpisodes> createState() => _SeriesEpisodesState();
}

class _SeriesEpisodesState extends State<SeriesEpisodes> {
  late int _seasonNumber = widget.seasons.first.seasonNumber;
  TvSeasonDetails? _details;
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load(_seasonNumber);
  }

  Future<void> _load(int seasonNumber) async {
    final request = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final details = await Services.movie.season(widget.tvId, seasonNumber);
      if (!mounted || request != _requestId) return;
      setState(() {
        _details = details;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _error = LocalizationService().t('could_not_load');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: t.t('seasons')),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: widget.seasons.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final season = widget.seasons[index];
                final selected = season.seasonNumber == _seasonNumber;
                return GestureDetector(
                  onTap: () {
                    if (season.seasonNumber == _seasonNumber) return;
                    setState(() => _seasonNumber = season.seasonNumber);
                    _load(season.seasonNumber);
                  },
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: BidiText(
                      season.name,
                      style: TextStyle(
                        color: selected ? scheme.onPrimary : scheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_error!, style: TextStyle(color: scheme.onSurfaceVariant)),
                  ),
                  TextButton(onPressed: () => _load(_seasonNumber), child: Text(t.t('retry'))),
                ],
              ),
            )
          else if (_loading || _details == null)
            const DelayedSkeleton(child: _EpisodesSkeleton())
          else if (_details!.episodes.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                t.t('no_episodes'),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                '${t.t('episodes')} · ${t.count('episode_count', _details!.episodes.length)}',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Column(
              children: [
                for (final episode in _details!.episodes)
                  _EpisodeRow(episode: episode),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode});

  final TvEpisode episode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = LocalizationService();
    // The date the way a person reads it, the same as every other date in the
    // app: TMDb sends 2011-04-17, and that is not a date anyone writes.
    final facts = [
      if (episode.airDate != null) t.formatDate(episode.airDate),
      if (episode.runtime != null && episode.runtime! > 0)
        t.runtimeLabel(episode.runtime!),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${episode.episodeNumber}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Episode names are English on TMDb whatever the page's
                // language, so on an Arabic page they need the Latin
                // paragraph's own direction and alignment.
                BidiText(
                  episode.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                if (facts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: BidiText(
                      facts.join(' · '),
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EpisodesSkeleton extends StatelessWidget {
  const _EpisodesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 5; i++)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                Skeleton(width: 26, height: 16),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(height: 14),
                      SizedBox(height: 6),
                      Skeleton(height: 11, width: 140),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The other films in a saga, offered from inside one of its films.
class CollectionRow extends StatefulWidget {
  const CollectionRow({super.key, required this.collectionId, required this.currentMovieId});

  final int collectionId;
  final int currentMovieId;

  @override
  State<CollectionRow> createState() => _CollectionRowState();
}

class _CollectionRowState extends State<CollectionRow> {
  CollectionParts? _parts;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final parts = await Services.movie.collection(widget.collectionId);
    if (!mounted) return;
    setState(() {
      _parts = parts;
      _done = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    if (!_done) {
      return const DelayedSkeleton(child: _CollectionSkeleton());
    }
    final parts = _parts;
    if (parts == null) return const SizedBox.shrink();
    final arabic = LocalizationService().isArabic;
    final others = parts.movies
        .where((m) => m.id != widget.currentMovieId)
        // A title in a script nobody on an Arabic page can read is dropped
        // rather than drawn as an unreadable card.
        .where((m) => !arabic || showsOnArabicPage(m.title, m.originalTitle))
        .toList();
    if (others.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: t.t('from_same_collection'),
            actionLabel: parts.name,
          ),
          SizedBox(
            height: 262,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: others.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => MovieCard(
                movie: others[index],
                onTap: () => MovieDetailsScreen.open(context, others[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionSkeleton extends StatelessWidget {
  const _CollectionSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Skeleton(height: 18, width: 200),
        ),
        SizedBox(
          height: 262,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 150, height: 225),
                const SizedBox(height: 8),
                Skeleton(width: 120, height: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
