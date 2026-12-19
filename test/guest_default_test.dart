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
import 'package:streamix/core/first_run.dart';
import 'package:streamix/features/auth/login_screen.dart';
import 'package:streamix/features/auth/register_screen.dart';
import 'package:streamix/features/onboarding/onboarding_screen.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/features/splash/splash_screen.dart';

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

Future<void> _ready(WidgetTester tester) async {
  Services.useMovie(_Fake());
  await RatingRepository.instance.load();
  await LocalizationService().init();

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

  testWidgets('a first-run visitor sees the account screen, with a guest way in',
      (tester) async {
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
        reason: 'the first run introduces what an account is for');
    expect(find.text(LocalizationService().t('continue_as_guest')), findsOneWidget,
        reason: 'and the guest way in sits underneath it');
  });

  testWidgets('once the account screen has been seen, the app opens into browsing',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      OnboardingScreen.completedKey: true,
      FirstRun.seenKey: true,
    });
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

    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.byType(RegisterScreen), findsNothing);
  });

  testWidgets('finishing onboarding lands on the account screen, and a guest can continue',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _ready(tester);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const OnboardingScreen(),
      routes: {
        MainScreen.routeName: (_) => const MainScreen(),
        LoginScreen.routeName: (_) => const LoginScreen(),
      },
    ));
    await tester.pumpAndSettle();

    final next = LocalizationService().t('next');
    for (var page = 0; page < 4; page++) {
      await tester.tap(find.text(next));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(LocalizationService().t('get_started')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(RegisterScreen), findsOneWidget);

    await tester.tap(find.text(LocalizationService().t('continue_as_guest')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MainScreen), findsOneWidget,
        reason: 'browsing without an account is still a choice on this screen');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(FirstRun.seenKey), isTrue,
        reason: 'the introduction is shown once, not on every launch');
  });
}
