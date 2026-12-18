import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/google_auth.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/register_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleAuth.instance.resetForTesting();
    GoogleAuth.instance.state.value = GoogleAuthState.ready;
  });

  testWidgets('Google comes first, then the form, and the action never scrolls away',
      (tester) async {
    await LocalizationService().init();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const RegisterScreen(firstRun: true),
      routes: {'Home': (_) => const Scaffold(body: Text('home'))},
    ));
    await tester.pump();

    final google = tester.getTopLeft(find.text(LocalizationService().t('continue_with_google'))).dy;
    final nameField = tester.getTopLeft(find.byType(TextFormField).first).dy;
    expect(google, lessThan(nameField),
        reason: 'the one-tap path sits above the email form');

    // The primary action and the guest way in are pinned, so both are on
    // screen at the bottom without scrolling the form.
    // The title uses the same words, so target the button itself.
    final createBottom = tester
        .getBottomLeft(find.widgetWithText(ElevatedButton,
            LocalizationService().t('create_account')))
        .dy;
    final guestBottom = tester.getBottomLeft(find.text(LocalizationService().t('continue_as_guest'))).dy;
    expect(createBottom, lessThanOrEqualTo(844),
        reason: 'a primary action below the fold reads as a missing button');
    expect(guestBottom, lessThanOrEqualTo(844));
    expect(createBottom, lessThan(guestBottom),
        reason: 'create the account, then the guest way in underneath it');
  });
}
