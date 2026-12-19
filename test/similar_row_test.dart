import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/recommender/streamix_model.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/movie_details_cubit.dart';
import 'package:streamix/features/details/movie_details_screen.dart';

/// The similar row is one row with one name on both kinds of page, and on a
/// series page it is TMDb's list of series, never the film recommender's.
const _series = Movie(id: 1399, title: 'Game of Thrones');
const _similarSeries = Movie(id: 94997, title: 'House of the Dragon');
const _film = Movie(id: 603, title: 'The Matrix');

class _Repo extends MovieRepository {
  int byIdsCalls = 0;

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(
        movie: _series,
        cast: [],
        videos: [],
        similar: [_similarSeries],
      );

  @override
  Future<WatchProviders> watchProviders(
    int movieId, {
    String region = 'EG',
    bool isTv = false,
  }) async =>
      const WatchProviders(region: 'EG', providers: []);

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async {
    byIdsCalls++;
    return const [Movie(id: 27205, title: 'Inception')];
  }
}

Future<void> _pump(WidgetTester tester, {required bool isTv, required String language}) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: MovieDetailsScreen(movie: isTv ? _series : _film, isTv: isTv),
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await RatingRepository.instance.load();
    await LocalizationService().init();
    await StreamixModel.ensureLoaded();
  });

  tearDown(Services.reset);

  test('a series page keeps TMDb similar and never asks the film model', () async {
    final repo = _Repo();
    Services.useMovie(repo);
    final cubit = MovieDetailsCubit(repo, _series.id, isTv: true);

    await cubit.load();
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(repo.byIdsCalls, 0,
        reason: 'a film recommender must not answer for a series');
    expect(cubit.state.similarFromModel, isNull);
    expect(cubit.state.details!.similar.single.title, 'House of the Dragon');
    await cubit.close();
  });

  test('a film page still asks the model for its similar row', () async {
    final repo = _Repo();
    Services.useMovie(repo);
    final cubit = MovieDetailsCubit(repo, _film.id);

    await cubit.load();
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(repo.byIdsCalls, 1);
    await cubit.close();
  });

  testWidgets('the row is called Similar on a series page, English', (tester) async {
    Services.useMovie(_Repo());
    await _pump(tester, isTv: true, language: 'en');

    expect(find.text('Similar'), findsOneWidget);
    expect(find.text('Similar Movies'), findsNothing,
        reason: 'a series page must not call its related series movies');
    expect(find.text('House of the Dragon'), findsWidgets);
  });

  testWidgets('the row is called مشابه on a series page, Arabic', (tester) async {
    Services.useMovie(_Repo());
    await _pump(tester, isTv: true, language: 'ar');

    expect(find.text('مشابه'), findsOneWidget);
    expect(find.text('أفلام مشابهة'), findsNothing);
  });
}
