import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/main.dart' as app;

/// Runs on a real engine in a real browser (chrome, driven by chromedriver),
/// not the widget tester. The widget test proves the callback navigates; this
/// proves the button is on screen, hit-testable and navigates once the app is
/// actually built and running.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the sign-in screen lets a person browse without an account',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);

    await app.main();
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    final guest = find.text('Browse without an account');
    expect(guest, findsWidgets,
        reason: 'the guest button must be on the first screen a visitor sees');

    await tester.tap(guest.first);
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(find.byType(MainScreen), findsOneWidget,
        reason: 'tapping browse-without-account must land in the shell');
  });
}
