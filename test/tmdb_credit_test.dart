import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/widgets/tmdb_credit.dart';

Future<void> _pump(WidgetTester tester, String language, double width) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: const Scaffold(body: TmdbCredit()),
  ));
  await tester.pump();
}

String _rendered(WidgetTester tester) =>
    tester.widget<Text>(find.byType(Text)).data!;

/// How wide a single line of the credit is at the current style, in the
/// test font. Widths are relative so the assertions do not depend on the
/// metrics of the font the tests happen to run in.
double _width(String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.width;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // TMDb's attribution is an English sentence in their exact words. In an
  // Arabic screen the paragraph runs right to left, which used to put the
  // sentence's full stop at the left end of the line.
  for (final language in ['en', 'ar']) {
    testWidgets('the TMDb credit runs left to right in $language',
        (tester) async {
      await _pump(tester, language, 800);
      final text = find.byType(Text);
      expect(text, findsOneWidget);
      expect(Directionality.of(tester.element(text)), TextDirection.ltr,
          reason: 'the credit keeps its own left-to-right direction');
      expect(_rendered(tester).replaceAll('\n', ' '), TmdbCredit.sentence,
          reason: 'the words are TMDb\'s, unaltered');
    });
  }

  test('a sentence that fits is left alone', () {
    const style = TextStyle(fontSize: 11);
    final full = _width(TmdbCredit.sentence, style);
    expect(
        TmdbCredit.balancedFor(
            TmdbCredit.sentence, style, full + 1, TextScaler.noScaling),
        TmdbCredit.sentence);
  });

  test('a sentence that does not fit breaks without stranding the last word',
      () {
    const style = TextStyle(fontSize: 11);
    final full = _width(TmdbCredit.sentence, style);
    final broken = TmdbCredit.balancedFor(
        TmdbCredit.sentence, style, full * 0.6, TextScaler.noScaling);
    final lines = broken.split('\n');

    expect(lines.length, 2);
    expect(broken.replaceAll('\n', ' '), TmdbCredit.sentence);
    expect(lines.last.split(' ').length, greaterThan(1),
        reason: 'no stranded last word such as "TMDb."');

    final widths = lines.map((l) => _width(l, style)).toList();
    final shorter = widths.reduce((a, b) => a < b ? a : b);
    final longer = widths.reduce((a, b) => a > b ? a : b);
    expect(longer / shorter, lessThan(1.35),
        reason: 'the two lines read as balanced, not one long and one stub');
  });

  testWidgets('on a narrow phone the credit breaks into two lines',
      (tester) async {
    await _pump(tester, 'ar', 360);
    final lines = _rendered(tester).split('\n');
    expect(lines.length, 2,
        reason: 'the sentence is wider than a 360 phone, so it needs two lines');
    expect(lines.last.split(' ').length, greaterThan(1),
        reason: 'no stranded last word such as "TMDb."');
  });
}
