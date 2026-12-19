import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/recommender/content_recommender.dart';
import 'package:streamix/data/recommender/streamix_model.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/home/recommendations_cubit.dart';

/// A repository that answers from a fixed list and hides one film, so the test
/// can see both which ids each row asked for and that every one of them went
/// through the content gate.
class _FakeRepository extends MovieRepository {
  _FakeRepository() : super(client: TmdbClient());

  final List<List<int>> asked = [];
  final List<int> judged = [];

  static const int hidden = 603;

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async {
    asked.add(tmdbIds);
    return [for (final id in tmdbIds) Movie(id: id, title: 'Film $id')];
  }

  @override
  Future<List<Movie>> filterSensitive(List<Movie> movies) async {
    judged.addAll(movies.map((movie) => movie.id));
    return [
      for (final movie in movies)
        if (movie.id != hidden) movie,
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'movie_ratings': '{"862":5,"863":5,"10193":5}',
    });
    await RatingRepository.instance.load();
  });

  test('both rows are judged by the content gate, and keep their order', () async {
    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(
      repository,
      RatingRepository.instance,
      collaborative: (ratings, k) => const [
        Recommendation(tmdbId: 11, movieId: 1, score: 3),
        Recommendation(tmdbId: _FakeRepository.hidden, movieId: 2, score: 2),
        Recommendation(tmdbId: 12, movieId: 3, score: 1),
      ],
      content: (ratings, k) => const [
        ContentPick(
          tmdbId: 21,
          score: 2,
          anchorTmdbId: 862,
          anchorTitle: 'Toy Story',
        ),
        ContentPick(
          tmdbId: _FakeRepository.hidden,
          score: 1,
          anchorTmdbId: 863,
          anchorTitle: 'Toy Story 2',
        ),
      ],
    );

    await cubit.refresh();

    expect(cubit.state.fromRatings.map((m) => m.id), [11, 12]);
    expect(cubit.state.nearYourLikes.map((m) => m.id), [21]);
    // Every id either row proposed reached the gate, the hidden one included.
    expect(repository.judged, containsAll([11, _FakeRepository.hidden, 12, 21]));
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test('below the rating floor both rows stay empty', () async {
    // Two ratings is below the floor of three, whatever the previous test left
    // behind.
    await RatingRepository.instance.clearAll();
    await RatingRepository.instance.setRating(862, 5);
    await RatingRepository.instance.setRating(863, 4);
    expect(RatingRepository.instance.canRecommend, isFalse);

    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(
      repository,
      RatingRepository.instance,
      collaborative: (ratings, k) => const [
        Recommendation(tmdbId: 11, movieId: 1, score: 3),
      ],
    );

    await cubit.refresh();

    expect(cubit.state.hasMovies, isFalse);
    expect(repository.asked, isEmpty);
    await cubit.close();
  });
}
