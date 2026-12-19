import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../core/sensitive_content.dart';
import '../../data/models/movie.dart';
import '../../data/recommender/content_recommender.dart';
import '../../data/recommender/streamix_model.dart';
import '../../data/models/movie_details.dart';
import '../../data/models/watch_providers.dart';
import '../../data/tmdb/movie_repository.dart';

/// Where the provider lookup has got to. Explicit, so the film page can show a
/// skeleton, a row, an honest empty line or a retry instead of a gap.
enum ProvidersStatus { loading, ready, empty, failed }

class DetailsState {
  const DetailsState({
    this.details,
    this.isLoading = true,
    this.error,
    this.similarFromModel,
    this.providers,
    this.providersStatus = ProvidersStatus.loading,
    this.hiddenByFilter = false,
  });

  final MovieDetails? details;
  final bool isLoading;
  final String? error;

  /// True when the row under the film comes from the on-device model rather
  /// than TMDb's own "similar" list.
  final List<Movie>? similarFromModel;

  /// Where to watch, once TMDb has answered.
  final WatchProviders? providers;

  final ProvidersStatus providersStatus;

  /// True when the sensitive-content filter hides this title. The page then
  /// shows a short notice instead of the film.
  final bool hiddenByFilter;

  /// Two async paths write this state: the provider lookup and the on-device
  /// model row. Each one merges into what is already there, so whichever
  /// answers last cannot wipe the other.
  DetailsState copyWith({
    MovieDetails? details,
    bool? isLoading,
    String? error,
    bool clearError = false,
    List<Movie>? similarFromModel,
    WatchProviders? providers,
    ProvidersStatus? providersStatus,
    bool? hiddenByFilter,
  }) {
    return DetailsState(
      details: details ?? this.details,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      similarFromModel: similarFromModel ?? this.similarFromModel,
      providers: providers ?? this.providers,
      providersStatus: providersStatus ?? this.providersStatus,
      hiddenByFilter: hiddenByFilter ?? this.hiddenByFilter,
    );
  }
}

class MovieDetailsCubit extends Cubit<DetailsState> {
  MovieDetailsCubit(this._repository, this.movieId, {this.isTv = false})
      : super(const DetailsState());

  final bool isTv;

  final MovieRepository _repository;
  final int movieId;

  /// Public so the page can offer a retry without reloading the whole film.
  Future<void> reloadProviders() async {
    if (isClosed) return;
    emit(state.copyWith(providersStatus: ProvidersStatus.loading));
    await _loadProviders();
  }

  Future<void> _loadProviders() async {
    try {
      final providers =
          await _repository.watchProviders(movieId, isTv: isTv);
      if (isClosed) return;
      emit(state.copyWith(
        providers: providers,
        providersStatus: providers.isEmpty ? ProvidersStatus.empty : ProvidersStatus.ready,
      ));
    } catch (error) {
      debugPrint('Watch providers unavailable: $error');
      if (isClosed) return;
      emit(state.copyWith(providersStatus: ProvidersStatus.failed));
    }
  }

  Future<void> load() async {
    emit(const DetailsState());
    MovieDetails details;
    try {
      details = await _repository.details(movieId, isTv: isTv);
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, error: describeError(error)));
      return;
    }
    if (isClosed) return;

    // A title the filter hides must not open even when its id is known: the
    // search results, a person's filmography and the cross-kind row can all
    // hand one over.
    if (SensitiveContentService().isEnabled) {
      final hidden = details.movie.adult || await _repository.isSensitive(movieId, isTv: isTv);
      if (isClosed) return;
      if (hidden) {
        emit(state.copyWith(isLoading: false, hiddenByFilter: true));
        return;
      }
    }

    emit(state.copyWith(details: details, isLoading: false));

    unawaited(_loadProviders());

    // The on-device recommender is built from a film dataset, so it only ever
    // answers with films. A series id can collide with a film id in its item
    // space, which would put unrelated films on a series page and hide the
    // series TMDb actually lists as similar. Series pages keep TMDb's row.
    if (isTv) return;

    try {
      // A film already in the collection row one screen above is not a
      // similarity, it is a repeat.
      final exclude = <int>{};
      final collectionId = details.collectionId;
      if (collectionId != null) {
        try {
          final parts = await _repository.collection(collectionId);
          if (parts != null) exclude.addAll(parts.movies.map((m) => m.id));
        } catch (error) {
          debugPrint('Collection row ids unavailable for the similar row: $error');
        }
      }

      final movies = await _similarMovies(movieId, details, exclude);
      if (movies.isEmpty || isClosed) return;
      emit(state.copyWith(
        similarFromModel: await _repository.filterSensitive(movies),
      ));
    } catch (error) {
      // The TMDb list is already on screen; a better row is an improvement, not
      // the only thing worth showing.
      debugPrint('Similar row skipped: $error');
    }
  }

  /// The films for the similar row, best source first.
  ///
  /// The content index knows what a film is about, which is what "similar"
  /// means, so it answers first. It only covers films up to its build date, so
  /// the on-device matrix answers for older films it knows. For a film neither
  /// knows, the candidates are chosen from TMDb by the film's specific tags,
  /// because TMDb's own similar list lets a shared "sequel" tag win. The page
  /// keeps TMDb's re-ranked list while this runs.
  Future<List<Movie>> _similarMovies(
    int movieId,
    MovieDetails details,
    Set<int> exclude,
  ) async {
    final cache = SimilarRowCache.instance;
    final cached = await cache.read(movieId);
    if (cached != null && cached.isNotEmpty) {
      final ids = cached.where((id) => !exclude.contains(id)).toList();
      if (ids.isNotEmpty) return _repository.byIds(ids);
    }

    final index = await ContentRecommender.ensureLoaded();
    final fromIndex = index?.neighboursOf(movieId, k: 12, exclude: exclude) ?? const <int>[];
    if (fromIndex.isNotEmpty) {
      await cache.remember(movieId, fromIndex);
      return _repository.byIds(fromIndex);
    }

    final model = StreamixModel.instance;
    if (model != null && model.contains(movieId)) {
      final ids = model
          .similarTo(tmdbId: movieId, k: 12, exclude: exclude)
          .map((r) => r.tmdbId)
          .toList();
      if (ids.isNotEmpty) {
        await cache.remember(movieId, ids);
        return _repository.byIds(ids);
      }
    }

    // One discover request, only for a film neither on-device source knows.
    final picked = await _repository.similarByKeywords(
      details.keywords,
      movieId: movieId,
      exclude: exclude,
    );
    if (picked.isNotEmpty) {
      await cache.remember(movieId, picked.map((m) => m.id).toList());
    }
    return picked;
  }
}
