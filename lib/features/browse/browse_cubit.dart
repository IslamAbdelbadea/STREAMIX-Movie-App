import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/models/paged_movies.dart';
import '../../data/tmdb/movie_repository.dart';

/// What a browse list is reading. A section's "see more" opens the same list
/// it was previewing, so Top rated opens top rated and not a genre.
enum BrowseKind { genre, topRated, trending, plays }

class BrowseSource {
  const BrowseSource.genre(int this.genreId)
      : kind = BrowseKind.genre,
        query = '';

  const BrowseSource.topRated()
      : kind = BrowseKind.topRated,
        genreId = null,
        query = '';

  const BrowseSource.trending()
      : kind = BrowseKind.trending,
        genreId = null,
        query = '';

  const BrowseSource.plays(this.query)
      : kind = BrowseKind.plays,
        genreId = null;

  final BrowseKind kind;
  final int? genreId;
  final String query;

  /// Value equality, so a page that arrives after the list changed hands can
  /// tell it no longer belongs to what is on screen.
  @override
  bool operator ==(Object other) =>
      other is BrowseSource &&
      other.kind == kind &&
      other.genreId == genreId &&
      other.query == query;

  @override
  int get hashCode => Object.hash(kind, genreId, query);
}

class BrowseState {
  const BrowseState({
    this.movies = const [],
    this.source = const BrowseSource.genre(28),
    this.page = 0,
    this.hasMore = true,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  final List<Movie> movies;
  final BrowseSource source;
  final int page;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;

  /// Set only when there is nothing to show. A failed extra page never clears
  /// the list the person is already reading.
  final String? error;

  BrowseState copyWith({
    List<Movie>? movies,
    BrowseSource? source,
    int? page,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) {
    return BrowseState(
      movies: movies ?? this.movies,
      source: source ?? this.source,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class BrowseCubit extends Cubit<BrowseState> {
  BrowseCubit(this._repository, {this.source = const BrowseSource.genre(28)})
      : super(BrowseState(source: source));

  final BrowseSource source;

  final MovieRepository _repository;

  Future<void> selectGenre(int genreId) async {
    if (state.source.genreId == genreId && state.movies.isNotEmpty) return;
    emit(BrowseState(source: BrowseSource.genre(genreId), isLoading: true));
    await _loadFirstPage();
  }

  Future<PagedMovies> _fetch(int page) => switch (state.source.kind) {
        BrowseKind.genre => _repository.byGenre(state.source.genreId!, page: page),
        BrowseKind.topRated => _repository.topRated(page: page),
        BrowseKind.trending => _repository.trending(page: page),
        BrowseKind.plays => _repository.plays(state.source.query, page: page),
      };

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
    final source = state.source;
    try {
      final page = await _fetch(1);
      if (isClosed || state.source != source) return;
      emit(BrowseState(
        movies: _dedupe(page.movies),
        source: state.source,
        page: 1,
        hasMore: page.hasMore,
      ));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, error: describeError(error)));
    }
  }

  Future<void> loadMore() async {
    final current = state;
    if (current.isLoading || current.isLoadingMore || !current.hasMore) return;

    emit(current.copyWith(isLoadingMore: true, clearError: true));
    try {
      final next = await _fetch(current.page + 1);
      // Another list may have taken over while this page was in flight.
      if (isClosed || state.source != current.source) return;
      emit(current.copyWith(
        movies: _dedupe([...current.movies, ...next.movies]),
        page: current.page + 1,
        hasMore: next.hasMore,
        isLoadingMore: false,
      ));
    } catch (_) {
      if (isClosed) return;
      // Quiet failure: the grid stays exactly as it was.
      emit(current.copyWith(isLoadingMore: false, hasMore: false));
    }
  }

  List<Movie> _dedupe(List<Movie> movies) {
    final seen = <int>{};
    return movies.where((movie) => seen.add(movie.id)).toList();
  }
}
