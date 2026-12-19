// Renders the bottom of the details page - the similar row - for a series and
// for a film, in Arabic and in English. Run with:
//   flutter test test/screenshots/details_capture.dart --update-goldens
// The PNGs land in /downloads/shots. The name does not end in _test.dart, so a
// plain `flutter test` never picks it up.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/keyword.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/movie_details_screen.dart';

const String _out = '/downloads/shots';

const _series = Movie(
  id: 1399,
  title: 'Game of Thrones',
  overview: 'Seven noble families fight for control of the mythical land of Westeros.',
  voteAverage: 8.4,
  voteCount: 24000,
  releaseDate: '2011-04-17',
);

const _film = Movie(
  id: 603,
  title: 'The Matrix',
  overview: 'A hacker learns the world he knows is a simulation.',
  voteAverage: 8.2,
  voteCount: 26000,
  releaseDate: '1999-03-31',
);

const _relatedSeries = [
  Movie(id: 94997, title: 'House of the Dragon', voteAverage: 8.4),
  Movie(id: 94605, title: 'Arcane', voteAverage: 8.7),
  Movie(id: 71446, title: 'La Casa de Papel', voteAverage: 8.2),
  Movie(id: 66732, title: 'Stranger Things', voteAverage: 8.6),
];

const _relatedFilms = [
  Movie(id: 604, title: 'The Matrix Reloaded', voteAverage: 7.2),
  Movie(id: 605, title: 'The Matrix Revolutions', voteAverage: 6.7),
  Movie(id: 27205, title: 'Inception', voteAverage: 8.4),
  Movie(id: 157336, title: 'Interstellar', voteAverage: 8.4),
];

const _keywords = [
  Keyword(id: 1, name: 'dystopia'),
  Keyword(id: 2, name: 'artificial intelligence'),
  Keyword(id: 3, name: 'simulated reality'),
  Keyword(id: 4, name: 'hacker'),
  Keyword(id: 5, name: 'chosen one'),
  Keyword(id: 6, name: 'cyberpunk'),
  Keyword(id: 7, name: 'martial arts'),
  Keyword(id: 8, name: 'philosophy'),
  Keyword(id: 9, name: 'underground world'),
  Keyword(id: 10, name: 'saviour'),
  Keyword(id: 11, name: 'dystopian future'),
  Keyword(id: 12, name: 'mind bending'),
];

class _FakeDetails extends MovieRepository {
  _FakeDetails({required this.isTv});

  final bool isTv;

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      MovieDetails(
        movie: isTv ? _series : _film,
        cast: const [],
        videos: const [],
        similar: isTv ? _relatedSeries : _relatedFilms,
        keywords: _keywords,
      );

  @override
  Future<WatchProviders> watchProviders(
    int movieId, {
    String region = 'EG',
    bool isTv = false,
  }) async =>
      const WatchProviders(region: 'EG', providers: []);

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [];
}

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    loader.addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  }
  await loader.load();
}

TextStyle? _f(TextStyle? style, String family) => style?.copyWith(fontFamily: family);

ThemeData _withFont(ThemeData base, String family) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: family),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: family),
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
    await _loadFont('CaptureArabic', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
    await _loadFont('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    await RatingRepository.instance.load();
    Directory(_out).createSync(recursive: true);
  });

  tearDown(Services.reset);

  Future<void> capture(
    WidgetTester tester, {
    required String name,
    required bool isTv,
    required String locale,
  }) async {
    LocalizationService().setLocale(Locale(locale));
    Services.useMovie(_FakeDetails(isTv: isTv));

    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: _withFont(AppTheme.dark(), locale == 'ar' ? 'CaptureArabic' : 'CaptureLatin'),
      locale: Locale(locale),
      debugShowCheckedModeBanner: false,
      // The app sets its own Directionality at the root; the screen is pumped
      // on its own here, so the same direction has to be supplied.
      home: Directionality(
        textDirection: locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: MovieDetailsScreen(movie: isTv ? _series : _film, isTv: isTv),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    // The similar row is the last block above the TMDb credit, so the capture
    // scrolls to the end of the page before taking the shot.
    final scrollable = find.byType(Scrollable).first;
    final target = isTv ? _relatedSeries.first.title : _relatedFilms.first.title;
    await tester.scrollUntilVisible(find.text(target), 200, scrollable: scrollable);
    await tester.pump();

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_out/$name.png'));
  }

  Future<void> captureKeywords(
    WidgetTester tester, {
    required String name,
    required String locale,
  }) async {
    LocalizationService().setLocale(Locale(locale));
    Services.useMovie(_FakeDetails(isTv: false));

    tester.view.physicalSize = const Size(430, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: _withFont(AppTheme.dark(), locale == 'ar' ? 'CaptureArabic' : 'CaptureLatin'),
      locale: Locale(locale),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: const MovieDetailsScreen(movie: _film),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    final heading = LocalizationService().t('keywords');
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text(heading), 200, scrollable: scrollable);
    await tester.pump();

    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_out/$name.png'));
  }

  testWidgets('film keyword chips ar',
      (t) => captureKeywords(t, name: 'details_keywords_ar', locale: 'ar'));
  testWidgets('film keyword chips en',
      (t) => captureKeywords(t, name: 'details_keywords_en', locale: 'en'));

  testWidgets('series similar row ar', (t) => capture(t, name: 'details_series_similar_ar', isTv: true, locale: 'ar'));
  testWidgets('series similar row en', (t) => capture(t, name: 'details_series_similar_en', isTv: true, locale: 'en'));
  testWidgets('film similar row ar', (t) => capture(t, name: 'details_film_similar_ar', isTv: false, locale: 'ar'));
}
