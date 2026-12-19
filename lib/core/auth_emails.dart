import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Where an account email sends the person back to.
///
/// The three emails an account can receive (verify the address, change it,
/// reset the password) are written by Firebase's own templates, so the app
/// cannot restyle them. What it can do is make them behave the same: the same
/// language as the app, and a link that comes back to the app rather than to a
/// page that offers nothing to do.
const String streamixSite = 'https://streamix-d25f6.web.app/';

/// The settings every account email is sent with.
ActionCodeSettings authEmailSettings({String languageCode = 'en'}) {
  return ActionCodeSettings(
    url: '$streamixSite?lang=$languageCode',
    handleCodeInApp: false,
  );
}

/// Firebase writes an email in the template's language unless the account says
/// otherwise, so each send says otherwise first. A failure here is not worth
/// blocking the email: it would arrive in the template's language, which is
/// the behaviour before this existed.
Future<void> prepareAuthLanguage(String languageCode) async {
  try {
    await FirebaseAuth.instance.setLanguageCode(languageCode);
  } catch (error) {
    debugPrint('Account email language not set: $error');
  }
}
