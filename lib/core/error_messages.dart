import 'package:firebase_auth/firebase_auth.dart';

import 'localization/localization_service.dart';

import '../data/tmdb/tmdb_client.dart';

/// Turns any thrown object into one sentence a person can act on.
///
/// Nothing here ever hands the raw exception to the screen: a first-time user
/// reading "DioException [connection error]" learns nothing, and in Arabic it
/// is not even in their language. The technical detail goes to the debug log
/// instead, where the person reporting a problem does not have to see it.
String describeError(Object error) {
  final t = LocalizationService();
  if (error is TmdbException) {
    final key = error.messageKey;
    if (key == null) return error.message;
    final translated = t.t(key);
    return translated == key ? error.message : translated;
  }
  if (error is FirebaseAuthException) return describeAuthError(error);
  final text = error.toString();
  if (text.contains('SocketException') || text.contains('connection error')) {
    return t.t('err_no_internet');
  }
  if (text.contains('TimeoutException')) return t.t('err_timeout');
  return t.t('err_generic');
}

/// The same sentence for an auth failure, picked from the error code so the
/// wording is the one this app already uses for that case.
String describeAuthError(FirebaseAuthException error) {
  final t = LocalizationService();
  switch (error.code) {
    case 'user-not-found':
      return t.t('user_not_found');
    case 'wrong-password':
    case 'invalid-credential':
      return t.t('wrong_password');
    case 'invalid-email':
      return t.t('invalid_email');
    case 'user-disabled':
      return t.t('user_disabled');
    case 'too-many-requests':
      return t.t('too_many_attempts');
    case 'network-request-failed':
      return t.t('network_error');
    case 'email-already-in-use':
      return t.t('email_already_in_use');
    case 'weak-password':
      return t.t('weak_password');
    case 'requires-recent-login':
      return t.t('error_occurred');
    default:
      final message = error.message ?? '';
      if (message.contains('reCAPTCHA') || message.contains('www.googleapis.com')) {
        return t.t('security_verification_issue');
      }
      return t.t('err_generic');
  }
}
