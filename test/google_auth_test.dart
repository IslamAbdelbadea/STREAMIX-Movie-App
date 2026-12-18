import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/google_auth.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/widgets/google_sign_in_button.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleAuth.instance.resetForTesting();
  });

  test('a build with no provider does not offer the button', () {
    GoogleAuth.instance.state.value = GoogleAuthState.unavailable;
    expect(GoogleAuth.instance.canOffer, isFalse);
  });

  test('signing in when the provider is not configured throws a named error', () async {
    GoogleAuth.instance.state.value = GoogleAuthState.unavailable;
    await expectLater(
      GoogleAuth.instance.signIn(),
      throwsA(isA<GoogleSignInUnavailable>()),
    );
  });

  testWidgets('the button is absent when it could never work', (tester) async {
    GoogleAuth.instance.state.value = GoogleAuthState.unavailable;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(body: GoogleSignInButton(onSignedIn: (_) {})),
    ));
    await tester.pump();

    expect(find.text(LocalizationService().t('continue_with_google')), findsNothing,
        reason: 'a button that can never work is worse than no button');
  });

  testWidgets('the button appears, and a failure is reported instead of thrown',
      (tester) async {
    await LocalizationService().init();
    GoogleAuth.instance.state.value = GoogleAuthState.ready;

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(body: GoogleSignInButton(onSignedIn: (_) {})),
    ));
    await tester.pump();
    expect(find.text(LocalizationService().t('continue_with_google')), findsOneWidget);

    // The platform call is replaced: the point of the test is what the screen
    // does when the provider refuses, not what Google does.
    GoogleAuth.debugSignIn = () async => throw const GoogleSignInUnavailable();
    await tester.tap(find.text(LocalizationService().t('continue_with_google')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(LocalizationService().t('google_unavailable')), findsOneWidget,
        reason: 'a provider that is not set up has to say so in words');
    expect(find.byType(GoogleSignInButton), findsOneWidget,
        reason: 'and the screen stays usable underneath');
  });

  testWidgets('backing out of the Google picker changes nothing', (tester) async {
    await LocalizationService().init();
    GoogleAuth.instance.state.value = GoogleAuthState.ready;

    var signedIn = 0;
    GoogleAuth.debugSignIn = () async => null;

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(body: GoogleSignInButton(onSignedIn: (_) => signedIn++)),
    ));
    await tester.pump();
    await tester.tap(find.text(LocalizationService().t('continue_with_google')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(signedIn, 0, reason: 'no account was chosen, so nothing happened');
    expect(find.byType(SnackBar), findsNothing);
  });
}
