import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/widgets/tmdb_credit.dart';

/// TMDb's attribution is an English sentence in their exact words. In an
/// Arabic screen the paragraph runs right to left, which used to put the
/// sentence's full stop at the left end of the line.
Future<void> _creditRunsLeftToRight(WidgetTester tester, String language) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: const Scaffold(body: TmdbCredit()),
  ));
  await tester.pump();

  final text = find.text(
      'This product uses the TMDb API but is not endorsed or certified by TMDb.');
  expect(text, findsOneWidget);
  expect(Directionality.of(tester.element(text)), TextDirection.ltr,
      reason: 'the credit keeps its own left-to-right direction in $language');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the TMDb credit runs left to right in English',
      (tester) async => _creditRunsLeftToRight(tester, 'en'));

  testWidgets('the TMDb credit runs left to right in Arabic',
      (tester) async => _creditRunsLeftToRight(tester, 'ar'));
}
