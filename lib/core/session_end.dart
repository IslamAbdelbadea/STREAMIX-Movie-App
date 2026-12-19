import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The profile fields this device keeps outside the account.
///
/// They are what the profile screen reads, so leaving them behind shows the
/// last person's name and photo to whoever is using the app next.
const List<String> profilePreferenceKeys = [
  'user_name',
  'user_email',
  'user_phone',
  'user_avatar',
  'gender',
  'about_me',
  'date_of_birth',
];

Future<void> clearLocalProfile() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    for (final key in profilePreferenceKeys) {
      await prefs.remove(key);
    }
  } catch (error) {
    debugPrint('Profile fields not cleared: $error');
  }
}

/// Ends the session everywhere it is remembered.
///
/// Signing out is not just a screen change. The web build keeps the session in
/// IndexedDB, and a failed or partial sign-out leaves it there, so the next
/// reload (or a fresh browser with the same profile) comes back signed in -
/// which is the one thing a sign-out has to prevent.
///
/// Tries the plain sign-out first, then drops the saved copy, and only reports
/// success when the auth state really has no user. A caller that gets false
/// must not pretend to be signed out.
Future<bool> endSession({
  required Future<void> Function() signOut,
  required bool Function() isSignedIn,
  Future<void> Function()? clearPersisted,
  int attempts = 2,
}) async {
  for (var attempt = 0; attempt < attempts; attempt++) {
    try {
      await signOut();
    } catch (error) {
      debugPrint('Sign out attempt ${attempt + 1} failed: $error');
    }
    if (!isSignedIn()) return true;

    if (clearPersisted != null) {
      try {
        await clearPersisted();
      } catch (error) {
        debugPrint('Saved session not cleared: $error');
      }
      if (!isSignedIn()) return true;
    }
  }
  return !isSignedIn();
}

/// Drops the session the web build saved in IndexedDB, then puts persistence
/// back to local so the next sign-in is still remembered across reloads.
///
/// Switching persistence to none is what removes the stored copy; switching it
/// back afterwards keeps the normal "stay signed in" behaviour for later.
Future<void> clearWebPersistence(FirebaseAuth? auth) async {
  if (!kIsWeb || auth == null) return;
  await auth.setPersistence(Persistence.NONE);
  await auth.setPersistence(Persistence.LOCAL);
}
