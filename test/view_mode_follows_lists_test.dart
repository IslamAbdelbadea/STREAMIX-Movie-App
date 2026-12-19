import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/view_mode.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/movie_details_screen.dart';
import 'package:streamix/features/home/home_tab.dart';
import 'package:streamix/widgets/movie_card.dart';
import 'package:streamix/widgets/movie_list_tile.dart';

const _film = Movie(
  id: 603,
  title: 'The Matrix',
  overview: 'A hacker learns the truth.',
  releaseDate: '1999-03-31',
  voteAverage: 8.2,
  voteCount: 24000,
  runtime: 136,
  genreIds: [28, 878],
);

const _similar = Movie(
  id: 604,
  title: 'The Matrix Reloaded',
  overview: 'Neo learns more.',
  releaseDate: '2003-05-15',
  voteAverage: 7.1,
  voteCount: 9000,
  runtime: 138,
  genreIds: [28, 878],
);

class _Fake extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async =>
      const PagedMovies(movies: [_film, _similar], page: 1, totalPages: 1, totalResults: 2);
  @override
  Future<PagedMovies> topRated({int page = 1}) async =>
      const PagedMovies(movies: [_film, _similar], page: 1, totalPages: 1, totalResults: 2);
  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async =>
      const PagedMovies(movies: [_film, _similar], page: 1, totalPages: 1, totalResults: 2);
  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [], videos: [], similar: [_similar]);
  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      const WatchProviders(region: 'EG', link: null, providers: []);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Services.useMovie(_Fake());
    await RatingRepository.instance.load();
    ViewModeService().resetForTesting();
  });

  tearDown(() => ViewModeService().resetForTesting());

  testWidgets('home keeps its poster shelves in the poster layout', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HomeTab())));
    await tester.pumpAndSettle();

    expect(find.byType(MovieCard), findsWidgets);
    expect(find.byType(MovieListTile), findsNothing);
  });

  testWidgets('home draws rows when the row layout is chosen', (tester) async {
    await ViewModeService().set(CollectionView.list);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HomeTab())));
    await tester.pumpAndSettle();

    expect(find.byType(MovieListTile), findsWidgets);
    expect(find.byType(MovieCard), findsNothing);
  });

  /// The similar films sit far below the fold of a details page, and a sliver
  /// that was never laid out holds no widgets to find. A tall surface puts the
  /// whole page on screen.
  Future<void> openDetails(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: MovieDetailsScreen(movie: _film)));
    await tester.pumpAndSettle();
  }

  testWidgets('similar films follow the row layout too', (tester) async {
    await ViewModeService().set(CollectionView.list);
    await openDetails(tester);

    expect(find.byType(MovieListTile), findsWidgets);
  });

  testWidgets('similar films stay a strip in the poster layout', (tester) async {
    await openDetails(tester);

    expect(find.byType(MovieCard), findsWidgets);
    expect(find.byType(MovieListTile), findsNothing);
  });
}
