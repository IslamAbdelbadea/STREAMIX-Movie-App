import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// The phone's own back button, delivered the way the engine delivers it.
Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pump();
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

  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  Future<void> openFilm(WidgetTester tester) async {
    await tester.tap(find.byType(MovieCard).first);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  final details = find.text('A hacker learns the truth about his reality.');

  testWidgets('on a desktop window a film opens beside the rail, not over it',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    expect(find.byType(NavigationRail), findsOneWidget);

    await openFilm(tester);

    expect(details, findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget,
        reason: 'the rail stays put while a film is open');
    final rail = tester.getRect(find.byType(NavigationRail));
    final page = tester.getRect(details);
    expect(page.left, greaterThanOrEqualTo(rail.right),
        reason: 'the film sits in the shell, to the right of the rail');
  });

  testWidgets('on a tablet a film opens beside the icon-only rail',
      (tester) async {
    await pumpShell(tester, const Size(834, 1112));

    await openFilm(tester);

    expect(details, findsOneWidget);
    final railWidget = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(railWidget.extended, isFalse, reason: 'the tablet rail is icon-only');
    expect(tester.getRect(details).left,
        greaterThanOrEqualTo(tester.getRect(find.byType(NavigationRail)).right));
  });

  testWidgets('on a phone the bottom bar goes away while a film is open',
      (tester) async {
    await pumpShell(tester, const Size(430, 932));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await openFilm(tester);

    expect(details, findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing,
        reason: 'a page covers the whole screen, as it does today');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('system back closes the film before the tab logic runs',
      (tester) async {
    final platform = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      platform.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpShell(tester, const Size(430, 932));
    await openFilm(tester);

    await _systemBack(tester);
    await tester.pumpAndSettle();

    expect(details, findsNothing, reason: 'the page is what back closes');
    expect(find.byType(MovieCard), findsWidgets, reason: 'and the tab is under it');
    expect(find.text('Press back again to exit'), findsNothing,
        reason: 'closing a page is not the same as asking to leave');
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
  });

  testWidgets('system back with no page open still runs the tab logic',
      (tester) async {
    final platform = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      platform.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpShell(tester, const Size(430, 932));

    await _systemBack(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Press back again to exit'), findsOneWidget,
        reason: 'with nothing open, the first press still asks');
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
  });

  testWidgets('a rail destination closes the open film and switches tab',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    await openFilm(tester);
    expect(details, findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_outlined).first);
    await tester.pumpAndSettle();

    expect(details, findsNothing, reason: 'the film closes with the tab change');
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.selectedIndex, 1);
  });
}
