import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/auth_state.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/profile/profile_screen.dart';
import 'package:streamix/widgets/skeleton.dart';

/// The saved session on the web arrives after the app starts. A screen that
/// reads `currentUser` once showed Guest for a signed-in person and never
/// corrected itself; these cover the state that fixes it.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AuthState.instance.debugReset();
    await LocalizationService().init();
  });

  tearDown(AuthState.instance.debugReset);

  testWidgets('a session that cannot be restored settles as a guest', (tester) async {
    // No Firebase in this test: the state must still resolve instead of
    // leaving every screen waiting forever.
    AuthState.instance.start();
    await AuthState.instance.waitForRestore(timeout: const Duration(milliseconds: 50));

    expect(AuthState.instance.restoring, isFalse);
    expect(AuthState.instance.signedIn, isFalse);
    expect(AuthState.instance.user, isNull);
  });

  testWidgets('the profile header waits instead of claiming Guest', (tester) async {
    AuthState.instance.debugSet(restoring: true);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const ProfileScreen(),
    ));
    await tester.pump();

    expect(find.byType(Skeleton), findsWidgets,
        reason: 'the header waits as skeleton bars, like the rest of the app');
    expect(find.byType(CircularProgressIndicator), findsNothing,
        reason: 'a spinner beside the bars was the odd one out');
    expect(find.text('Guest'), findsNothing,
        reason: 'a restoring session must not be drawn as a guest');

    AuthState.instance.debugSet(restoring: false);
    await tester.pump();

    expect(find.text('Guest'), findsOneWidget);
    expect(find.byType(Skeleton), findsNothing);
  });
}
