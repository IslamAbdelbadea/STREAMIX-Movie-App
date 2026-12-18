import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/features/about/about_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the repository carries the dataset terms next to the model it covers', () {
    expect(File('NOTICE').existsSync(), isTrue,
        reason: 'the GroupLens conditions must ship with the repo');
    expect(File('assets/model/LICENSE').existsSync(), isTrue,
        reason: 'the artifact directory carries its own terms');
    expect(File('assets/model/streamix_model.bin').existsSync(), isTrue);

    final notice = File('NOTICE').readAsStringSync();
    expect(notice, contains('MovieLens'));
    expect(notice, contains('GroupLens'));
    expect(notice, contains('10.1145/2827872'),
        reason: 'the citation the licence requires');
    expect(notice, contains('may not use this information for any commercial'),
        reason: 'the commercial-use condition is quoted, not paraphrased');

    final modelLicence = File('assets/model/LICENSE').readAsStringSync();
    expect(modelLicence, contains('does not apply to the Streamix source code'),
        reason: 'the boundary between MIT code and dataset terms is explicit');
  });

  testWidgets('the about screen credits MovieLens and says the model is not MIT',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();

    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    final l10n = LocalizationService();
    expect(find.text(l10n.t('about_ml_title')), findsOneWidget);
    expect(find.textContaining('MovieLens 32M'), findsWidgets);
    expect(find.text(l10n.t('about_credits')), findsOneWidget);
    expect(find.text(l10n.t('about_ml_citation')), findsOneWidget);
    // Below the fold on a phone, so assert the copy itself rather than a
    // widget that has not been built yet.
    expect(l10n.t('about_justwatch'), contains('JustWatch'));
  });
}
