import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/profile/profile_screen.dart';

class _Fake extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async =>
      const PagedMovies(movies: <Movie>[], page: 1, totalPages: 1, totalResults: 0);
  @override
  Future<PagedMovies> topRated({int page = 1}) async =>
      const PagedMovies(movies: <Movie>[], page: 1, totalPages: 1, totalResults: 0);
  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async =>
      const PagedMovies(movies: <Movie>[], page: 1, totalPages: 1, totalResults: 0);
  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      MovieDetails(movie: Movie(id: movieId, title: 'Film $movieId'), cast: [], videos: [], similar: []);
  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Services.useMovie(_Fake());
    await LocalizationService().init();
    await LibraryRepository.instance.load();
    for (final movie in LibraryRepository.instance.watchlist) {
      await LibraryRepository.instance.toggleWatchlist(movie);
    }
  });

  tearDown(Services.reset);

  testWidgets('long press selects, select all, delete removes and undo restores',
      (tester) async {
    final library = LibraryRepository.instance;
    await library.toggleWatchlist(const Movie(id: 1, title: 'One'));
    await library.toggleWatchlist(const Movie(id: 2, title: 'Two'));
    await library.toggleWatchlist(const Movie(id: 3, title: 'Three'));
    expect(library.watchlistCount, 3);

    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const ProfileScreen(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final t = LocalizationService();

    // Long press the first poster: selection mode starts with one selected.
    await tester.longPress(find.text('One'));
    await tester.pump();
    expect(find.text(t.t('selected_count').replaceFirst('%n', '1')), findsOneWidget);

    // Select all, then delete the lot in one action.
    await tester.tap(find.text(t.t('select_all')));
    await tester.pump();
    expect(find.text(t.t('selected_count').replaceFirst('%n', '3')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(library.watchlistCount, 0);
    expect(find.text(t.t('select_all')), findsNothing, reason: 'selection mode ends');

    // Undo puts them back.
    await tester.tap(find.text(t.t('undo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(library.watchlistCount, 3);
  });
}
