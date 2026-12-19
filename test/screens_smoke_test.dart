import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/movie_details_screen.dart';
import 'package:streamix/features/home/home_tab.dart';
import 'package:streamix/features/profile/profile_screen.dart';
import 'package:streamix/features/search/search_tab.dart';
import 'package:streamix/features/shell/home_shell.dart';

const _film = Movie(id: 603, title: 'The Matrix', overview: 'A hacker learns the truth.',
    releaseDate: '1999-03-31', voteAverage: 8.2, voteCount: 24000, runtime: 136, genreIds: [28, 878]);

class _Fake extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);
  @override
  Future<PagedMovies> topRated({int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);
  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);
  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [
        CastMember(id: 1, name: 'Keanu Reeves', character: 'Neo'),
      ], videos: [], similar: []);
  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      const WatchProviders(region: 'EG', link: null, providers: [
        WatchProvider(id: 8, name: 'Netflix'),
      ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Services.useMovie(_Fake());
    await RatingRepository.instance.load();
  });

  testWidgets('home only', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HomeTab())));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile only', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProfileScreen())));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('search only', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SearchTab()));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shell', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('details only', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: MovieDetailsScreen(movie: _film)));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);

    // Now rate it: the hint text grows, which is where a row can overflow.
    await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
