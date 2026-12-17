import 'package:firebase_auth/firebase_auth.dart';

import '../data/tmdb/tmdb_client.dart';
import 'error_handler.dart';

/// Turns any thrown object into one sentence a person can act on.
String describeError(Object error) {
  if (error is TmdbException) return error.message;
  if (error is FirebaseAuthException) return ErrorHandler.getAuthErrorMessage(error);
  return ErrorHandler.getGeneralErrorMessage(error);
}
