import 'package:flutter/foundation.dart';

/// Deletes an account, then the profile document that belonged to it.
///
/// The order is the point. Deleting the profile first and then failing on the
/// account (a stale credential, a dropped connection) leaves the person with
/// an account and no profile: their name, lists and history gone, the account
/// still there. So the account goes first, and the profile document is cleared
/// afterwards as best it can be, because a document whose account no longer
/// exists cannot be reached again and is not worth failing the deletion over.
///
/// A failure from [deleteUser] is rethrown to the caller: nothing has been
/// removed at that point, and the screen has to say so.
Future<void> deleteAccount({
  required Future<void> Function() deleteUser,
  required Future<void> Function() deleteProfile,
}) async {
  await deleteUser();
  try {
    await deleteProfile();
  } catch (error) {
    debugPrint('Profile document left behind after account deletion: $error');
  }
}
