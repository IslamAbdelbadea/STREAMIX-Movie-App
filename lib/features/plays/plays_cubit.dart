import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/plays/play_catalog.dart';
import '../../data/tmdb/movie_repository.dart';

class PlaysState {
  const PlaysState({
    this.curated = const [],
    this.results = const [],
    this.query = '',
    this.isLoading = false,
    this.isSearching = false,
    this.error,
  });

  /// The short list of plays TMDb is known to hold.
  final List<Movie> curated;

  /// What a search returned. Empty while the field is empty.
  final List<Movie> results;
  final String query;
  final bool isLoading;
  final bool isSearching;
  final String? error;

  bool get hasQuery => query.trim().isNotEmpty;
  List<Movie> get visible => hasQuery ? results : curated;

  PlaysState copyWith({
    List<Movie>? curated,
    List<Movie>? results,
    String? query,
    bool? isLoading,
    bool? isSearching,
    String? error,
    bool clearError = false,
  }) =>
      PlaysState(
        curated: curated ?? this.curated,
        results: results ?? this.results,
        query: query ?? this.query,
        isLoading: isLoading ?? this.isLoading,
        isSearching: isSearching ?? this.isSearching,
        error: clearError ? null : (error ?? this.error),
      );
}

/// Theatre plays. TMDb has no plays category, so this shows a checked short
/// list and searches TMDb's film titles for the rest.
class PlaysCubit extends Cubit<PlaysState> {
  PlaysCubit(this._repository) : super(const PlaysState());

  final MovieRepository _repository;
  int _requestId = 0;

  Future<void> load() async {
    if (state.curated.isNotEmpty) return;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final curated = await _repository.byIds(PlayCatalog.ids);
      if (isClosed) return;
      emit(state.copyWith(curated: curated, isLoading: false));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, error: describeError(error)));
    }
  }

  Future<void> search(String value) async {
    final query = value.trim();
    final id = ++_requestId;
    if (query.isEmpty) {
      emit(state.copyWith(query: '', results: const [], isSearching: false, clearError: true));
      return;
    }
    emit(state.copyWith(query: query, isSearching: true, clearError: true));
    try {
      final page = await _repository.plays(query);
      if (isClosed || id != _requestId) return;
      emit(state.copyWith(results: page.movies, isSearching: false));
    } catch (error) {
      if (isClosed || id != _requestId) return;
      emit(state.copyWith(isSearching: false, results: const [], error: describeError(error)));
    }
  }
}
