import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/session_end.dart';

/// Signing out has to survive a reload. The web build saves the session in
/// IndexedDB, so a sign-out that only clears memory comes back on the next
/// load - the defect these tests hold shut.
void main() {
  test('a plain sign-out that works is enough', () async {
    var signedIn = true;
    var cleared = 0;

    final ended = await endSession(
      signOut: () async => signedIn = false,
      isSignedIn: () => signedIn,
      clearPersisted: () async => cleared++,
    );

    expect(ended, isTrue);
    expect(cleared, 0, reason: 'nothing else needed doing');
  });

  test('a sign-out that leaves the user in drops the saved session', () async {
    var signedIn = true;
    var cleared = 0;

    final ended = await endSession(
      signOut: () async {},
      isSignedIn: () => signedIn,
      clearPersisted: () async {
        cleared++;
        signedIn = false;
      },
    );

    expect(ended, isTrue);
    expect(cleared, 1);
  });

  test('a sign-out that keeps failing is reported, not pretended', () async {
    var attempts = 0;
    var cleared = 0;

    final ended = await endSession(
      signOut: () async {
        attempts++;
        throw Exception('offline');
      },
      isSignedIn: () => true,
      clearPersisted: () async => cleared++,
    );

    expect(ended, isFalse, reason: 'the screen must not claim a sign-out');
    expect(attempts, 2);
    expect(cleared, 2);
  });

  test('a saved session that clears on the second pass still counts', () async {
    var signedIn = true;
    var passes = 0;

    final ended = await endSession(
      signOut: () async => passes++,
      isSignedIn: () => signedIn,
      clearPersisted: () async {
        if (passes >= 2) signedIn = false;
      },
    );

    expect(ended, isTrue);
    expect(passes, 2);
  });

  test('the profile fields on this device are cleared', () async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'Islam',
      'user_email': 'someone@example.com',
      'user_avatar': 'photo.jpg',
      'user_phone': '+201000000000',
      'gender': 'male',
      'about_me': 'hello',
      'date_of_birth': '2003-04-12',
      'app_locale': 'ar',
      'isDarkMode': true,
    });

    await clearLocalProfile();

    final prefs = await SharedPreferences.getInstance();
    for (final key in profilePreferenceKeys) {
      expect(prefs.containsKey(key), isFalse, reason: '$key must not survive');
    }
    // The app's own settings belong to the phone, not the account.
    expect(prefs.getString('app_locale'), 'ar');
    expect(prefs.getBool('isDarkMode'), isTrue);
  });

  test('there is no web session to clear off the web', () async {
    await clearWebPersistence(null);
  });
}
