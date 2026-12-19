import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/home/home_tab.dart';
import 'package:streamix/features/shell/home_shell.dart';

const _film = Movie(id: 603, title: 'The Matrix', overview: '', voteAverage: 8.2, voteCount: 10);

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
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);
  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
  });

  tearDown(Services.reset);

  test('Arabic asks TMDb for ar-SA and for Arabic artwork', () {
    final params = TmdbClient.languageParams(arabic: true);
    expect(params['language'], 'ar-SA');
    expect(params['include_image_language'], 'ar,en,null',
        reason: 'Arabic first, then English and textless as the fallback');
  });

  test('English asks for en-US and still accepts textless artwork', () {
    final params = TmdbClient.languageParams(arabic: false);
    expect(params['language'], 'en-US');
    expect(params['include_image_language'], 'en,null');
  });

  testWidgets('switching language rebuilds the tabs, not just their text',
      (tester) async {
    Services.useMovie(_Fake());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pump();
    final before = tester.element(find.byType(HomeTab));

    LocalizationService().setLocale(const Locale('ar'));
    await tester.pump();
    final after = tester.element(find.byType(HomeTab));

    expect(identical(before, after), isFalse,
        reason: 'the tab is rebuilt so its data is refetched in Arabic');

    LocalizationService().setLocale(const Locale('en'));
  });
}
