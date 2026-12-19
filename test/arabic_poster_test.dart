import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/local/arabic_poster_store.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/widgets/localized_poster.dart';
import 'package:streamix/widgets/poster_image.dart';

const _film = Movie(id: 603, title: 'The Matrix', overview: '', posterPath: '/en.jpg');

class _FakeMovies extends MovieRepository {
  _FakeMovies({this.hasArabic = true});

  final bool hasArabic;
  final List<int> asked = [];

  @override
  Future<String?> arabicPosterPath(int id, {bool isTv = false}) async {
    asked.add(id);
    return hasArabic ? '/ar-$id.jpg' : null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    LocalizedPoster.clearCache();
    ArabicPosterStore.instance.resetForTesting();
    await ArabicPosterStore.instance.load();
  });

  testWidgets('in Arabic a card asks for the Arabic poster once', (tester) async {
    final movies = _FakeMovies();
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('ar'));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SizedBox(width: 200, child: LocalizedPoster(movie: _film))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(movies.asked, [603]);
    final image = tester.widget<PosterImage>(find.byType(PosterImage));
    expect(image.url, contains('/ar-603.jpg'));

    // A rebuild for the same film does not ask again.
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SizedBox(width: 200, child: LocalizedPoster(movie: _film))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(movies.asked, [603]);
  });

  testWidgets('with no Arabic poster the default one stays', (tester) async {
    final movies = _FakeMovies(hasArabic: false);
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('ar'));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SizedBox(width: 200, child: LocalizedPoster(movie: _film))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final image = tester.widget<PosterImage>(find.byType(PosterImage));
    expect(image.url, contains('/en.jpg'));
  });

  testWidgets('in English nothing is asked at all', (tester) async {
    final movies = _FakeMovies();
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('en'));

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SizedBox(width: 200, child: LocalizedPoster(movie: _film))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(movies.asked, isEmpty);
    final image = tester.widget<PosterImage>(find.byType(PosterImage));
    expect(image.url, contains('/en.jpg'));
  });
}
