import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie.dart';
import '../../data/ratings/rating_repository.dart';
import '../../data/recommender/content_recommender.dart';
import '../../data/recommender/streamix_model.dart';
import '../../data/tmdb/movie_repository.dart';

/// The two recommendation rows.
///
/// [fromRatings] is the collaborative model: films the people who rated what
/// this person rated also rated. [nearYourLikes] is the content model: films
/// that are about the same things as the ones they liked. They answer different
/// questions, so they are two rows and not one mixed list.
class RecommendationsState {
  const RecommendationsState({
    this.fromRatings = const [],
    this.nearYourLikes = const [],
    this.recentTopRated = const [],
    this.isLoading = false,
    this.error,
  });

  final List<Movie> fromRatings;
  final List<Movie> nearYourLikes;

  /// What the page shows instead of a personal row when there are not enough
  /// ratings for one: other people's highest-rated recent films.
  final List<Movie> recentTopRated;
  final bool isLoading;
  final String? error;

  bool get hasMovies =>
      fromRatings.isNotEmpty || nearYourLikes.isNotEmpty || recentTopRated.isNotEmpty;
}

/// Turns the person's own ratings into two rows of films, on the device.
class RecommendationsCubit extends Cubit<RecommendationsState> {
  RecommendationsCubit(
    this._repository,
    this._ratings, {
    List<Recommendation> Function(Map<int, int> ratings, int k)? collaborative,
    List<ContentPick> Function(Map<int, int> ratings, int k)? content,
  })  : _collaborative = collaborative,
        _content = content,
        super(const RecommendationsState());

  final MovieRepository _repository;
  final RatingRepository _ratings;

  /// Test seams. In the app both are null and the shipped models are used.
  final List<Recommendation> Function(Map<int, int> ratings, int k)? _collaborative;
  final List<ContentPick> Function(Map<int, int> ratings, int k)? _content;

  static const int rowLength = 12;

  /// Recomputes when the ratings change. Cheap enough to redo on every tap:
  /// one 32x32 solve and a scan of the item factors.
  Future<void> refresh() async {
    if (!_ratings.canRecommend) {
      await _loadRecentTopRated();
      return;
    }

    final ratings = _ratings.ratings;

    emit(RecommendationsState(
      fromRatings: state.fromRatings,
      nearYourLikes: state.nearYourLikes,
      isLoading: true,
    ));
    try {
      final watch = Stopwatch()..start();
      // Both files are read here, on the first rating that makes a row worth
      // showing, rather than at startup: a first-time visitor never downloads
      // them, and the row has its own loading state while they arrive.
      final model = _collaborative != null ? null : await StreamixModel.ensureLoaded();
      final collaborative = _collaborative?.call(ratings, rowLength) ??
          model?.recommend(
            ratings: ratings,
            k: rowLength,
            titles: _ratings.titles,
          ) ??
          const <Recommendation>[];

      final contentModel = await ContentRecommender.ensureLoaded();
      final content = _content?.call(ratings, rowLength) ??
          contentModel?.similar(ratings, k: rowLength) ??
          const <ContentPick>[];

      // Both rows are fetched and judged the same way: the one filter and the
      // one certification decide what exists on this page, whatever model
      // proposed it.
      final rows = await Future.wait([
        _visible(collaborative.map((r) => r.tmdbId).toList()),
        _visible(content.map((c) => c.tmdbId).toList()),
      ]);
      watch.stop();
      debugPrint(
        'On-device recommendations: ${rows[0].length} from ratings, '
        '${rows[1].length} near your likes in ${watch.elapsedMilliseconds} ms',
      );
      if (isClosed) return;
      emit(RecommendationsState(
        fromRatings: rows[0],
        nearYourLikes: rows[1],
        recentTopRated: const [],
      ));
    } catch (error) {
      if (isClosed) return;
      emit(RecommendationsState(error: describeError(error)));
    }
  }

  /// The row for someone with no personal row yet. One request, no download:
  /// the page already carries the all-time list, so this one is the recent one.
  Future<void> _loadRecentTopRated() async {
    if (state.recentTopRated.isNotEmpty) return;
    emit(RecommendationsState(
      recentTopRated: state.recentTopRated,
      isLoading: true,
    ));
    try {
      final movies = await _repository.filterSensitive(
        await _repository.recentTopRated(),
      );
      if (isClosed) return;
      emit(RecommendationsState(recentTopRated: movies));
    } catch (error) {
      if (isClosed) return;
      emit(RecommendationsState(error: describeError(error)));
    }
  }

  /// One id list through the repository and the content gate, order kept.
  Future<List<Movie>> _visible(List<int> tmdbIds) async {
    if (tmdbIds.isEmpty) return const [];
    final movies = await _repository.byIds(tmdbIds);
    return _repository.filterSensitive(movies);
  }
}
