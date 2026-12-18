import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/theme_service.dart';
import 'package:streamix/features/auth/forgot_password_screen.dart';
import 'package:streamix/features/auth/login_screen.dart';

/// The language and theme services are singletons. A screen that listens to
/// them and never stops listening keeps rebuilding after it is gone, which is
/// the "setState() called after dispose()" crash and a growing listener list.
Future<void> _survivesItsOwnDisposal(WidgetTester tester, Widget screen) async {
  await LocalizationService().init();
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump();

  // Leave the screen.
  await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  await tester.pump();

  // The services outlive it, and still change.
  LocalizationService().setLocale(const Locale('ar'));
  await ThemeService().setDarkMode(false);
  await tester.pump();

  expect(tester.takeException(), isNull,
      reason: 'a disposed screen must not be rebuilt');
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the sign-in screen stops listening when it closes',
      (tester) async => _survivesItsOwnDisposal(tester, const LoginScreen()));

  testWidgets('the forgot-password screen stops listening when it closes',
      (tester) async =>
          _survivesItsOwnDisposal(tester, const ForgotPasswordScreen()));

  // The behaviour tests above only prove nothing crashes, because the rebuild
  // is also guarded by `mounted`; they pass with the listener still attached.
  // This one holds the removal itself: the singleton notifiers are the ones
  // that outlive a screen, so every attachment to them has to be undone.
  test('every singleton notifier listener is removed again', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    final offenders = <String>[];

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final notifier in ['localeNotifier', 'themeNotifier']) {
        final adds = RegExp('\\.$notifier\\.addListener\\(').allMatches(source).length;
        final removes =
            RegExp('\\.$notifier\\.removeListener\\(').allMatches(source).length;
        if (adds > removes) offenders.add('${file.path}: $notifier');
      }
    }

    expect(offenders, isEmpty,
        reason: 'a listener left on a singleton outlives its screen');
  });
}
