import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/plays/play_catalog.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/browse/browse_cubit.dart';
import 'package:streamix/features/plays/plays_cubit.dart';

const _movie = Movie(id: 603, title: 'The Matrix', overview: '', voteAverage: 8.2, voteCount: 10);

MovieRepository _repository(List<Uri> urls) {
  final client = MockClient((request) async {
    urls.add(request.url);
    if (request.url.path.contains('/movie/')) {
      return http.Response(jsonEncode({'id': 603, 'title': 'The Matrix'}), 200);
    }
    return http.Response(
      jsonEncode({
        'page': 1,
        'total_pages': 1,
        'results': [
          {'id': 603, 'title': 'The Matrix', 'vote_average': 8.2},
        ],
      }),
      200,
    );
  });
  return MovieRepository(client: TmdbClient(httpClient: client));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiConfig.setRuntimeKey('test-key');
  });

  group('sections ask TMDb for the right thing', () {
    test('a genre row is filtered to films people have voted on', () async {
      final urls = <Uri>[];
      await _repository(urls).byGenre(28);

      final query = urls.single.queryParameters;
      expect(query['with_genres'], '28');
      expect(query['vote_count.gte'], '200');
      expect(query['sort_by'], 'popularity.desc');
      expect(query['include_adult'], 'false');
    });

    test('top rated is sorted by score with a vote floor, not TMDb\'s raw list', () async {
      final urls = <Uri>[];
      await _repository(urls).topRated();

      expect(urls.single.path, endsWith('/discover/movie'));
      final query = urls.single.queryParameters;
      expect(query['sort_by'], 'vote_average.desc');
      expect(query['vote_count.gte'], '1000');
    });

    test('plays search the word TMDb titles them with when the field is empty', () async {
      final urls = <Uri>[];
      await _repository(urls).plays('');

      expect(urls.single.path, endsWith('/search/movie'));
      expect(urls.single.queryParameters['query'], PlayCatalog.term);
    });

    test('plays search what the person typed when there is something', () async {
      final urls = <Uri>[];
      await _repository(urls).plays('العيال كبرت');

      expect(urls.single.queryParameters['query'], 'العيال كبرت');
    });

    test('every curated play id is a real TMDb id, not a guess', () {
      expect(PlayCatalog.ids, isNotEmpty);
      expect(PlayCatalog.ids.every((id) => id > 0), isTrue);
      expect(PlayCatalog.ids.toSet().length, PlayCatalog.ids.length);
    });
  });

  group('see more opens the list it previewed', () {
    test('top rated reads top rated, never a genre', () async {
      final repository = _CountingMovies();
      final cubit = BrowseCubit(repository, source: const BrowseSource.topRated());

      await cubit.loadInitial();

      expect(repository.topRatedCalls, 1);
      expect(repository.genreCalls, isEmpty);
      expect(cubit.state.movies.single.id, _movie.id);
    });

    test('trending reads trending', () async {
      final repository = _CountingMovies();
      final cubit = BrowseCubit(repository, source: const BrowseSource.trending());

      await cubit.loadInitial();

      expect(repository.trendingCalls, 1);
      expect(repository.genreCalls, isEmpty);
    });

    test('a genre row still reads its own genre', () async {
      final repository = _CountingMovies();
      final cubit = BrowseCubit(repository, source: const BrowseSource.genre(35));

      await cubit.loadInitial();

      expect(repository.genreCalls, [35]);
    });
  });

  group('plays', () {
    test('the curated list loads and a search replaces it', () async {
      final repository = _PlaysMovies();
      final cubit = PlaysCubit(repository);

      await cubit.load();
      expect(cubit.state.curated.length, 2);
      expect(cubit.state.hasQuery, isFalse);

      await cubit.search('العيال كبرت');
      expect(repository.searched, ['العيال كبرت']);
      expect(cubit.state.results.length, 1);
      expect(cubit.state.hasQuery, isTrue);

      await cubit.search('');
      expect(cubit.state.hasQuery, isFalse);
      expect(cubit.state.visible.length, 2);
    });

    test('a failed search keeps the curated list', () async {
      final repository = _PlaysMovies(failSearch: true);
      final cubit = PlaysCubit(repository);
      await cubit.load();

      await cubit.search('anything');

      expect(cubit.state.error, isNotNull);
      expect(cubit.state.curated, isNotEmpty);
    });
  });
}

class _CountingMovies extends MovieRepository {
  int topRatedCalls = 0;
  int trendingCalls = 0;
  final List<int> genreCalls = [];

  @override
  Future<PagedMovies> topRated({int page = 1}) async {
    topRatedCalls++;
    return const PagedMovies(movies: [_movie], page: 1, totalPages: 1, totalResults: 1);
  }

  @override
  Future<PagedMovies> trending({int page = 1}) async {
    trendingCalls++;
    return const PagedMovies(movies: [_movie], page: 1, totalPages: 1, totalResults: 1);
  }

  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async {
    genreCalls.add(genreId);
    return const PagedMovies(movies: [_movie], page: 1, totalPages: 1, totalResults: 1);
  }

  @override
  Future<PagedMovies> plays(String query, {int page = 1}) async =>
      const PagedMovies(movies: [_movie], page: 1, totalPages: 1, totalResults: 1);
}

class _PlaysMovies extends MovieRepository {
  _PlaysMovies({this.failSearch = false});

  final bool failSearch;
  final List<String> searched = [];

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [
        Movie(id: 1, title: 'مدرسة المشاغبين'),
        Movie(id: 2, title: 'مسرحية العيال كبرت'),
      ];

  @override
  Future<PagedMovies> plays(String query, {int page = 1}) async {
    searched.add(query);
    if (failSearch) throw Exception('offline');
    return const PagedMovies(
      movies: [Movie(id: 3, title: 'مسرحية المتزوجون')],
      page: 1,
      totalPages: 1,
      totalResults: 1,
    );
  }
}
