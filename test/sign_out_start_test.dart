import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/first_run.dart';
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
import 'package:streamix/features/auth/register_screen.dart';
import 'package:streamix/features/onboarding/onboarding_screen.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/features/splash/splash_screen.dart';

const _film =
    Movie(id: 603, title: 'The Matrix', overview: '', voteAverage: 8.2, voteCount: 10);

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
  Future<WatchProviders> watchProviders(int movieId,
          {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [];
}

Future<void> _ready(WidgetTester tester) async {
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signing out clears the flag that let the app open into browsing', () async {
    SharedPreferences.setMockInitialValues({FirstRun.seenKey: true});
    expect(await FirstRun.seen(), isTrue);

    await FirstRun.reset();

    expect(await FirstRun.seen(), isFalse,
        reason: 'after a sign-out the app owes the start screen, not home');
  });

  testWidgets('after a sign-out the next launch offers the three ways in again',
      (tester) async {
    // What the device holds the moment after a sign-out: onboarding done, and
    // no account and no accepted guest visit.
    SharedPreferences.setMockInitialValues({OnboardingScreen.completedKey: true});
    await _ready(tester);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const SplashScreen(),
      routes: {
        OnboardingScreen.routeName: (_) => const OnboardingScreen(),
        MainScreen.routeName: (_) => const MainScreen(),
        LoginScreen.routeName: (_) => const LoginScreen(),
      },
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(RegisterScreen), findsOneWidget,
        reason: 'the start screen, not the shell');
    expect(find.byType(MainScreen), findsNothing,
        reason: 'signed out must never leave you inside the app');
    expect(find.text(LocalizationService().t('continue_as_guest')), findsOneWidget);
    expect(find.text(LocalizationService().t('sign_in')), findsOneWidget);
  });

  testWidgets('sign-up offers the guest way in even when it was opened from sign-in',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _ready(tester);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const RegisterScreen(),
    ));
    await tester.pump();

    final guest = find.text(LocalizationService().t('continue_as_guest'));
    expect(guest, findsOneWidget,
        reason: 'a visitor who chose sign-up still gets out without an account');
    expect(find.byType(OutlinedButton), findsNothing,
        reason: 'it is a way out at text weight, not a second button');
    // Not merely present in the tree: on screen without scrolling, which is
    // what was reported missing when it lived at the bottom of the form.
    expect(tester.getBottomLeft(guest).dy, lessThanOrEqualTo(844));
  });
}
