/// The two things that have to be true of the account before Firebase sends a
/// verification email, or the email comes out wrong: it greets the person by
/// their auth display name (empty if nobody set one), and it is written in the
/// auth language code, which defaults to the template's language rather than
/// the language the app is running in.
///
/// Kept separate from the screens so the order and the fallbacks can be tested
/// without a live Firebase project.
Future<void> prepareVerificationEmail({
  required String displayName,
  required String languageCode,
  required Future<void> Function(String name) setDisplayName,
  required Future<void> Function(String code) setLanguage,
}) async {
  final name = displayName.trim();
  if (name.isNotEmpty) {
    await setDisplayName(name);
  }
  await setLanguage(languageCode);
}
