// Renders the search screen in the four states the parent checks: English and
// Arabic, light and dark. Run with:
//   flutter test test/screenshots/capture.dart --update-goldens
// The PNGs land in /downloads/shots. The name does not end in _test.dart,
// so a plain `flutter test` never picks it up.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/search/search_tab.dart';

const String _out = '/downloads/shots';

class _FakeSearch extends SearchRepository {
  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async => PagedMedia(
        items: const [
          MediaItem(id: 603, type: MediaType.movie, title: 'The Matrix', overview: ''),
          MediaItem(id: 27205, type: MediaType.movie, title: 'Inception', overview: ''),
          MediaItem(id: 155, type: MediaType.movie, title: 'The Dark Knight', overview: ''),
        ],
        page: page,
        totalPages: 1,
      );

  @override
  Future<PagedPeople> people(String query, {int page = 1}) async => const PagedPeople.empty();
}

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

TextStyle? _f(TextStyle? style, String family) => style?.copyWith(fontFamily: family);

ButtonStyle? _button(ButtonStyle? style, String family) =>
    style?.copyWith(textStyle: WidgetStateProperty.resolveWith(
      (states) => _f(style.textStyle?.resolve(states), family),
    ));

/// The app builds several component styles straight from the raw typography,
/// so the family has to be applied to each of them, not just to the text theme.
ThemeData _withFont(ThemeData base, String family) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: family),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: family),
      listTileTheme: base.listTileTheme.copyWith(
        titleTextStyle: _f(base.listTileTheme.titleTextStyle, family),
        subtitleTextStyle: _f(base.listTileTheme.subtitleTextStyle, family),
      ),
      filledButtonTheme: FilledButtonThemeData(style: _button(base.filledButtonTheme.style, family)),
      textButtonTheme: TextButtonThemeData(style: _button(base.textButtonTheme.style, family)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _button(base.outlinedButtonTheme.style, family)),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _button(base.elevatedButtonTheme.style, family)),
      snackBarTheme: base.snackBarTheme.copyWith(
        contentTextStyle: _f(base.snackBarTheme.contentTextStyle, family),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        hintStyle: _f(base.inputDecorationTheme.hintStyle, family),
        labelStyle: _f(base.inputDecorationTheme.labelStyle, family),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        titleTextStyle: _f(base.appBarTheme.titleTextStyle, family),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'] ?? '';
    await _loadFont('CaptureLatin', [
      '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      '$root/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
      '$root/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
    ]);
    // One family per script: a family with several files does not fall back
    // between them for missing glyphs, so Arabic gets a font that has them.
    await _loadFont('CaptureArabic', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
    await _loadFont('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    Services.useSearch(_FakeSearch());
    Directory(_out).createSync(recursive: true);
  });

  Future<void> capture(
    WidgetTester tester, {
    required String name,
    required bool dark,
    required String locale,
    bool withHistory = true,
    String? type,
  }) async {
    LocalizationService().setLocale(Locale(locale));
    final history = SearchHistoryRepository.instance;
    await history.clear();
    if (withHistory) {
      for (final q in ['harry potter', 'dune', 'the batman', 'interstellar']) {
        await history.add(q);
      }
    }

    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: _withFont(dark ? AppTheme.dark() : AppTheme.light(),
          locale == 'ar' ? 'CaptureArabic' : 'CaptureLatin'),
      locale: Locale(locale),
      debugShowCheckedModeBanner: false,
      home: const SearchTab(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    if (type != null) {
      await tester.enterText(find.byType(TextField), type);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
    }

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_out/$name.png'));
  }

  testWidgets('search idle en dark', (t) => capture(t, name: 'search_idle_en_dark', dark: true, locale: 'en'));
  testWidgets('search idle ar dark', (t) => capture(t, name: 'search_idle_ar_dark', dark: true, locale: 'ar'));
  testWidgets('search idle en light', (t) => capture(t, name: 'search_idle_en_light', dark: false, locale: 'en'));
  testWidgets('search idle ar light', (t) => capture(t, name: 'search_idle_ar_light', dark: false, locale: 'ar'));
  testWidgets('search empty history en', (t) => capture(t, name: 'search_empty_en_dark', dark: true, locale: 'en', withHistory: false));
  testWidgets('search results en', (t) => capture(t, name: 'search_results_en_dark', dark: true, locale: 'en', type: 'matrix'));
}
