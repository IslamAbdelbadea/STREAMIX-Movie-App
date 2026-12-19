import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/settings/settings_screen.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/widgets/back_arrow.dart';

const _film = Movie(
    id: 603,
    title: 'The Matrix',
    overview: 'A hacker learns the truth.',
    releaseDate: '1999-03-31',
    voteAverage: 8.2,
    voteCount: 24000,
    runtime: 136,
    genreIds: [28, 878]);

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
      const WatchProviders(region: 'EG', link: null, providers: []);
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
    Services.useMovie(_Fake());
    await RatingRepository.instance.load();
    LocalizationService().setLocale(const Locale('en'));
  });

  testWidgets('system back on the first tab asks before it leaves the app',
      (tester) async {
    final platform = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      platform.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await _systemBack(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Press back again to exit'), findsOneWidget,
        reason: 'the first press has to say what a second press will do');
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), isEmpty,
        reason: 'one press must never close the app');

    await _systemBack(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), hasLength(1),
        reason: 'a second press inside two seconds is the one that leaves');
  });

  testWidgets('system back on a later tab returns to the first tab',
      (tester) async {
    final platform = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      platform.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainScreen()));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Search').last);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await _systemBack(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Press back again to exit'), findsNothing,
        reason: 'there was still somewhere to go inside the app');
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 0);
  });

  testWidgets('a settings screen opened as the first screen still goes back',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      initialRoute: SettingsScreen.routeName,
      routes: {
        SettingsScreen.routeName: (_) => const SettingsScreen(),
        MainScreen.routeName: (_) => const MainScreen(),
      },
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.byType(AppBackButton), findsOneWidget);
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(MainScreen), findsOneWidget);
  });
}
