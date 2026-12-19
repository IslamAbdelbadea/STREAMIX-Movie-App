import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/main.dart' as app;
import 'package:streamix/widgets/movie_card.dart';

/// A deliberately slow walk through the app on a real iOS Simulator.
///
/// This test does not assert much: its job is to put each main screen on
/// display for long enough that the machine can photograph it with
/// `xcrun simctl io <udid> screenshot`. The screens are the proof, so every
/// step keeps its screen up for several seconds and never throws away the
/// screens that already worked: a finder that misses is logged and the walk
/// carries on to the next tab.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Keeps frames coming for [seconds] so the screen stays painted and the
  /// host's screenshot loop catches a settled picture.
  Future<void> hold(WidgetTester tester, int seconds) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// Pumps until [finder] matches or [seconds] pass.
  Future<bool> appears(WidgetTester tester, Finder finder,
      {int seconds = 45}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (DateTime.now().isBefore(end)) {
      if (finder.evaluate().isNotEmpty) return true;
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return finder.evaluate().isNotEmpty;
  }

  Future<void> tapIcon(WidgetTester tester, IconData icon, String label) async {
    final finder = find.byIcon(icon);
    if (finder.evaluate().isEmpty) {
      debugPrint('TOUR: $label not on screen');
      return;
    }
    await tester.tap(finder.first);
    debugPrint('TOUR: tapped $label');
  }

  testWidgets('walk the main screens on the simulator', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);

    await app.main();

    // The app opens on the create-account screen, and the guest way in is the
    // button this walk needs: without it the tour would sit on that screen.
    var guest = find.text('Continue as guest');
    if (guest.evaluate().isEmpty) {
      guest = find.textContaining('guest');
    }
    if (await appears(tester, guest, seconds: 60)) {
      await tester.tap(guest.first);
      debugPrint('TOUR: tapped the guest way in');
      await hold(tester, 3);
    } else {
      debugPrint('TOUR: no guest button on the first screen');
    }

    final shell = await appears(tester, find.byType(MainScreen), seconds: 90);
    debugPrint('TOUR: shell=$shell');
    await hold(tester, 20); // home: hero carousel and poster rows

    await tapIcon(tester, Icons.search_outlined, 'search tab');
    await hold(tester, 12); // search with nothing typed

    final field = find.byType(TextField);
    if (field.evaluate().isNotEmpty) {
      await tester.enterText(field.first, 'batman');
      debugPrint('TOUR: typed a query');
    } else {
      debugPrint('TOUR: no search field');
    }
    await hold(tester, 20); // search results

    final cards = find.byType(MovieCard);
    if (await appears(tester, cards, seconds: 40)) {
      debugPrint('TOUR: cards=${cards.evaluate().length}');
      await tester.tap(cards.first);
      await hold(tester, 18); // movie details
      try {
        await tester.pageBack();
      } catch (error) {
        debugPrint('TOUR: pageBack failed: $error');
      }
      await hold(tester, 4);
    } else {
      debugPrint('TOUR: no movie cards to open');
    }

    // A query nothing can match, so the no-results state gets photographed too.
    final fieldAgain = find.byType(TextField);
    if (fieldAgain.evaluate().isNotEmpty) {
      await tester.enterText(fieldAgain.first, 'zzzqqqxx');
      debugPrint('TOUR: typed a query with no results');
      await hold(tester, 18);
    }

    await tapIcon(tester, Icons.explore_outlined, 'browse tab');
    await hold(tester, 18); // browse

    await tapIcon(tester, Icons.person_outline_rounded, 'profile tab');
    await hold(tester, 14); // profile

    debugPrint('TOUR: done');
  });
}
