import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/auth_emails.dart';

void main() {
  test('an account email comes back to the app, in the reader\'s language', () {
    final arabic = authEmailSettings(languageCode: 'ar');
    expect(arabic.url, startsWith(streamixSite));
    expect(arabic.url, contains('lang=ar'));
    expect(arabic.handleCodeInApp, isFalse,
        reason: 'the link opens the site, which then sends them on');
  });

  test('every account email is sent with the same settings', () {
    // Three senders, one account: the verification email, the address change
    // and the password reset all have to arrive the same way.
    final senders = {
      'lib/features/auth/register_screen.dart': 'sendEmailVerification',
      'lib/features/auth/login_screen.dart': 'sendEmailVerification',
      'lib/features/auth/forgot_password_screen.dart': 'sendPasswordResetEmail',
      'lib/features/auth/update_profile_screen.dart': 'verifyBeforeUpdateEmail',
    };
    for (final entry in senders.entries) {
      final source = File(entry.key).readAsStringSync();
      final at = source.indexOf(entry.value);
      expect(at, isNot(-1), reason: '${entry.value} moved or was removed');
      final window = source.substring(at, at + 300);
      expect(window, contains('authEmailSettings'),
          reason: '${entry.key} sends ${entry.value} without the shared settings');
    }
  });
}
