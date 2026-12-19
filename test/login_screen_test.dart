import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/login_screen.dart';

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
  });

  for (final dark in [true, false]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the create-account link is readable', (tester) async {
      await LocalizationService().init();
      await tester.pumpWidget(MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: const LoginScreen(),
        routes: {'register': (_) => const Scaffold(body: Text('register'))},
      ));
      await tester.pump();

      final link = tester.widget<Text>(find.text(LocalizationService().t('create_account')));
      final background = Theme.of(tester.element(find.byType(LoginScreen)))
          .scaffoldBackgroundColor;

      expect(link.style!.color, isNotNull);
      expect(_contrast(link.style!.color!, background), greaterThan(3),
          reason: 'a link nobody can see is a missing link');
    });
  }

  testWidgets('the guest button does not use the pale accent as a label', (tester) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const LoginScreen(),
    ));
    await tester.pump();

    final label = tester.widget<Text>(find.text(LocalizationService().t('continue_as_guest')));
    final scheme = Theme.of(tester.element(find.byType(LoginScreen))).colorScheme;
    expect(label.style!.color, scheme.primary,
        reason: 'the pale accent is a 1.9:1 label on light paper');
    expect(_contrast(label.style!.color!, scheme.surface), greaterThan(4.5));
  });

  testWidgets('the language switch is words, not flags', (tester) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const LoginScreen(),
    ));
    await tester.pump();

    expect(find.text('EN'), findsOneWidget);
    expect(find.text('عربي'), findsOneWidget);
    expect(find.text('🇺🇸'), findsNothing);
    expect(find.text('🇪🇬'), findsNothing);
  });
}
