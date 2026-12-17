import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/config/api_config.dart';
import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/tmdb/movie_repository.dart';

class SearchState {
  const SearchState({
    this.query = '',
    this.results = const [],
    this.page = 0,
    this.hasMore = false,
    this.isSearching = false,
    this.isLoadingMore = false,
    this.error,
    this.totalResults = 0,
  });

  final String query;
  final List<Movie> results;
  final int page;
  final bool hasMore;
  final bool isSearching;
  final bool isLoadingMore;
  final String? error;
  final int totalResults;

  bool get hasQuery => query.trim().isNotEmpty;

  SearchState copyWith({
    String? query,
    List<Movie>? results,
    int? page,
    bool? hasMore,
    bool? isSearching,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    int? totalResults,
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isSearching: isSearching ?? this.isSearching,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      totalResults: totalResults ?? this.totalResults,
    );
  }
}

/// One request per pause in typing, then one more per page scrolled.
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository) : super(const SearchState());

  final MovieRepository _repository;
  Timer? _debounce;
  int _requestId = 0;

  void queryChanged(String value) {
    final query = value.trim();
    _debounce?.cancel();

    if (query.isEmpty) {
      _requestId++;
      emit(const SearchState());
      return;
    }

    emit(state.copyWith(query: query, isSearching: true, clearError: true));
    _debounce = Timer(
      Duration(milliseconds: ApiConfig.searchDebounceMs),
      () => _search(query),
    );
  }

  void submit(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      emit(const SearchState());
      return;
    }
    emit(state.copyWith(query: query, isSearching: true, clearError: true));
    _search(query);
  }

  Future<void> _search(String query) async {
    final id = ++_requestId;
    try {
      final page = await _repository.search(query, page: 1);
      if (id != _requestId) return; // a newer query already won
      emit(SearchState(
        query: query,
        results: page.movies,
        page: 1,
        hasMore: page.hasMore,
        totalResults: page.totalResults,
      ));
    } catch (error) {
      if (id != _requestId) return;
      emit(state.copyWith(isSearching: false, error: describeError(error)));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (!current.hasMore || current.isLoadingMore || current.isSearching) return;

    emit(current.copyWith(isLoadingMore: true));
    try {
      final next = await _repository.search(current.query, page: current.page + 1);
      final seen = current.results.map((m) => m.id).toSet();
      emit(current.copyWith(
        results: [...current.results, ...next.movies.where((m) => !seen.contains(m.id))],
        page: current.page + 1,
        hasMore: next.hasMore,
        isLoadingMore: false,
      ));
    } catch (_) {
      emit(current.copyWith(isLoadingMore: false, hasMore: false));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
