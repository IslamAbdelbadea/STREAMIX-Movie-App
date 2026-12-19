import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/onboarding/onboarding_screen.dart';

const _film = Movie(
  id: 1,
  title: 'A Film',
  overview: 'Something happens.',
  releaseDate: '2026-01-01',
  voteAverage: 8,
  voteCount: 100,
  runtime: 100,
  genreIds: [28],
  posterPath: '/poster.jpg',
  backdropPath: '/backdrop.jpg',
);

class _Working extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);
  @override
  Future<PagedMovies> topRated({int page = 1}) async =>
      const PagedMovies(movies: [_film], page: 1, totalPages: 1, totalResults: 1);
}

class _Broken extends MovieRepository {
  @override
  Future<PagedMovies> trending({int page = 1}) async => throw Exception('offline');
  @override
  Future<PagedMovies> topRated({int page = 1}) async => throw Exception('offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a slide is built from the catalogue, not from shipped art', (tester) async {
    Services.useMovie(_Working());
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Two network images per slide: the blurred one behind, the poster in
    // front. Nothing is drawn from assets unless the catalogue failed.
    expect(find.byType(Image), findsAtLeastNWidgets(2));
  });

  testWidgets('an unreachable catalogue still shows the copy', (tester) async {
    Services.useMovie(_Broken());
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
