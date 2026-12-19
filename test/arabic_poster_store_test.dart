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

/// The Arabic poster for a film never changes, so it is learned once and kept:
/// one request per film for the life of the install, and a film TMDb has no
/// Arabic poster for is not asked about again.
class _FakeMovies extends MovieRepository {
  _FakeMovies();

  final List<int> asked = [];

  @override
  Future<String?> arabicPosterPath(int id, {bool isTv = false}) async {
    asked.add(id);
    return '/ar-$id.jpg';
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

  test('a learned poster survives a restart', () async {
    await ArabicPosterStore.instance.remember(603, '/ar-603.jpg');

    // A fresh launch: memory gone, the phone's storage still there.
    ArabicPosterStore.instance.resetForTesting();
    await ArabicPosterStore.instance.load();

    expect(ArabicPosterStore.instance.knows(603), isTrue);
    expect(ArabicPosterStore.instance.pathFor(603), '/ar-603.jpg');
  });

  test('"TMDb has none" is remembered too, so it is not asked again', () async {
    await ArabicPosterStore.instance.remember(604, null);
    expect(ArabicPosterStore.instance.knows(604), isTrue);
    expect(ArabicPosterStore.instance.pathFor(604), isNull);
  });

  testWidgets('a second visit to a film costs no request', (tester) async {
    final movies = _FakeMovies();
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('ar'));

    const film = Movie(id: 603, title: 'The Matrix', overview: '', posterPath: '/en.jpg');
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 200, child: LocalizedPoster(key: ValueKey('a'), movie: film)),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(movies.asked, [603]);
    expect(ArabicPosterStore.instance.pathFor(603), '/ar-603.jpg',
        reason: 'the answer is kept on the phone');

    // A fresh session on the same phone: the stored answer is used, and the
    // card paints the Arabic poster without a request.
    LocalizedPoster.clearCache();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 200, child: LocalizedPoster(key: ValueKey('b'), movie: film)),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(movies.asked, [603], reason: 'the stored poster is used, nothing is asked');
    final image = tester.widget<PosterImage>(find.byType(PosterImage));
    expect(image.url, contains('/ar-603.jpg'));
  });

  testWidgets('pre-warm asks for at most twelve cards and skips what it knows',
      (tester) async {
    final movies = _FakeMovies();
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('ar'));
    await ArabicPosterStore.instance.remember(1, '/ar-1.jpg');

    final ids = [for (var i = 1; i <= 30; i++) i];
    LocalizedPoster.prewarm(ids);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));

    expect(movies.asked.length, lessThanOrEqualTo(12));
    expect(movies.asked, isNot(contains(1)));
    expect(movies.asked.every((id) => ids.contains(id)), isTrue);
  });

  testWidgets('the session ceiling stops lookups instead of running away',
      (tester) async {
    final movies = _FakeMovies();
    Services.useMovie(movies);
    LocalizationService().setLocale(const Locale('ar'));

    LocalizedPoster.clearCache();
    ArabicPosterStore.instance.resetForTesting();
    await ArabicPosterStore.instance.load();
    for (var id = 1000; id < 1000 + ArabicPosters.sessionBudget; id++) {
      LocalizedPoster.prewarm([id], cap: 1);
    }
    await tester.pump(const Duration(milliseconds: 900));
    final spent = movies.asked.length;
    expect(spent, lessThanOrEqualTo(ArabicPosters.sessionBudget));

    LocalizedPoster.prewarm([999999], cap: 1);
    await tester.pump(const Duration(milliseconds: 900));
    expect(movies.asked.length, spent,
        reason: 'past the ceiling nothing more is requested');
  });
}
