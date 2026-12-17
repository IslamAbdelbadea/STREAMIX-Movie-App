import 'package:firebase_auth/firebase_auth.dart';

import 'localization/localization_service.dart';

import '../data/tmdb/tmdb_client.dart';
import 'error_handler.dart';

/// Turns any thrown object into one sentence a person can act on.
String describeError(Object error) {
  if (error is TmdbException) {
    final translated = LocalizationService().t(error.messageKey);
    return translated == error.messageKey ? error.message : translated;
  }
  if (error is FirebaseAuthException) return ErrorHandler.getAuthErrorMessage(error);
  return ErrorHandler.getGeneralErrorMessage(error);
}
