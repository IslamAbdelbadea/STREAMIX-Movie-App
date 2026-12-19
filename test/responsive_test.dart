import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/responsive.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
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
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);
  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('breakpoints', () {
    test('a phone is compact, a tablet is medium, a desktop is expanded', () {
      expect(AppBreakpoints.of(390), WindowSize.compact);
      expect(AppBreakpoints.of(599), WindowSize.compact);
      expect(AppBreakpoints.of(600), WindowSize.medium);
      expect(AppBreakpoints.of(834), WindowSize.medium);
      expect(AppBreakpoints.of(1024), WindowSize.expanded);
      expect(AppBreakpoints.of(1440), WindowSize.expanded);
    });

    test('a desktop window is not a wider phone', () {
      // Cards grow, gutters grow, and the page is capped rather than stretched.
      expect(WindowSize.expanded.rowCardWidth, greaterThan(WindowSize.compact.rowCardWidth));
      expect(WindowSize.expanded.gutter, greaterThan(WindowSize.compact.gutter));
      expect(WindowSize.expanded.contentMaxWidth, lessThanOrEqualTo(1300));
      expect(WindowSize.compact.contentMaxWidth, double.infinity);
    });

    test('a rail replaces the bottom bar once there is room', () {
      expect(WindowSize.compact.usesNavigationRail, isFalse);
      expect(WindowSize.medium.usesNavigationRail, isTrue);
      expect(WindowSize.expanded.usesNavigationRail, isTrue);
    });
  });

  group('the shell lays out for the window it is in', () {
    Future<void> pumpShell(WidgetTester tester, Size size) async {
      SharedPreferences.setMockInitialValues({});
      Services.useMovie(_Fake());
      await RatingRepository.instance.load();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.dark(), home: const MainScreen()));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }

    testWidgets('a phone gets the bottom bar', (tester) async {
      await pumpShell(tester, const Size(390, 844));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tablet gets a rail, not a stretched bottom bar', (tester) async {
      await pumpShell(tester, const Size(834, 1112));

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a desktop window gets an extended rail and a centred page', (tester) async {
      await pumpShell(tester, const Size(1440, 900));

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isTrue);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
