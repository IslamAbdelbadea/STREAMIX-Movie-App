import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/rail_preference.dart';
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
  Future<PagedMovies> trending({int page = 1}) async => const PagedMovies(
      movies: [_film], page: 1, totalPages: 1, totalResults: 1);

  @override
  Future<PagedMovies> topRated({int page = 1}) async =>
      const PagedMovies.empty();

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
    RailPreferenceService().resetForTesting();
    Services.useMovie(_FakeMovies());
    Services.useSearch(_FakeSearch());
    await RatingRepository.instance.load();
    await SearchHistoryRepository.instance.load();
    await StreamixModel.ensureLoaded();
  });

  tearDown(() {
    Services.reset();
    RailPreferenceService().resetForTesting();
  });

  Future<void> pumpShell(WidgetTester tester, Size size,
      {TextDirection direction = TextDirection.ltr,
      String language = 'en'}) async {
    LocalizationService().setLocale(Locale(language));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: const MainScreen(),
      ),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  NavigationRail rail(WidgetTester tester) =>
      tester.widget<NavigationRail>(find.byType(NavigationRail));

  testWidgets('a wide window opens the labelled rail, a small one the icons',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    expect(rail(tester).extended, isTrue);

    await pumpShell(tester, const Size(834, 1112));
    expect(rail(tester).extended, isFalse,
        reason: 'the window rule still decides until someone chooses');
  });

  testWidgets('the control at the end of the rail collapses and expands it',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    final openWidth = tester.getSize(find.byType(NavigationRail)).width;

    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();

    expect(rail(tester).extended, isFalse);
    expect(rail(tester).labelType, NavigationRailLabelType.all);
    expect(tester.getSize(find.byType(NavigationRail)).width,
        lessThan(openWidth));

    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();

    expect(rail(tester).extended, isTrue);
    expect(rail(tester).labelType, NavigationRailLabelType.none);
  });

  testWidgets('a collapsed rail stays collapsed on a wide window',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();
    expect(rail(tester).extended, isFalse);

    // The same wide window again, as if the app had been reopened.
    RailPreferenceService().resetForTesting();
    await RailPreferenceService().init();
    await pumpShell(tester, const Size(1440, 900));

    expect(rail(tester).extended, isFalse,
        reason: 'the choice wins over the window, and it is remembered');
  });

  testWidgets('an expanded rail stays expanded on a small window',
      (tester) async {
    await pumpShell(tester, const Size(834, 1112));
    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();
    expect(rail(tester).extended, isTrue);

    RailPreferenceService().resetForTesting();
    await RailPreferenceService().init();
    await pumpShell(tester, const Size(834, 1112));

    expect(rail(tester).extended, isTrue);
  });

  testWidgets('the choice is written where a relaunch can read it',
      (tester) async {
    await pumpShell(tester, const Size(1440, 900));
    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('rail_expanded'), isFalse);
  });

  testWidgets('a phone has no rail and so no control', (tester) async {
    await pumpShell(tester, const Size(430, 932));
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byKey(const ValueKey('rail-toggle')), findsNothing);
  });

  testWidgets('the chevron points the way the rail moves, in both directions',
      (tester) async {
    Icon icon() => tester.widget<Icon>(find.descendant(
        of: find.byKey(const ValueKey('rail-toggle')),
        matching: find.byType(Icon)));

    // The glyph is drawn as chosen: chevron icons carry matchTextDirection, so
    // without this the RTL layout mirrors the arrow back to the other way.
    void expectUnmirrored() =>
        expect(icon().textDirection, TextDirection.ltr,
            reason: 'the arrow that is chosen is the arrow that is drawn');

    await pumpShell(tester, const Size(1440, 900));
    expectUnmirrored();
    expect(icon().icon, Icons.chevron_left,
        reason: 'an English rail sits on the left and collapses to the left');

    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();
    expectUnmirrored();
    expect(icon().icon, Icons.chevron_right,
        reason: 'an English rail that is collapsed opens to the right');

    // The language, not the ambient Directionality, decides: the shell is
    // built above the Directionality that wraps it, which is how the Arabic
    // rail ended up with the English arrow.
    await RailPreferenceService().setExpanded(true);
    RailPreferenceService().resetForTesting();
    await RailPreferenceService().init();
    await pumpShell(tester, const Size(1440, 900), language: 'ar');
    expect(rail(tester).extended, isTrue);
    expectUnmirrored();
    expect(icon().icon, Icons.chevron_right,
        reason: 'an Arabic rail sits on the right and collapses to the right');

    await tester.tap(find.byKey(const ValueKey('rail-toggle')));
    await tester.pumpAndSettle();
    expect(rail(tester).extended, isFalse);
    expectUnmirrored();
    expect(icon().icon, Icons.chevron_left,
        reason: 'a collapsed Arabic rail opens to the left');

    LocalizationService().setLocale(const Locale('en'));
  });
}
