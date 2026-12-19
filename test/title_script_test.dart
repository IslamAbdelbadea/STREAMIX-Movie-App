import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/localization/title_script.dart';

/// A title in a script nobody on an Arabic page can read is a leak. The rule is
/// Arabic, then Latin, then the Latin original title, then the card is dropped.
void main() {
  test('Arabic and Latin titles are kept as they are', () {
    expect(displayTitle('المنتقمون', null, arabic: true), 'المنتقمون');
    expect(displayTitle('The Avengers', 'The Avengers', arabic: true), 'The Avengers');
  });

  test('a third script falls back to a Latin original title', () {
    expect(displayTitle('ഒന്ന്', 'The One', arabic: true), 'The One');
  });

  test('with no readable alternative the card is dropped', () {
    expect(displayTitle('ഒന്ന്', 'ഒന്ന്', arabic: true), isNull);
    expect(displayTitle('ഒന്ന്', null, arabic: true), isNull);
    expect(showsOnArabicPage('ഒന്ന്', 'ഒന്ന്'), isFalse);
  });

  test('an English page keeps whatever TMDb sent', () {
    expect(displayTitle('ഒന്ന്', 'The One', arabic: false), 'ഒന്ന്');
  });

  test('an empty title is never shown', () {
    expect(displayTitle('   ', null, arabic: true), isNull);
    expect(displayTitle('   ', null, arabic: false), isNull);
  });
}
