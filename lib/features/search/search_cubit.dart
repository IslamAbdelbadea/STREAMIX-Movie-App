import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/config/api_config.dart';
import '../../core/error_messages.dart';
import '../../data/local/search_history_repository.dart';
import '../../data/models/media_item.dart';
import '../../data/models/person.dart';
import '../../data/tmdb/search_repository.dart';

enum SearchTabKind { films, series, anime, cartoons, people }

class SearchState {
  const SearchState({
    this.tab = SearchTabKind.films,
    this.query = '',
    this.items = const [],
    this.people = const [],
    this.page = 0,
    this.hasMore = false,
    this.isSearching = false,
    this.isLoadingMore = false,
    this.error,
  });

  final SearchTabKind tab;
  final String query;
  final List<MediaItem> items;
  final List<Person> people;
  final int page;
  final bool hasMore;
  final bool isSearching;
  final bool isLoadingMore;
  final String? error;

  bool get hasQuery => query.trim().isNotEmpty;

  /// TMDb cannot search by text inside a genre filter, so the filtered tabs
  /// browse by filter when the field is empty. The UI says so.
  bool get isBrowsingFilter => !hasQuery;

  SearchState copyWith({
    SearchTabKind? tab,
    String? query,
    List<MediaItem>? items,
    List<Person>? people,
    int? page,
    bool? hasMore,
    bool? isSearching,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) {
    return SearchState(
      tab: tab ?? this.tab,
      query: query ?? this.query,
      items: items ?? this.items,
      people: people ?? this.people,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isSearching: isSearching ?? this.isSearching,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository, this._history) : super(const SearchState());

  final SearchRepository _repository;
  final SearchHistoryRepository _history;
  Timer? _debounce;
  int _requestId = 0;

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }

  /// An empty field is not an empty screen: every tab opens on what is popular
  /// in it, the same way the anime and cartoon tabs always have.
  void start() => _run('', remember: false);

  void setTab(SearchTabKind tab) {
    if (state.tab == tab) return;
    _debounce?.cancel();
    emit(SearchState(tab: tab, query: state.query));
    _run(state.query, remember: false);
  }

  void queryChanged(String value) {
    final query = value.trim();
    _debounce?.cancel();

    if (query.isEmpty) {
      _requestId++;
      emit(state.copyWith(query: '', items: const [], page: 0, hasMore: false, isSearching: false, clearError: true));
      _run('', remember: false);
      return;
    }

    emit(state.copyWith(query: query, isSearching: true, clearError: true));
    _debounce = Timer(
      Duration(milliseconds: ApiConfig.searchDebounceMs),
      () => _run(query, remember: false),
    );
  }

  /// Called when the keyboard's search key is pressed: this is what goes into
  /// history, not every pause while typing.
  void submit(String value) {
    _debounce?.cancel();
    final query = value.trim();
    emit(state.copyWith(query: query, isSearching: true, clearError: true));
    _run(query, remember: true);
  }

  void retry() => _run(state.query, remember: false);

  Future<void> _run(String query, {required bool remember}) async {
    final id = ++_requestId;
    final tab = state.tab;
    if (remember) unawaited(_history.add(query));

    try {
      if (tab == SearchTabKind.people) {
        final people = query.isEmpty
            ? await _repository.popularPeople(page: 1)
            : await _repository.people(query, page: 1);
        if (isClosed || id != _requestId) return;
        emit(SearchState(
          tab: tab,
          query: query,
          people: people.people,
          page: people.people.isEmpty ? 0 : 1,
          hasMore: people.hasMore,
        ));
        return;
      }
      final page = await _fetch(tab, query, 1);
      if (isClosed || id != _requestId) return;
      emit(SearchState(
        tab: tab,
        query: query,
        items: page.items,
        page: page.items.isEmpty ? 0 : 1,
        hasMore: page.hasMore,
      ));
    } catch (error) {
      if (isClosed || id != _requestId) return;
      emit(state.copyWith(isSearching: false, error: describeError(error)));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (!current.hasMore || current.isLoadingMore || current.isSearching) return;
    if (current.page >= 500) return; // TMDb stops at page 500

    emit(current.copyWith(isLoadingMore: true));
    final id = _requestId;
    try {
      if (current.tab == SearchTabKind.people) {
        final next = current.query.isEmpty
            ? await _repository.popularPeople(page: current.page + 1)
            : await _repository.people(current.query, page: current.page + 1);
        if (isClosed || id != _requestId) return;
        final seenPeople = current.people.map((p) => p.id).toSet();
        emit(current.copyWith(
          people: [...current.people, ...next.people.where((p) => !seenPeople.contains(p.id))],
          page: current.page + 1,
          hasMore: next.hasMore,
          isLoadingMore: false,
        ));
        return;
      }
      final next = await _fetch(current.tab, current.query, current.page + 1);
      if (isClosed || id != _requestId) return;
      final seen = current.items.map((i) => '${i.type.name}:${i.id}').toSet();
      emit(current.copyWith(
        items: [
          ...current.items,
          ...next.items.where((i) => !seen.contains('${i.type.name}:${i.id}')),
        ],
        page: current.page + 1,
        hasMore: next.hasMore,
        isLoadingMore: false,
      ));
    } catch (_) {
      if (isClosed) return;
      emit(current.copyWith(isLoadingMore: false, hasMore: false));
    }
  }

  Future<PagedMedia> _fetch(SearchTabKind tab, String query, int page) {
    if (query.trim().isEmpty) {
      return switch (tab) {
        SearchTabKind.people => Future.value(const PagedMedia.empty()),
        SearchTabKind.films => _repository.trendingMovies(page: page),
        SearchTabKind.series => _repository.trendingSeries(page: page),
        SearchTabKind.anime => _repository.animation(animeOnly: true, excludeAnime: false, page: page),
        SearchTabKind.cartoons => _repository.animation(animeOnly: false, excludeAnime: true, page: page),
      };
    }
    return switch (tab) {
      SearchTabKind.people => Future.value(const PagedMedia.empty()),
      SearchTabKind.films => _repository.movies(query, page: page),
      SearchTabKind.series => _repository.series(query, page: page),
      SearchTabKind.anime => _repository.animation(
          animeOnly: true, excludeAnime: false, query: query, page: page),
      SearchTabKind.cartoons => _repository.animation(
          animeOnly: false, excludeAnime: true, query: query, page: page),
    };
  }
}
