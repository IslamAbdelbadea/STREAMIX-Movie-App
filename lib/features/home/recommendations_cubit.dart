import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/ratings/rating_repository.dart';
import '../../data/recommender/streamix_model.dart';
import '../../data/tmdb/movie_repository.dart';

class RecommendationsState {
  const RecommendationsState({
    this.movies = const [],
    this.isLoading = false,
    this.error,
  });

  final List<Movie> movies;
  final bool isLoading;
  final String? error;

  bool get hasMovies => movies.isNotEmpty;
}

/// Turns the person's own ratings into a row of films, on the device.
class RecommendationsCubit extends Cubit<RecommendationsState> {
  RecommendationsCubit(this._repository, this._ratings) : super(const RecommendationsState());

  final MovieRepository _repository;
  final RatingRepository _ratings;

  /// Recomputes when the ratings change. Cheap enough to redo on every tap:
  /// one 32x32 solve and a scan of the item factors.
  Future<void> refresh() async {
    if (!_ratings.canRecommend) {
      if (state.movies.isNotEmpty || state.isLoading) {
        emit(const RecommendationsState());
      }
      return;
    }

    final model = StreamixModel.instance;
    if (model == null) return;

    emit(RecommendationsState(movies: state.movies, isLoading: true));
    try {
      final watch = Stopwatch()..start();
      final recommendations = model.recommend(
        ratings: _ratings.ratings,
        k: 12,
        titles: _ratings.titles,
      );
      final movies = await _repository.byIds(
        recommendations.map((r) => r.tmdbId).toList(),
      );
      watch.stop();
      debugPrint('On-device recommendations: ${movies.length} films in ${watch.elapsedMilliseconds} ms');
      if (isClosed) return;
      emit(RecommendationsState(movies: movies));
    } catch (error) {
      if (isClosed) return;
      emit(RecommendationsState(error: describeError(error)));
    }
  }
}
