/// Which script a string is written in, as far as a title needs to know.
enum TitleScript { arabic, latin, other }

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _latin = RegExp(r'[A-Za-z\u00C0-\u024F]');

TitleScript scriptOf(String text) {
  if (_arabic.hasMatch(text)) return TitleScript.arabic;
  if (_latin.hasMatch(text)) return TitleScript.latin;
  return TitleScript.other;
}

/// The title to draw on a page.
///
/// TMDb answers an Arabic request with the original title when it has no
/// translation, which put a Malayalam title on an Arabic page. On an Arabic
/// page the rule is: Arabic stays, Latin stays (it is what the rest of the
/// world calls the film and what a person can at least read), and any other
/// script falls back to the original title when that one is Latin. When neither
/// is readable, the answer is null and the caller drops the card: eleven
/// readable cards beat twelve with one nobody can read.
///
/// On an English page the title is left alone.
String? displayTitle(String title, String? originalTitle, {required bool arabic}) {
  final trimmed = title.trim();
  if (!arabic) return trimmed.isEmpty ? null : trimmed;

  final script = scriptOf(trimmed);
  if (script == TitleScript.arabic || script == TitleScript.latin) {
    return trimmed.isEmpty ? null : trimmed;
  }
  final original = (originalTitle ?? '').trim();
  if (original.isNotEmpty && scriptOf(original) == TitleScript.latin) {
    return original;
  }
  return null;
}

/// Whether a card should be drawn at all: a title nobody on an Arabic page can
/// read is dropped rather than shown.
bool showsOnArabicPage(String title, String? originalTitle) =>
    displayTitle(title, originalTitle, arabic: true) != null;
