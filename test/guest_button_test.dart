import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/auth/login_screen.dart';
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

  testWidgets('browsing without an account works from the sign-in screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Services.useMovie(_Fake());
    await RatingRepository.instance.load();
    await LocalizationService().init();

    // The test font draws every glyph as a full square, so text that fits on a
    // device can overflow here. Only that class of error is ignored.
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const LoginScreen(),
      routes: {MainScreen.routeName: (_) => const MainScreen()},
    ));
    await tester.pumpAndSettle();

    final guest = find.text(LocalizationService().t('continue_as_guest'));
    expect(guest, findsOneWidget);

    await tester.tap(guest);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
