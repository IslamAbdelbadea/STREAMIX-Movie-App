import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/keyword.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/features/profile/profile_screen.dart';
import 'package:streamix/features/search/search_tab.dart';
import 'package:streamix/features/settings/settings_screen.dart';

/// Light mode is a real theme, not the dark one with lighter text. The test
/// walks everything the screen actually paints and fails if any of it is still
/// one of the dark palette's surfaces.
class _QuietSearch extends SearchRepository {
  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async => const PagedMedia(
        items: [MediaItem(id: 603, type: MediaType.movie, title: 'The Matrix', overview: '')],
        page: 1,
        totalPages: 1,
      );

  @override
  Future<List<Keyword>> keywords(String query, {int limit = 8}) async => const [];

  @override
  Future<PagedPeople> people(String query, {int page = 1}) async =>
      const PagedPeople.empty();
}

/// Every surface a screen actually paints, so a leftover dark panel is caught
/// rather than eyeballed.
Set<Color> paintedSurfaces(WidgetTester tester) {
  final painted = <Color>{};
  for (final element in find.byType(Material).evaluate()) {
    final material = element.widget as Material;
    if (material.color != null) painted.add(material.color!);
  }
  for (final element in find.byType(DecoratedBox).evaluate()) {
    final box = element.widget as DecoratedBox;
    final decoration = box.decoration;
    if (decoration is BoxDecoration && decoration.color != null) {
      painted.add(decoration.color!);
    }
  }
  return painted;
}

final Set<Color> darkPalette = {
  AppPalette.darkSurface,
  AppPalette.darkContainer,
  AppPalette.darkHigh,
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalizationService().setLocale(const Locale('ar'));
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(arabic: true),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('settings paints no dark surface in light mode', (tester) async {
    await pumpSettings(tester);

    final painted = paintedSurfaces(tester);
    final leftovers = painted.intersection(darkPalette);
    expect(leftovers, isEmpty,
        reason: 'these are dark-palette surfaces painted on a light page: $leftovers');
    expect(painted, isNotEmpty, reason: 'the screen paints something');
  });

  testWidgets('settings uses the light palette for its text and surface',
      (tester) async {
    await pumpSettings(tester);

    final context = tester.element(find.byType(SettingsScreen));
    final scheme = Theme.of(context).colorScheme;
    expect(scheme.surface, AppPalette.lightSurface);
    expect(scheme.onSurface, AppPalette.lightOnSurface);
    expect(scheme.brightness, Brightness.light);
  });

  testWidgets('search paints no dark surface in light mode', (tester) async {
    Services.useSearch(_QuietSearch());
    addTearDown(Services.reset);

    tester.view.physicalSize = const Size(1500, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(arabic: true),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const Scaffold(body: SearchTab()),
    ));
    await tester.pump();

    final leftovers = paintedSurfaces(tester).intersection(darkPalette);
    expect(leftovers, isEmpty,
        reason: 'dark surfaces on a light search page: $leftovers');
  });

  testWidgets('profile paints no dark surface in light mode', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    LocalizationService().setLocale(const Locale('ar'));
    await LibraryRepository.instance.load();

    tester.view.physicalSize = const Size(1500, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(arabic: true),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const Scaffold(body: ProfileScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final leftovers = paintedSurfaces(tester).intersection(darkPalette);
    expect(leftovers, isEmpty,
        reason: 'dark surfaces on a light profile page: $leftovers');
  });
}
