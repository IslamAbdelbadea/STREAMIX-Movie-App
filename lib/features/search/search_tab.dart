import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/localization_service.dart';
import '../../data/local/search_history_repository.dart';
import '../../data/models/keyword.dart';
import '../../data/models/media_item.dart';
import '../../data/models/person.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../widgets/keyword_chip.dart';
import '../../widgets/delayed_skeleton.dart';
import '../../widgets/movie_collection.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../details/movie_details_screen.dart';
import '../person/person_screen.dart';
import 'search_cubit.dart';

class SearchTab extends StatefulWidget {
  const SearchTab({super.key});

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> with SensitiveContentAware<SearchTab> {
  late final SearchCubit _cubit;
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SearchHistoryRepository _history = SearchHistoryRepository.instance;

  @override
  void initState() {
    super.initState();
    _cubit = SearchCubit(Services.search, _history);
    _cubit.start();
    _scrollController.addListener(() {
      if (!_scrollController.hasClients) return;
      if (_scrollController.position.extentAfter < 500) _cubit.loadMore();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _cubit.close();
    super.dispose();
  }

  /// The filter changed while results are on screen: run the same query again
  /// so the grid matches the setting straight away.
  @override
  void onSensitiveContentChanged() => _cubit.retry();

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();

    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<SearchCubit, SearchState>(
          bloc: _cubit,
          builder: (context, state) {
            return AppContent(
              maxWidth: Window.of(context).isCompact ? null : 900,
              child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    onChanged: _cubit.queryChanged,
                    onSubmitted: _cubit.submit,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: t.t('search_hint'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _controller,
                            builder: (context, value, _) {
                              if (value.text.isEmpty) return const SizedBox.shrink();
                              return IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _controller.clear();
                                  _cubit.queryChanged('');
                                },
                              );
                            },
                          ),
                          const CollectionViewToggle(),
                        ],
                      ),
                    ),
                  ),
                ),
                if (state.hasQuery) _tabs(state),
                Expanded(child: _body(state)),
              ],
            ),
            );
          },
        ),
      ),
    );
  }

  Widget _tabs(SearchState state) {
    final t = LocalizationService();
    final labels = {
      SearchTabKind.films: t.t('films'),
      SearchTabKind.series: t.t('series'),
      SearchTabKind.anime: t.t('anime'),
      SearchTabKind.cartoons: t.t('cartoons'),
      SearchTabKind.people: t.t('people'),
    };

    // Five tabs share the width so none of them hides off the edge of a phone.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Row(
        children: [
          for (final entry in labels.entries) ...[
            Expanded(
              child: _TabPill(
                label: entry.value,
                selected: state.tab == entry.key,
                onTap: () => _cubit.setTab(entry.key),
              ),
            ),
            if (entry.key != labels.keys.last) const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }

  Widget _body(SearchState state) {
    // An empty field shows what was searched for before and nothing else. No
    // category is browsed and no result appears until something is typed.
    if (!state.hasQuery) return _idleBody();
    return _results(state);
  }

  Widget _idleBody() {
    return ListenableBuilder(
      listenable: _history,
      builder: (context, _) {
        final entries = _history.entries;
        if (entries.isEmpty) return _idlePrompt();
        return _historyList(entries);
      },
    );
  }

  Widget _idlePrompt() {
    final t = LocalizationService();
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const _EmptySearchArt(),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            t.t('search_prompt'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        const Spacer(),
        const Padding(padding: EdgeInsets.only(bottom: 16), child: TmdbCredit()),
      ],
    );
  }

  Widget _historyList(List<SearchHistoryEntry> entries) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                t.t('recent_searches'),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              TextButton(onPressed: _confirmClearAll, child: Text(t.t('clear_all'))),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 4),
            itemCount: entries.length,
            itemBuilder: (context, index) => _historyRow(entries[index], t, scheme),
          ),
        ),
        const Padding(padding: EdgeInsets.only(bottom: 12), child: TmdbCredit()),
      ],
    );
  }

  Widget _results(SearchState state) {
    final t = LocalizationService();

    final isEmpty = state.items.isEmpty && state.people.isEmpty;
    final isPeople = state.tab == SearchTabKind.people;

    if (isPeople) return _peopleBody(state);

    if (state.isSearching && isEmpty) {
      return const DelayedSkeleton(
        child: MovieCollection(movies: [], skeletonCount: 6),
      );
    }

    if (state.error != null && isEmpty) {
      return ErrorView(message: state.error!, onRetry: _cubit.retry, retryLabel: t.t('retry'));
    }

    if (isEmpty) {
      // Something was typed and nothing came back: a failed search says so.
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _EmptySearchArt(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              t.t('no_results'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          const Spacer(),
          const Padding(padding: EdgeInsets.only(bottom: 16), child: TmdbCredit()),
        ],
      );
    }

    final byId = {for (final item in state.items) item.id: item};

    final grid = MovieCollection(
      movies: state.items.map((i) => i.toMovie()).toList(),
      controller: _scrollController,
      skeletonCount: state.isLoadingMore ? 2 : 0,
      onTapMovie: (movie) {
        _cubit.rememberCurrent();
        final item = byId[movie.id];
        MovieDetailsScreen.open(
          context,
          movie,
          isTv: item?.type == MediaType.tv,
        );
      },
    );

    if (state.keywords.isEmpty) return grid;
    final tvTab = state.tab != SearchTabKind.films;
    return Column(
      children: [
        _KeywordSuggestions(keywords: state.keywords, isTv: tvTab),
        Expanded(child: grid),
      ],
    );
  }

  Widget _peopleBody(SearchState state) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    if (state.isSearching && state.people.isEmpty) {
      return const DelayedSkeleton(
        child: MovieCollection(movies: [], skeletonCount: 6),
      );
    }

    if (state.error != null && state.people.isEmpty) {
      return ErrorView(message: state.error!, onRetry: _cubit.retry, retryLabel: t.t('retry'));
    }

    if (state.people.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _EmptySearchArt(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              t.t('no_results'),
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          const Spacer(),
          const Padding(padding: EdgeInsets.only(bottom: 16), child: TmdbCredit()),
        ],
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: state.people.length + (state.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= state.people.length) return const PersonRowSkeleton();
        final person = state.people[index];
        return _PersonRow(person: person);
      },
    );
  }

  Widget _historyRow(SearchHistoryEntry entry, LocalizationService t, ColorScheme scheme) {
    return Dismissible(
      key: ValueKey(entry.query),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _history.remove(entry.query),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: scheme.error.withValues(alpha: 0.15),
        child: Icon(Icons.delete_outline_rounded, color: scheme.error),
      ),
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Icon(Icons.history_rounded, color: scheme.onSurfaceVariant, size: 20),
        title: Text(entry.query, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: t.t('delete'),
          icon: Icon(Icons.close_rounded, size: 18, color: scheme.onSurfaceVariant),
          onPressed: () => _history.remove(entry.query),
        ),
        onTap: () {
          _controller.text = entry.query;
          _cubit.submit(entry.query);
        },
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final t = LocalizationService();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.t('clear_all')),
        content: Text(t.t('clear_search_history_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.t('yes'))),
        ],
      ),
    );
    if (confirmed == true) await _history.clear();
  }
}

/// One person in the search results: photo, name and what they are known for.
/// What an empty result looks like: one quiet icon in a circle, in the app's
/// own colours, instead of the old popcorn clipart.
class _EmptySearchArt extends StatelessWidget {
  const _EmptySearchArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.search_off_rounded, size: 38, color: scheme.onSurfaceVariant),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = person.knownForTitles.isNotEmpty ? person.knownForTitles : person.knownFor;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => PersonScreen.open(context, person.id, name: person.name),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PersonAvatar(person: person, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }
}

/// The round photo a person appears with, with initials when TMDb has none.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.person, this.size = 56});

  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = person.thumbUrl;
    final initials = person.name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.substring(0, 1).toUpperCase())
        .join();

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: scheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: url == null
            ? Text(
                initials,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: size * 0.34,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.person_rounded,
                  color: scheme.onSurfaceVariant,
                  size: size * 0.5,
                ),
              ),
      ),
    );
  }
}

class PersonRowSkeleton extends StatelessWidget {
  const PersonRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final block = scheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(radius: 28, backgroundColor: block),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 120, height: 12, color: block),
              const SizedBox(height: 8),
              Container(width: 170, height: 10, color: block),
            ],
          ),
        ],
      ),
    );
  }
}

/// A compact filter pill. The five tabs have to fit across a phone, so this is
/// sized to its text instead of a chip's fixed minimum.
class _TabPill extends StatelessWidget {
  const _TabPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Categories TMDb offers for the typed words. They sit above the results and
/// open the same keyword grid a chip on a title's page opens.
class _KeywordSuggestions extends StatelessWidget {
  const _KeywordSuggestions({required this.keywords, required this.isTv});

  final List<Keyword> keywords;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LocalizationService().t('categories'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final keyword in keywords) KeywordChip(keyword: keyword, isTv: isTv),
            ],
          ),
        ],
      ),
    );
  }
}
