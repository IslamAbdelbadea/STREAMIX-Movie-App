import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_assets.dart';
import '../../core/localization/localization_service.dart';
import '../../data/local/search_history_repository.dart';
import '../../data/models/media_item.dart';
import '../../data/tmdb/search_repository.dart';
import '../../widgets/poster_grid.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../details/movie_details_screen.dart';
import 'search_cubit.dart';

class SearchTab extends StatefulWidget {
  const SearchTab({super.key});

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  late final SearchCubit _cubit;
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SearchHistoryRepository _history = SearchHistoryRepository.instance;

  @override
  void initState() {
    super.initState();
    _cubit = SearchCubit(SearchRepository(), _history);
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

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();

    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<SearchCubit, SearchState>(
          bloc: _cubit,
          builder: (context, state) {
            return Column(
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
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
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
                    ),
                  ),
                ),
                _tabs(state),
                if (state.isBrowsingFilter)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Text(
                      t.t('filter_browse_note'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ),
                Expanded(child: _body(state)),
              ],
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
    };

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: state.tab == entry.key,
                showCheckmark: false,
                label: Text(entry.value),
                onSelected: (_) => _cubit.setTab(entry.key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(SearchState state) {
    final t = LocalizationService();

    if (!state.hasQuery && _history.entries.isNotEmpty && state.items.isEmpty && !state.isSearching) {
      return _historyList();
    }

    if (state.isSearching && state.items.isEmpty) {
      return const PosterGrid(movies: [], skeletonCount: 6);
    }

    if (state.error != null && state.items.isEmpty) {
      return ErrorView(message: state.error!, onRetry: _cubit.retry, retryLabel: t.t('retry'));
    }

    if (state.items.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(AppAssets.emptySearch, width: 110, height: 110),
          const SizedBox(height: 12),
          Text(t.t('no_results'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const Spacer(),
          const Padding(padding: EdgeInsets.only(bottom: 16), child: TmdbCredit()),
        ],
      );
    }

    final byId = {for (final item in state.items) item.id: item};

    return PosterGrid(
      movies: state.items.map((i) => i.toMovie()).toList(),
      controller: _scrollController,
      skeletonCount: state.isLoadingMore ? 2 : 0,
      onTapMovie: (movie) {
        final item = byId[movie.id];
        MovieDetailsScreen.open(
          context,
          movie,
          isTv: item?.type == MediaType.tv,
        );
      },
    );
  }

  Widget _historyList() {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: _history,
      builder: (context, _) {
        final entries = _history.entries;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.t('recent_searches'),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextButton(
                  onPressed: () => _confirmClearAll(),
                  child: Text(t.t('clear_all')),
                ),
              ],
            ),
            for (final entry in entries)
              Dismissible(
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
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.history_rounded, color: scheme.onSurfaceVariant),
                  title: Text(entry.query),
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
              ),
          ],
        );
      },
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
