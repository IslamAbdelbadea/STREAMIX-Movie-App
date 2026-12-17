import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/tmdb/movie_repository.dart';

class BrowseState {
  const BrowseState({
    this.movies = const [],
    this.genreId = 28,
    this.page = 0,
    this.hasMore = true,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  final List<Movie> movies;
  final int genreId;
  final int page;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;

  /// Set only when there is nothing to show. A failed extra page never clears
  /// the list the person is already reading.
  final String? error;

  BrowseState copyWith({
    List<Movie>? movies,
    int? genreId,
    int? page,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) {
    return BrowseState(
      movies: movies ?? this.movies,
      genreId: genreId ?? this.genreId,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class BrowseCubit extends Cubit<BrowseState> {
  BrowseCubit(this._repository, {int initialGenreId = 28})
      : super(BrowseState(genreId: initialGenreId));

  final MovieRepository _repository;

  Future<void> selectGenre(int genreId) async {
    if (state.genreId == genreId && state.movies.isNotEmpty) return;
    emit(BrowseState(genreId: genreId, isLoading: true));
    await _loadFirstPage();
  }

  Future<void> loadInitial() async {
    if (state.movies.isNotEmpty) return;
    emit(state.copyWith(isLoading: true, clearError: true));
    await _loadFirstPage();
  }

  Future<void> refresh() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    await _loadFirstPage();
  }

  Future<void> _loadFirstPage() async {
    try {
      final page = await _repository.byGenre(state.genreId, page: 1);
      emit(BrowseState(
        movies: _dedupe(page.movies),
        genreId: state.genreId,
        page: 1,
        hasMore: page.hasMore,
      ));
    } catch (error) {
      emit(state.copyWith(isLoading: false, error: describeError(error)));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (current.isLoading || current.isLoadingMore || !current.hasMore) return;

    emit(current.copyWith(isLoadingMore: true, clearError: true));
    try {
      final next = await _repository.byGenre(current.genreId, page: current.page + 1);
      emit(current.copyWith(
        movies: _dedupe([...current.movies, ...next.movies]),
        page: current.page + 1,
        hasMore: next.hasMore,
        isLoadingMore: false,
      ));
    } catch (_) {
      // Quiet failure: the grid stays exactly as it was.
      emit(current.copyWith(isLoadingMore: false, hasMore: false));
    }
  }

  List<Movie> _dedupe(List<Movie> movies) {
    final seen = <int>{};
    return movies.where((movie) => seen.add(movie.id)).toList();
  }
}
