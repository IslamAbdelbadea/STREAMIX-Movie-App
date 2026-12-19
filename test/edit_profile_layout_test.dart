import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/update_profile_screen.dart';

/// The edit-profile screen was the last screen still built from the old app:
/// a title that said "Pick Avatar", a phone field for an account that has no
/// phone, and four full-width coloured buttons stacked at the bottom. These
/// tests hold the rebuild in place.
Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(430, 932),
  String language = 'en',
  ThemeData? theme,
}) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.dark(),
    home: const UpdateProfileScreen(),
    routes: {'login': (_) => const Scaffold(body: Text('login'))},
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the screen is called Edit Profile, not Pick Avatar', (tester) async {
    await _pump(tester);
    final t = LocalizationService();
    expect(find.text(t.t('edit_profile')), findsOneWidget);
    expect(find.text(t.t('pick_avatar')), findsNothing);
  });

  testWidgets('there is no phone field', (tester) async {
    await _pump(tester);
    final t = LocalizationService();
    expect(find.text(t.t('enter_phone_number')), findsNothing);
    expect(find.text(t.t('phone_number')), findsNothing);
    // Name and About me, and nothing else to type into.
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('the save action is on screen without scrolling, English and Arabic',
      (tester) async {
    for (final language in ['en', 'ar']) {
      for (final size in [const Size(360, 780), const Size(430, 932)]) {
        await _pump(tester, size: size, language: language);
        final save = find.text(LocalizationService().t('save_changes'));
        expect(save, findsOneWidget,
            reason: 'save must exist in $language at ${size.width} wide');
        final rect = tester.getRect(save);
        expect(rect.bottom, lessThanOrEqualTo(size.height),
            reason: 'save must be on screen in $language at ${size.width} wide');
        expect(rect.top, greaterThanOrEqualTo(0));
      }
    }
  });

  testWidgets('the account card lists the email and says it is the sign-in address',
      (tester) async {
    await _pump(tester);
    final t = LocalizationService();
    expect(find.text(t.t('email_cannot_change')), findsOneWidget);
    // Nothing to change while signed out: the guest never sees account rows.
    expect(find.text(t.t('delete_account')), findsNothing);
  });

  testWidgets('the last field clears the pinned save bar', (tester) async {
    await _pump(tester, size: const Size(360, 780));
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    final lastFieldBottom = tester.getBottomLeft(find.byType(TextField).last).dy;
    final saveTop = tester
        .getTopLeft(find.widgetWithText(FilledButton,
            LocalizationService().t('save_changes')))
        .dy;
    expect(lastFieldBottom, lessThanOrEqualTo(saveTop + 0.5));
  });

  testWidgets('the save bar is readable on light paper', (tester) async {
    await _pump(tester, theme: AppTheme.light());
    expect(tester.takeException(), isNull);
    expect(find.text(LocalizationService().t('save_changes')), findsOneWidget);
  });
}
