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

  /// In the index, on taste, and rated by almost nobody: it must not reach the
  /// personal row.
  static const int obscure = 777;

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async {
    asked.add(tmdbIds);
    return [
      for (final id in tmdbIds)
        Movie(
          id: id,
          title: 'Film $id',
          voteCount: id == obscure ? 3 : 5000,
        ),
    ];
  }

  @override
  Future<List<Movie>> recentTopRated({int years = 8, int limit = 12}) async => const [
        Movie(id: 501, title: 'Recent One', voteCount: 9000, voteAverage: 8.4),
        Movie(id: 502, title: 'Recent Two', voteCount: 8000, voteAverage: 8.2),
      ];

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
    // The personal row is the blend: the content pick first, then the two
    // collaborative ids it outranks, with the hidden one gone.
    expect(cubit.state.nearYourLikes.map((m) => m.id), [21, 11, 12]);
    // Every id either row proposed reached the gate, the hidden one included.
    expect(repository.judged, containsAll([11, _FakeRepository.hidden, 12, 21]));
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test('the personal row is six parts content to four parts collaborative', () {
    // Both lists are scored on rank, so a film both models like beats a film
    // only one of them put first.
    final blended = RecommendationsCubit.blendIds(
      content: const [100, 200, 300],
      collaborative: const [300, 400, 500],
      contentWeight: 0.6,
    );
    // 300: 0.6/3 + 0.4/1 = 0.6; 100: 0.6; tie broken by map order, then 200
    // at 0.3, 400 at 0.2, 500 at 0.133.
    expect(blended.take(3), containsAll([300, 100, 200]));
    expect(blended.skip(3), [400, 500]);
  });

  test('a film nobody has voted on never reaches the personal row', () async {
    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(
      repository,
      RatingRepository.instance,
      collaborative: (ratings, k) => const [
        Recommendation(tmdbId: 11, movieId: 1, score: 3),
        Recommendation(tmdbId: 12, movieId: 3, score: 1),
      ],
      content: (ratings, k) => const [
        ContentPick(
          tmdbId: _FakeRepository.obscure,
          score: 9,
          anchorTmdbId: 862,
          anchorTitle: 'Toy Story',
        ),
        ContentPick(
          tmdbId: 21,
          score: 2,
          anchorTmdbId: 863,
          anchorTitle: 'Toy Story 2',
        ),
      ],
    );

    await cubit.refresh();

    final ids = cubit.state.nearYourLikes.map((m) => m.id).toList();
    expect(ids, isNot(contains(_FakeRepository.obscure)));
    expect(ids, contains(21));
    expect(ids, contains(11));
    await cubit.close();
  });

  test('with no content index the personal row falls back to the collaborative list', () async {
    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(
      repository,
      RatingRepository.instance,
      collaborative: (ratings, k) => const [
        Recommendation(tmdbId: 11, movieId: 1, score: 3),
        Recommendation(tmdbId: 12, movieId: 3, score: 1),
      ],
      content: (ratings, k) => const [],
    );

    await cubit.refresh();

    // The row never goes blank: the collaborative half carries it alone.
    expect(cubit.state.nearYourLikes.map((m) => m.id), [11, 12]);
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

    // No personal row, and the films the model would have proposed are never
    // fetched; the page fills the gap with the recent highest-rated row.
    expect(cubit.state.fromRatings, isEmpty);
    expect(cubit.state.nearYourLikes, isEmpty);
    expect(cubit.state.recentTopRated, isNotEmpty);
    expect(repository.asked, isEmpty);
    await cubit.close();
  });

  test('with no personal row, the recent highest-rated row takes its place', () async {
    await RatingRepository.instance.clearAll();
    await RatingRepository.instance.setRating(862, 5);
    expect(RatingRepository.instance.canRecommend, isFalse);

    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(repository, RatingRepository.instance);

    await cubit.refresh();

    expect(cubit.state.recentTopRated, isNotEmpty,
        reason: 'a person who has not rated enough still gets a row');
    expect(cubit.state.fromRatings, isEmpty);
    expect(repository.judged, isNotEmpty,
        reason: 'the row goes through the same content gate as every other row');
    await cubit.close();
  });

  test('once the personal row exists, the recent row goes away', () async {
    await RatingRepository.instance.clearAll();
    await RatingRepository.instance.setRating(862, 5);
    await RatingRepository.instance.setRating(863, 5);
    await RatingRepository.instance.setRating(10193, 5);
    expect(RatingRepository.instance.canRecommend, isTrue);

    final repository = _FakeRepository();
    final cubit = RecommendationsCubit(
      repository,
      RatingRepository.instance,
      collaborative: (ratings, k) => const [
        Recommendation(tmdbId: 11, movieId: 1, score: 3),
      ],
      content: (ratings, k) => const [],
    );

    await cubit.refresh();

    expect(cubit.state.fromRatings, isNotEmpty);
    expect(cubit.state.recentTopRated, isEmpty);
    await cubit.close();
  });
}
