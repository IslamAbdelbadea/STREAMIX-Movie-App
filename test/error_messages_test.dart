import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/error_messages.dart';
import 'package:streamix/core/localization/localization_service.dart';

/// What a person reads when something fails. The rule the whole file guards:
/// no raw exception text ever reaches a screen, in either language.
void main() {
  final l10n = LocalizationService();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    l10n.setLocale(const Locale('en'));
  });

  tearDown(() => l10n.setLocale(const Locale('en')));

  group('an unexpected failure is described, not printed', () {
    test('an unknown exception becomes one sentence in English', () {
      final message = describeError(StateError('bad state: _dependents.isEmpty'));
      expect(message, l10n.t('err_generic'));
      expect(message.contains('_dependents'), isFalse);
      expect(message.contains('StateError'), isFalse);
    });

    test('and the same sentence in Arabic, not the English one', () {
      final english = describeError(StateError('bad state: _dependents.isEmpty'));
      l10n.setLocale(const Locale('ar'));
      final arabic = describeError(StateError('bad state: _dependents.isEmpty'));
      expect(arabic, l10n.t('err_generic'));
      expect(arabic.contains('_dependents'), isFalse);
      expect(arabic, isNot(equals(english)),
          reason: 'an Arabic screen shows Arabic, not the English sentence');
    });

    test('a dropped connection says so, and says what to do', () {
      final message = describeError(const SocketException('Connection refused'));
      expect(message, l10n.t('err_no_internet'));
      expect(message.toLowerCase().contains('connection refused'), isFalse);
      expect(message.contains('SocketException'), isFalse);
    });

    test('a timeout keeps its own wording', () {
      expect(describeError(TimeoutException('slow')), l10n.t('err_timeout'));
    });
  });

  group('an auth failure is translated from its code', () {
    FirebaseAuthException auth(String code, [String? message]) =>
        FirebaseAuthException(code: code, message: message);

    test('the codes people actually hit', () {
      expect(describeError(auth('user-not-found')), l10n.t('user_not_found'));
      expect(describeError(auth('wrong-password')), l10n.t('wrong_password'));
      expect(describeError(auth('invalid-credential')), l10n.t('wrong_password'));
      expect(describeError(auth('invalid-email')), l10n.t('invalid_email'));
      expect(describeError(auth('email-already-in-use')), l10n.t('email_already_in_use'));
      expect(describeError(auth('weak-password')), l10n.t('weak_password'));
      expect(describeError(auth('too-many-requests')), l10n.t('too_many_attempts'));
      expect(describeError(auth('network-request-failed')), l10n.t('network_error'));
      expect(describeError(auth('user-disabled')), l10n.t('user_disabled'));
    });

    test('an unlisted code still does not leak the raw message', () {
      final message = describeError(auth('internal-error', 'Error 400: INVALID_LOGIN_CREDENTIALS'));
      expect(message, l10n.t('err_generic'));
      expect(message.contains('INVALID_LOGIN_CREDENTIALS'), isFalse);
    });

    test('the reCAPTCHA case keeps its own advice', () {
      final message = describeError(auth('unknown', 'reCAPTCHA check failed'));
      expect(message, l10n.t('security_verification_issue'));
    });
  });

  test('no screen in the app interpolates a raw exception into its text', () {
    final offenders = <String>[];
    final raw = RegExp(r'''\$\{?(e|error|err|exception|firestoreError)\}?\s*["']''');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.contains('debugPrint') || line.trimLeft().startsWith('//')) continue;
        if (line.contains('Text(') && raw.hasMatch(line)) {
          offenders.add('${entity.path}:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a person must never read a stack trace or an exception message');
  });
}
