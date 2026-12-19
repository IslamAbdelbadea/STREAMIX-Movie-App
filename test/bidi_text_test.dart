import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/widgets/bidi_text.dart';

/// An English paragraph on an Arabic page must not borrow the page's direction:
/// its full stop belongs at the end of the sentence, not at the visual start.
Future<TextAlign?> _alignOf(
  WidgetTester tester,
  String text, {
  required TextDirection page,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: page,
      child: Scaffold(body: BidiText(text)),
    ),
  ));
  await tester.pump();
  return tester.widget<Text>(find.byType(Text)).textAlign;
}

Future<TextDirection?> _directionOf(
  WidgetTester tester,
  String text, {
  required TextDirection page,
}) async {
  // Inside the MaterialApp, not outside it: the app installs its own
  // Directionality from its locale, which would otherwise win.
  await tester.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: page,
      child: Scaffold(body: BidiText(text)),
    ),
  ));
  await tester.pump();
  return tester.widget<Text>(find.byType(Text)).textDirection;
}

void main() {
  test('a Latin paragraph on an RTL page reads left to right', () {
    expect(BidiText.directionFor('A hacker learns the truth.', TextDirection.rtl),
        TextDirection.ltr);
  });

  test('an Arabic paragraph keeps the page direction', () {
    expect(BidiText.directionFor('مصفوفة: حكاية هكر.', TextDirection.rtl), isNull);
  });

  test('a mixed paragraph is left to the page', () {
    expect(BidiText.directionFor('The Matrix المصفوفة', TextDirection.rtl), isNull);
  });

  test('an LTR page is untouched', () {
    expect(BidiText.directionFor('A hacker learns the truth.', TextDirection.ltr), isNull);
  });

  test('empty text is untouched', () {
    expect(BidiText.directionFor('', TextDirection.rtl), isNull);
  });

  testWidgets('rendered on an Arabic page, a Latin paragraph is LTR', (tester) async {
    expect(
      await _directionOf(tester, 'A hacker learns the truth.', page: TextDirection.rtl),
      TextDirection.ltr,
    );
  });

  testWidgets('rendered on an Arabic page, an Arabic paragraph inherits', (tester) async {
    expect(
      await _directionOf(tester, 'مصفوفة: حكاية هكر.', page: TextDirection.rtl),
      isNull,
    );
  });

  testWidgets('a Latin paragraph on an Arabic page is also aligned left',
      (tester) async {
    // Direction without alignment left the sentence hanging off the right edge
    // of an Arabic page, which reads as a broken line.
    expect(await _alignOf(tester, 'A hacker learns the truth.', page: TextDirection.rtl),
        TextAlign.left);
  });

  testWidgets('an Arabic paragraph keeps the page alignment', (tester) async {
    expect(await _alignOf(tester, 'حكاية هكر.', page: TextDirection.rtl), isNull);
  });

  testWidgets('a caller who asked for alignment keeps it', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: const Scaffold(
          body: BidiText('A hacker learns the truth.', textAlign: TextAlign.center),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.widget<Text>(find.byType(Text)).textAlign, TextAlign.center);
  });
}
