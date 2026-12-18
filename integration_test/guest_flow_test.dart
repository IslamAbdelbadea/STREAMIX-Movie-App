import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:streamix/features/auth/login_screen.dart';
import 'package:streamix/features/home/home_tab.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/main.dart' as app;

/// Runs on a real Flutter engine in a real browser (chrome, driven by
/// chromedriver), not the widget tester. Nothing here is mocked: the app
/// boots for real, reads its local stores, loads the bundled model and talks
/// to TMDb over the network.
///
/// Rewritten for guest-by-default (5cc6b31). The old version asserted the
/// sign-in screen and tapped "Browse without an account"; that gate is gone,
/// so first run now lands straight in the shell.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first run lands in the shell with no sign-in gate',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);

    await app.main();

    final shell = find.byType(MainScreen);
    for (var i = 0; i < 120 && shell.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(shell, findsOneWidget,
        reason: 'first run must land in the shell');
    expect(find.byType(LoginScreen), findsNothing,
        reason: 'there must be no sign-in gate on first run');
    expect(find.byType(HomeTab), findsOneWidget,
        reason: 'the home tab is the landing surface');
  });
}
