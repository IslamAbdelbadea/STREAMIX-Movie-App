import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/recommender/streamix_model.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/widgets/movie_card.dart';

const _film = Movie(
  id: 603,
  title: 'The Matrix',
  overview: 'A hacker learns the truth about his reality.',
  releaseDate: '1999-03-31',
  voteAverage: 8.2,
  voteCount: 24000,
  runtime: 136,
  genreIds: [28, 878],
);

class _FakeMovies extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);

  @override
  Future<PagedMovies> topRated({int page = 1}) async => const PagedMovies.empty();

  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);

  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
}

class _FakeSearch extends SearchRepository {
  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async => PagedMedia(
        items: [MediaItem(type: MediaType.movie, id: 603, title: 'The Matrix')],
        page: 1,
        totalPages: 1,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Services.useMovie(_FakeMovies());
    Services.useSearch(_FakeSearch());
    await RatingRepository.instance.load();
    await SearchHistoryRepository.instance.load();
    await StreamixModel.ensureLoaded();
  });

  tearDown(Services.reset);

  testWidgets('home to film to rating to search, without a network', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Home shows the film that the fake backend returned.
    expect(find.byType(MovieCard), findsWidgets);
    expect(find.text('The Matrix'), findsWidgets);

    // Open the film.
    await tester.tap(find.byType(MovieCard).first);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('A hacker learns the truth about his reality.'), findsOneWidget);

    // Rate it: the fourth star.
    final stars = find.byIcon(Icons.star_outline_rounded);
    expect(stars, findsWidgets);
    await tester.tap(stars.at(3));
    await tester.pumpAndSettle();
    expect(RatingRepository.instance.ratingFor(603), 4);

    // Back to home, then to search.
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.search_outlined));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'matrix');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('The Matrix'), findsWidgets);
    expect(SearchHistoryRepository.instance.entries.single.query, 'matrix');
  });

  testWidgets('the recommender is loaded and can score a rating history', (tester) async {
    final model = StreamixModel.instance;
    expect(model, isNotNull, reason: 'the model must load from the bundled asset');
    final results = model!.recommend(ratings: const {603: 5, 862: 4, 13: 5}, k: 5);
    expect(results, hasLength(5));
  });
}
