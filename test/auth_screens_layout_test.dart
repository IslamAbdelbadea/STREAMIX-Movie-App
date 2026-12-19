import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/login_screen.dart';
import 'package:streamix/features/auth/register_screen.dart';

/// The two account screens are one shape: a top line with the way back and the
/// language, the mark, a line that says what the screen is for, the fields, one
/// primary button, and the other ways in below it at a lower weight. These
/// tests hold that shape so it cannot drift back into a stack of buttons.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pump(WidgetTester tester, Widget screen, {bool dark = true}) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: screen,
    ));
    await tester.pump();
  }

  for (final dark in [true, false]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: sign-in has one primary action', (tester) async {
      await pump(tester, const LoginScreen(), dark: dark);

      final primaries = find.byWidgetPredicate(
          (w) => w is ElevatedButton || w is FilledButton);
      expect(primaries, findsOneWidget,
          reason: 'two filled buttons make the person choose between them');

      // The guest way out is text, not a second outlined button.
      final guest = tester.widget<TextButton>(find.ancestor(
        of: find.text(LocalizationService().t('continue_as_guest')),
        matching: find.byType(TextButton),
      ));
      expect(guest, isNotNull);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('$name: sign-in says what it is for', (tester) async {
      await pump(tester, const LoginScreen(), dark: dark);
      expect(find.text(LocalizationService().t('sign_in_subtitle')),
          findsOneWidget);
      expect(find.text(LocalizationService().t('forgotPassword')),
          findsOneWidget);
    });

    testWidgets('$name: sign-up has one primary action and no phone field',
        (tester) async {
      await pump(tester, const RegisterScreen(), dark: dark);

      final primaries = find.byWidgetPredicate(
          (w) => w is ElevatedButton || w is FilledButton);
      expect(primaries, findsOneWidget);

      // Name, email, password, confirm. An account has no phone number.
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.text(LocalizationService().t('phone')), findsNothing);

      // The same language control as the sign-in screen.
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('عربي'), findsOneWidget);
    });

    testWidgets('$name: sign-up keeps guest browsing, at text weight',
        (tester) async {
      await pump(tester, const RegisterScreen(firstRun: true), dark: dark);
      expect(find.text(LocalizationService().t('continue_as_guest')),
          findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    });
  }

  testWidgets('a sign-in screen opened on top of the app offers the way back',
      (tester) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const LoginScreen(popOnSuccess: true))),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);
  });
}
