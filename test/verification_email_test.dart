import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/features/auth/verification_email.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the display name is set before the language, and trimmed', () async {
    final calls = <String>[];
    await prepareVerificationEmail(
      displayName: '  Islam  ',
      languageCode: 'ar',
      setDisplayName: (name) async => calls.add('name:$name'),
      setLanguage: (code) async => calls.add('lang:$code'),
    );
    expect(calls, ['name:Islam', 'lang:ar'],
        reason: 'the name is on the account before the email is asked for');
  });

  test('a blank name never overwrites the one on the account', () async {
    final calls = <String>[];
    await prepareVerificationEmail(
      displayName: '   ',
      languageCode: 'en',
      setDisplayName: (name) async => calls.add('name:$name'),
      setLanguage: (code) async => calls.add('lang:$code'),
    );
    expect(calls, ['lang:en'],
        reason: 'the resend has no name to add, and must not clear the old one');
  });

  test('the language code is the app\'s own locale code', () async {
    await LocalizationService().init();
    LocalizationService().setLocale(const Locale('ar'));
    addTearDown(() => LocalizationService().setLocale(const Locale('en')));

    String? sent;
    await prepareVerificationEmail(
      displayName: 'Islam',
      languageCode: LocalizationService().currentLocale.languageCode,
      setDisplayName: (_) async {},
      setLanguage: (code) async => sent = code,
    );
    expect(sent, 'ar', reason: 'an Arabic user gets the Arabic template');
  });
}
