import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/details/movie_details_screen.dart';
import 'package:streamix/features/person/person_screen.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/main.dart' as app;
import 'package:streamix/widgets/actor_card.dart';
import 'package:streamix/widgets/movie_card.dart';

/// End-to-end flows on a real engine (chrome, driven by chromedriver).
/// Nothing is mocked: real TMDb calls, real asset reads, the real bundled
/// model. Every wait is wall-clock because network and image work happen
/// between frames.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpFor(
    WidgetTester tester,
    Duration duration, {
    Duration step = const Duration(milliseconds: 250),
  }) async {
    final end = DateTime.now().add(duration);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(step);
    }
  }

  Future<bool> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      if (finder.evaluate().isNotEmpty) return true;
      await tester.pump(const Duration(milliseconds: 250));
    }
    return finder.evaluate().isNotEmpty;
  }

  void dumpText(WidgetTester tester, String label) {
    final seen = <String>[];
    for (final element in find.byType(Text).evaluate()) {
      final widget = element.widget as Text;
      final data = widget.data ?? widget.textSpan?.toPlainText();
      if (data != null && data.trim().isNotEmpty) seen.add(data.trim());
    }
    debugPrint('--- visible text at failure: $label ---');
    debugPrint(seen.take(80).join(' | '));
    debugPrint('--- end $label ---');
  }

  // The shell is a NavigationBar on a phone-width window and a NavigationRail
  // on a wide one, and the rail drops its labels once it is extended, so a tab
  // is found by its icon and never by its text.
  Finder navShell() => find.byWidgetPredicate(
        (widget) => widget is NavigationBar || widget is NavigationRail,
      );

  Future<void> goToTab(
    WidgetTester tester,
    IconData unselected,
    IconData selected,
    String name,
  ) async {
    final shell = navShell();
    final tab = find.descendant(of: shell, matching: find.byIcon(unselected));
    if (tab.evaluate().isEmpty &&
        find.descendant(of: shell, matching: find.byIcon(selected)).evaluate().isNotEmpty) {
      return; // already the active tab: its selected icon is showing
    }
    if (!await waitFor(tester, tab, timeout: const Duration(seconds: 20))) {
      throw StateError('no navigation tab for $name');
    }
    await tester.tap(tab.first, warnIfMissed: false);
    await pumpFor(tester, const Duration(seconds: 2));
  }

  Future<void> tapUntilOpen(WidgetTester tester, Finder cards) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (find.byType(MovieDetailsScreen).evaluate().isNotEmpty) return;
      if (cards.evaluate().isEmpty) {
        await pumpFor(tester, const Duration(seconds: 2));
        if (cards.evaluate().isEmpty) {
          throw StateError('no film card to open');
        }
      }
      try {
        await tester.ensureVisible(cards.first);
      } catch (_) {
        // The card is already on screen.
      }
      await pumpFor(tester, const Duration(seconds: 1));
      await tester.tap(cards.first, warnIfMissed: true);
      if (await waitFor(tester, find.byType(MovieDetailsScreen),
          timeout: const Duration(seconds: 15))) {
        // Trailer, providers and rating arrive from TMDb after the page paints.
        await pumpFor(tester, const Duration(seconds: 6));
        return;
      }
    }
    throw StateError('tapping a film did not open the film page');
  }

  Future<void> openFirstFilm(WidgetTester tester) async {
    if (find.byType(MovieDetailsScreen).evaluate().isNotEmpty) return;
    await goToTab(tester, Icons.home_outlined, AppIcons.home, 'home');
    final cards = find.byType(MovieCard);
    if (!await waitFor(tester, cards, timeout: const Duration(seconds: 60))) {
      throw StateError('the home feed rendered no films');
    }
    await tapUntilOpen(tester, cards);
  }

  /// Opens a film with reliable TMDb data (providers, trailer, cast) so the
  /// flows below do not depend on what the trending row happens to hold.
  Future<void> openFilmViaSearch(WidgetTester tester, String query) async {
    await goToTab(tester, Icons.search_outlined, AppIcons.search, 'search');
    final field = find.byType(TextField);
    if (!await waitFor(tester, field, timeout: const Duration(seconds: 25))) {
      throw StateError('the search tab has no text field');
    }
    await tester.enterText(field.first, query);
    await pumpFor(tester, const Duration(milliseconds: 800));
    try {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    } catch (_) {
      // On web the platform text input owns submit; the wait below still runs.
    }
    final cards = find.byType(MovieCard);
    if (!await waitFor(tester, cards, timeout: const Duration(seconds: 60))) {
      throw StateError('searching for "$query" returned no films');
    }
    await tapUntilOpen(tester, cards);
  }

  Future<void> scrollToCast(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      if (find.byType(ActorCard).evaluate().isNotEmpty) return;
      await tester.drag(
          find.byType(MovieDetailsScreen).first, const Offset(0, -400));
      await pumpFor(tester, const Duration(milliseconds: 400));
    }
  }

  /// Scrolls the film page until [finder] is built. The page is a sliver list,
  /// so anything below the trailer does not exist until it is scrolled to.
  Future<bool> scrollUntilFound(
    WidgetTester tester,
    Finder finder, {
    int maxSteps = 40,
    double step = 320,
  }) async {
    for (var i = 0; i < maxSteps; i++) {
      if (finder.evaluate().isNotEmpty) return true;
      await tester.drag(
          find.byType(MovieDetailsScreen).first, Offset(0, -step));
      await pumpFor(tester, const Duration(milliseconds: 350));
    }
    return finder.evaluate().isNotEmpty;
  }

  /// Taps a widget after bringing it fully into view. A widget whose centre is
  /// outside the viewport cannot be tapped by finder, only by offset.
  Future<void> tapWidget(WidgetTester tester, Finder finder) async {
    try {
      await tester.ensureVisible(finder.first);
    } catch (_) {
      // Not inside a scrollable; it is already where it is.
    }
    await pumpFor(tester, const Duration(milliseconds: 600));
    final rect = tester.getRect(finder.first);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final onScreen = rect.center.dx > 0 &&
        rect.center.dx < size.width &&
        rect.center.dy > 0 &&
        rect.center.dy < size.height;
    if (onScreen) {
      await tester.tap(finder.first);
    } else {
      await tester.tapAt(Offset(
        rect.center.dx.clamp(8.0, size.width - 8),
        rect.center.dy.clamp(8.0, size.height - 8),
      ));
    }
    await pumpFor(tester, const Duration(milliseconds: 800));
  }

  // Each testWidgets on the web starts with an empty tree: integration_test
  // replaces the app between tests, so every test launches it again.
  Future<void> startApp(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    await app.main();
    if (!await waitFor(tester, find.byType(MainScreen),
        timeout: const Duration(seconds: 60))) {
      throw StateError('the shell never appeared');
    }
    await pumpFor(tester, const Duration(seconds: 2));
  }

  testWidgets('the app starts and the home feed loads films', (tester) async {
    try {
      await startApp(tester);
      if (!await waitFor(tester, find.byType(MovieCard),
          timeout: const Duration(seconds: 60))) {
        throw StateError('no film card appeared on the home feed');
      }
    } catch (_) {
      dumpText(tester, 'home feed');
      rethrow;
    }
  });

  testWidgets('opening a film shows the film page', (tester) async {
    try {
      await startApp(tester);
      await openFirstFilm(tester);
      expect(find.byType(MovieDetailsScreen), findsOneWidget);
    } catch (_) {
      dumpText(tester, 'open film');
      rethrow;
    }
  });

  testWidgets('rating a film records the rating', (tester) async {
    try {
      await startApp(tester);
      await openFilmViaSearch(tester, 'The Matrix');
      final star = find.byIcon(Icons.star_outline_rounded);
      if (!await scrollUntilFound(tester, star)) {
        throw StateError('the film page shows no rating stars');
      }
      await tapWidget(tester, star);
      // A recorded rating shows either filled stars or the "your rating: n/5"
      // label, depending on how much room the row has.
      final filled = find.byIcon(Icons.star_rounded);
      final label = find.textContaining('/5');
      final end = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(end) &&
          filled.evaluate().isEmpty &&
          label.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(filled.evaluate().isNotEmpty || label.evaluate().isNotEmpty, isTrue,
          reason: 'tapping a star must show the rating that was set');
    } catch (_) {
      dumpText(tester, 'rate film');
      rethrow;
    }
  });

  testWidgets('the trailer surface opens', (tester) async {
    try {
      await startApp(tester);
      await openFilmViaSearch(tester, 'The Matrix');
      final play = find.byIcon(Icons.play_arrow_rounded);
      if (!await scrollUntilFound(tester, play, maxSteps: 6)) {
        throw StateError(
            'the film page offers no trailer to play (no trailer for this film)');
      }
      await tapWidget(tester, play);
      if (!await waitFor(tester, find.byType(YoutubePlayer),
          timeout: const Duration(seconds: 40))) {
        throw StateError('tapping play did not mount the trailer player');
      }
      expect(find.byType(YoutubePlayer), findsWidgets);
    } catch (_) {
      dumpText(tester, 'trailer');
      rethrow;
    }
  });

  testWidgets('the where-to-watch row is on the film page', (tester) async {
    try {
      await startApp(tester);
      await openFilmViaSearch(tester, 'The Matrix');
      final title = LocalizationService().t('where_to_watch');
      if (!await scrollUntilFound(tester, find.text(title))) {
        throw StateError(
            'no "$title" row: this film has no providers for the region');
      }
      expect(find.text(title), findsWidgets);
    } catch (_) {
      dumpText(tester, 'where to watch');
      rethrow;
    }
  });

  testWidgets('a person page opens from the cast', (tester) async {
    try {
      await startApp(tester);
      await openFilmViaSearch(tester, 'The Matrix');
      await scrollToCast(tester);
      if (find.byType(ActorCard).evaluate().isEmpty) {
        throw StateError('the film page lists no cast');
      }
      await pumpFor(tester, const Duration(seconds: 1));
      await tapWidget(tester, find.byType(ActorCard));
      if (!await waitFor(tester, find.byType(PersonScreen),
          timeout: const Duration(seconds: 40))) {
        throw StateError('tapping a cast member did not open a person page');
      }
      expect(find.byType(PersonScreen), findsOneWidget);
    } catch (_) {
      dumpText(tester, 'person page');
      rethrow;
    }
  });

  testWidgets('search submits and returns films', (tester) async {
    try {
      await startApp(tester);
      // Leave the film page if the earlier flow left one open.
      try {
        final navigator =
            tester.state<NavigatorState>(find.byType(Navigator).first);
        while (navigator.canPop()) {
          navigator.pop();
          await pumpFor(tester, const Duration(milliseconds: 600));
        }
      } catch (_) {
        // Nothing is pushed; the shell is already the top route.
      }
      await pumpFor(tester, const Duration(seconds: 1));

      await goToTab(tester, Icons.search_outlined, AppIcons.search, 'search');
      final field = find.byType(TextField);
      if (!await waitFor(tester, field, timeout: const Duration(seconds: 20))) {
        throw StateError('the search tab has no text field');
      }
      await tester.enterText(field.first, 'matrix');
      await pumpFor(tester, const Duration(milliseconds: 800));
      try {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      } catch (_) {
        // On web the real platform text input handles submit; the debounced
        // search below covers the same path.
      }
      if (!await waitFor(tester, find.byType(MovieCard),
          timeout: const Duration(seconds: 60))) {
        throw StateError('searching for "matrix" returned no films');
      }
      expect(find.byType(MovieCard), findsWidgets);
    } catch (_) {
      dumpText(tester, 'search');
      rethrow;
    }
  });
}
