import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/google_auth.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/register_screen.dart';

/// The last field has to be able to scroll fully clear of the pinned footer,
/// in either direction and at more than one width.
Future<void> _lastFieldClearsFooter(WidgetTester tester, Size size, String language) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: const RegisterScreen(firstRun: true),
    routes: {'Home': (_) => const Scaffold(body: Text('home'))},
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  // Scroll the form to its end.
  await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
  await tester.pumpAndSettle();

  final lastFieldBottom = tester.getBottomLeft(find.byType(TextFormField).last).dy;
  final footerTop = tester
      .getTopLeft(find.widgetWithText(ElevatedButton, LocalizationService().t('create_account')))
      .dy;

  expect(lastFieldBottom, lessThanOrEqualTo(footerTop + 0.5),
      reason: 'the last field must clear the footer in $language at ${size.width} wide');
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleAuth.instance.resetForTesting();
    GoogleAuth.instance.state.value = GoogleAuthState.ready;
  });

  testWidgets('the last field clears the pinned footer, English, narrow phone',
      (tester) async => _lastFieldClearsFooter(tester, const Size(360, 780), 'en'));

  testWidgets('the last field clears the pinned footer, Arabic, narrow phone',
      (tester) async => _lastFieldClearsFooter(tester, const Size(360, 780), 'ar'));

  testWidgets('the last field clears the pinned footer, Arabic, wide phone',
      (tester) async => _lastFieldClearsFooter(tester, const Size(430, 932), 'ar'));

  testWidgets('the guest label is readable on light paper too', (tester) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const RegisterScreen(firstRun: true),
      routes: {'Home': (_) => const Scaffold(body: Text('home'))},
    ));
    await tester.pump();

    final label = tester.widget<Text>(find.text(LocalizationService().t('continue_as_guest')));
    final scheme = Theme.of(tester.element(find.byType(RegisterScreen))).colorScheme;
    expect(label.style!.color, scheme.primary,
        reason: 'the pale accent is a 1.9:1 label on light paper');
    expect(_contrast(label.style!.color!, scheme.surface), greaterThan(4.5));
  });

  // The screen had two names: "Register" when reached from sign-in, "Create
  // account" on the first run, with a "Create account" button under both.
  for (final firstRun in [true, false]) {
    for (final language in ['en', 'ar']) {
      testWidgets(
          'the screen carries one name: firstRun=$firstRun, $language',
          (tester) async {
        await LocalizationService().init();
        LocalizationService().setLocale(Locale(language));
        addTearDown(() => LocalizationService().setLocale(const Locale('en')));

        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: RegisterScreen(firstRun: firstRun),
          routes: {'Home': (_) => const Scaffold(body: Text('home'))},
        ));
        await tester.pump();

        // The wordmark is the title now; the words that matter are the
        // button and the link, and they agree with it.
        final expected = LocalizationService().t('create_account');
        expect(
            find.widgetWithText(ElevatedButton, expected), findsOneWidget);
        expect(find.text(LocalizationService().t('create_account_subtitle')),
            findsOneWidget);
        expect(find.text('Register'), findsNothing);
        expect(find.text('تسجيل'), findsNothing);
      });
    }
  }

  testWidgets('the form comes first, then Google, and the action never scrolls away',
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
    final confirmField = tester.getBottomLeft(find.byType(TextFormField).last).dy;
    expect(nameField, lessThan(google),
        reason: 'the form is the primary path, so it comes before the '
            'one-tap alternative');
    expect(confirmField, lessThan(google),
        reason: 'Google follows the whole form, not a field in the middle');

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

  for (final size in [const Size(1500, 813), const Size(360, 780), const Size(430, 932)]) {
    for (final language in ['en', 'ar']) {
      testWidgets('no row is sliced by the pinned bar: ${size.width}x${size.height} $language',
          (tester) async => _noRowIsSliced(tester, size, language));
    }
  }
}

/// A pinned bar that slices the last row in half makes the screen look
/// unfinished, whatever the padding says. At rest the last visible row is
/// either fully above the bar or fully behind it, never cut through.
void _noRowIsSliced(WidgetTester tester, Size size, String language) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: const RegisterScreen(),
    routes: {'Home': (_) => const Scaffold(body: Text('home'))},
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  final footerTop = tester
      .getTopLeft(find.widgetWithText(
          ElevatedButton, LocalizationService().t('create_account')))
      .dy;
  final googleTop =
      tester.getTopLeft(find.text(LocalizationService().t('continue_with_google'))).dy;
  final googleBottom = tester
      .getBottomLeft(find.text(LocalizationService().t('continue_with_google')))
      .dy;

  final sliced = googleTop < footerTop && googleBottom > footerTop;
  expect(sliced, isFalse,
      reason: 'the bar cuts the Google row in $language at ${size.width}x${size.height}: '
          'top $googleTop, bottom $googleBottom, bar starts $footerTop');
}
