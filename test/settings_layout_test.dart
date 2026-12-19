import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/settings/settings_screen.dart';
import 'package:streamix/widgets/back_arrow.dart';

/// The settings page is a standalone page, not a tab: on a wide window its
/// column sits in the middle, the same way the sign-in and sign-up columns do,
/// and the header rides in that column instead of at the window edge.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpWide(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('english: the column is centred, not pushed to the left edge',
      (tester) async {
    LocalizationService().setLocale(const Locale('en'));
    await pumpWide(tester, const Locale('en'));

    final arrow = tester.getRect(find.byType(AppBackButton));
    expect(arrow.left, greaterThan(300),
        reason: 'a 720 column in a 1500 window starts near 390, not at 0');
    final title = tester.getRect(find.text('Settings'));
    expect(title.left, greaterThan(300));
    expect(title.left, lessThan(700));
  });

  testWidgets('arabic: the column is centred, not pushed to the right edge',
      (tester) async {
    LocalizationService().setLocale(const Locale('ar'));
    addTearDown(() => LocalizationService().setLocale(const Locale('en')));
    await pumpWide(tester, const Locale('ar'));

    final arrow = tester.getRect(find.byType(AppBackButton));
    expect(arrow.right, lessThan(1250),
        reason: 'in RTL the column ends near 1110; the arrow is its first child');
    expect(arrow.left, greaterThan(800));
    expect(find.text('الإعدادات'), findsOneWidget);
  });
}
