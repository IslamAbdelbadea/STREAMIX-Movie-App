import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/recommender/streamix_model.dart';
import '../../data/models/movie_details.dart';
import '../../data/tmdb/movie_repository.dart';

class DetailsState {
  const DetailsState({
    this.details,
    this.isLoading = true,
    this.error,
    this.similarFromModel,
  });

  final MovieDetails? details;
  final bool isLoading;
  final String? error;

  /// True when the row under the film comes from the on-device model rather
  /// than TMDb's own "similar" list.
  final List<Movie>? similarFromModel;
}

class MovieDetailsCubit extends Cubit<DetailsState> {
  MovieDetailsCubit(this._repository, this.movieId) : super(const DetailsState());

  final MovieRepository _repository;
  final int movieId;

  Future<void> load() async {
    emit(const DetailsState());
    MovieDetails details;
    try {
      details = await _repository.details(movieId);
    } catch (error) {
      emit(DetailsState(isLoading: false, error: describeError(error)));
      return;
    }

    emit(DetailsState(details: details, isLoading: false));
    final model = StreamixModel.instance;
    if (model == null || !model.contains(movieId)) return;

    try {
      final recommendations = model.similarTo(tmdbId: movieId, k: 12);
      if (recommendations.isEmpty) return;
      final movies = await _repository.byIds(
        recommendations.map((r) => r.tmdbId).toList(),
      );
      if (movies.isEmpty || isClosed) return;
      emit(DetailsState(
        details: details,
        isLoading: false,
        similarFromModel: movies,
      ));
    } catch (error) {
      // The TMDb list is already on screen; the model is the better row, not the only one.
      debugPrint('Model similar row skipped: $error');
    }
  }
}
