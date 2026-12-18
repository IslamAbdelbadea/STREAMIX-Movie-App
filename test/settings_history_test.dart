import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/features/settings/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every settings row carries an icon that means it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    LocalizationService().setLocale(const Locale('en'));
    addTearDown(() => LocalizationService().setLocale(const Locale('en')));

    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const SettingsScreen(),
    ));
    await tester.pumpAndSettle();

    IconData iconOf(String label) {
      final tile = tester.widget<ListTile>(
          find.ancestor(of: find.text(label), matching: find.byType(ListTile)));
      return (tile.leading as Icon).icon!;
    }

    // The poster layout rows used to borrow the language globe.
    expect(iconOf(LocalizationService().t('view_grid')), AppIcons.grid);
    expect(iconOf(LocalizationService().t('view_list')), AppIcons.list);
    expect(iconOf('English'), AppIcons.language);
    expect(iconOf('العربية'), AppIcons.language);
  });

  testWidgets('clearing history from settings actually clears it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();

    final library = LibraryRepository.instance;
    await library.load();
    await library.recordOpened(const Movie(id: 603, title: 'The Matrix'));
    await library.recordOpened(const Movie(id: 27205, title: 'Inception'));
    expect(library.historyCount, 2);

    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const SettingsScreen(),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(LocalizationService().t('clear_history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocalizationService().t('yes')));
    await tester.pumpAndSettle();

    expect(library.historyCount, 0, reason: 'the list the screens paint from is empty');
    expect(library.historyIds, isEmpty);
    expect(library.history, isEmpty);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('history') ?? const <String>[], isEmpty,
        reason: 'nothing left on disk to come back on the next launch');
  });
}
