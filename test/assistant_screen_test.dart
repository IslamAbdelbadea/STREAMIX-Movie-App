import 'dart:convert';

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
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/assistant/assistant_engine.dart';
import 'package:streamix/features/assistant/assistant_history.dart';
import 'package:streamix/features/assistant/assistant_screen.dart';
import 'package:streamix/features/details/movie_details_screen.dart';
import 'package:streamix/widgets/movie_card.dart';

const _heat = Movie(id: 949, title: 'Heat', voteCount: 4000, voteAverage: 8.3);
const _hidden = Movie(id: 603, title: 'Hidden', voteCount: 4000, voteAverage: 7.0);

class _FakeCatalog extends MovieRepository {
  @override
  Future<PagedMovies> discover({
    int? genreId,
    String sortBy = 'popularity.desc',
    int? minVotes,
    int? yearFrom,
    int? yearTo,
    int? maxRuntime,
    int page = 1,
  }) async =>
      const PagedMovies(
        movies: [_hidden, _heat],
        page: 1,
        totalPages: 1,
        totalResults: 2,
      );

  @override
  Future<List<Movie>> filterSensitive(List<Movie> movies) async =>
      [for (final m in movies) if (m.id != _hidden.id) m];

  @override
  Future<PagedMovies> similar(int movieId, {int page = 1}) async => const PagedMovies(
        movies: [_heat],
        page: 1,
        totalPages: 1,
        totalResults: 1,
      );

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _heat, cast: [], videos: [], similar: []);

  @override
  Future<WatchProviders> watchProviders(int movieId,
          {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
}

Future<void> _pump(WidgetTester tester,
    {String language = 'en',
    bool dark = true,
    bool rtl = false,
    Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final catalog = _FakeCatalog();
  Services.useMovie(catalog);
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));

  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  // The app's root sets the direction from the locale; the test does the same
  // so the screen is judged in the direction it will really be drawn in.
  await tester.pumpWidget(MaterialApp(
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: AssistantScreen(engine: AssistantEngine(catalog)),
    ),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('it says what it can do before anyone types', (tester) async {
    await _pump(tester);
    expect(find.textContaining('I can find films'), findsOneWidget);
  });

  testWidgets('the examples are things you can tap, not a line of text',
      (tester) async {
    await _pump(tester);

    final chips = find.byType(ActionChip);
    expect(chips, findsNWidgets(3));

    await tester.tap(chips.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MovieCard), findsOneWidget,
        reason: 'tapping an example asks the question it is an example of');
  });

  testWidgets('a typed request comes back as film cards, filtered', (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'action films');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MovieCard), findsOneWidget,
        reason: 'one film survived the content filter');
    expect(find.text('Heat'), findsWidgets);
    expect(find.text('Hidden'), findsNothing,
        reason: 'the sensitive filter applies to the assistant too');
  });

  testWidgets('a film card opens the film', (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'action films');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byType(MovieCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MovieDetailsScreen), findsOneWidget);
  });

  testWidgets('a request with nothing in it gets a question with choices',
      (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'hello there');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ActionChip), findsNWidgets(3),
        reason: 'a question a person can answer by tapping, not by guessing');
  });

  testWidgets('tapping a choice sends it, and an answer comes back', (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'hello there');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Surprise me'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MovieCard), findsOneWidget);
  });

  testWidgets('an answer offers "more like these", and it answers again',
      (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'action films');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('More like these'), findsOneWidget);

    await tester.tap(find.text('More like these'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MovieCard), findsNWidgets(2),
        reason: 'a second answer joins the conversation instead of replacing it');
    expect(find.textContaining('More like Heat'), findsOneWidget,
        reason: 'the question it asked on your behalf is shown as yours');
  });

  testWidgets('the conversation from last time is still there', (tester) async {
    final stored = json.encode([
      AssistantHistoryEntry.user('action films').toJson(),
      AssistantHistoryEntry.reply(AssistantReply.picks([
        const AssistantPick(movie: _heat, reason: 'because you asked for action'),
      ], understood: 'Action')).toJson(),
    ]);

    await _pump(tester, prefs: {'assistant_history': stored});
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('action films'), findsOneWidget,
        reason: 'opening the assistant again shows what was already said');
    expect(find.byType(MovieCard), findsOneWidget);
    expect(find.textContaining('I can find films'), findsNothing,
        reason: 'the greeting is for an empty conversation');
  });

  testWidgets('clearing the conversation asks first, then empties it',
      (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'action films');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Clear History'), findsOneWidget);

    await tester.tap(find.text('Clear History'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MovieCard), findsNothing);
    expect(find.textContaining('I can find films'), findsOneWidget,
        reason: 'an empty conversation starts at the greeting');
  });

  testWidgets('in Arabic it is laid out right to left, in Arabic', (tester) async {
    await _pump(tester, language: 'ar', rtl: true);

    expect(find.text('اسأل ستريمكس'), findsOneWidget);
    final direction = Directionality.of(tester.element(find.byType(AssistantScreen)));
    expect(direction, TextDirection.rtl);
  });

  testWidgets('in light mode it paints the light surface', (tester) async {
    await _pump(tester, dark: false);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    final background = scaffold.backgroundColor ??
        Theme.of(tester.element(find.byType(AssistantScreen))).scaffoldBackgroundColor;
    expect(background, AppPalette.lightSurface);
  });
}
