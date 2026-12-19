import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/data/models/keyword.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/browse/keyword_screen.dart';
import 'package:streamix/core/sensitive_content.dart';

/// Answers the three keyword paths this feature uses and records the calls.
class _FakeClient extends TmdbClient {
  final List<String> paths = [];
  final List<Map<String, String>?> queries = [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    paths.add(path);
    queries.add(query);
    if (path.endsWith('/keywords')) {
      return {
        'keywords': [
          for (var i = 1; i <= 15; i++) {'id': i, 'name': 'keyword $i'},
        ],
      };
    }
    if (path == '/search/keyword') {
      return {
        'results': [
          {'id': 100, 'name': 'time travel'},
          {'id': -1, 'name': 'broken'},
          {'id': 101, 'name': ''},
          {'id': 102, 'name': 'time loop'},
        ],
      };
    }
    if (path.startsWith('/discover/')) {
      return {
        'page': 1,
        'total_pages': 1,
        'results': [
          {'id': 7, 'title': 'A film', 'genre_ids': [878]},
        ],
      };
    }
    return {'results': []};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the details chips are capped at twelve keywords', () async {
    final client = _FakeClient();
    final repository = MovieRepository(client: client);

    final keywords = await repository.keywords(1);

    expect(keywords, hasLength(12));
    expect(keywords.first.name, 'keyword 1');
    // One keywords request, cached: asking again must not hit the network.
    final before = client.paths.length;
    await repository.keywords(1);
    expect(client.paths.length, before);
  });

  test('keyword search drops entries TMDb cannot use', () async {
    final repository = MovieRepository(client: _FakeClient());

    final results = await repository.searchKeywords('  time  ');

    expect(results.map((keyword) => keyword.name), ['time travel', 'time loop']);
    expect(results.every((keyword) => keyword.isValid), isTrue);
  });

  test('an empty query never reaches TMDb', () async {
    final client = _FakeClient();
    final repository = MovieRepository(client: client);

    expect(await repository.searchKeywords('   '), isEmpty);
    expect(client.paths, isEmpty);
  });

  test('a keyword opens a discover list, filtered and paged like any row', () async {
    final client = _FakeClient();
    final repository = MovieRepository(client: client);

    final page = await repository.byKeyword(42, page: 2);

    expect(client.paths.last, '/discover/movie');
    expect(client.queries.last?['with_keywords'], '42');
    expect(client.queries.last?['page'], '2');
    expect(page.movies.single.id, 7);
  });

  test('a series keyword asks discover for series', () async {
    final client = _FakeClient();
    final repository = MovieRepository(client: client);

    await repository.byKeyword(42, isTv: true);

    expect(client.paths.last, '/discover/tv');
    expect(client.queries.last?['with_keywords'], '42');
  });

  test('a keyword with no id or no name is not a keyword', () {
    expect(Keyword.fromJson({'id': 0, 'name': 'x'}).isValid, isFalse);
    expect(Keyword.fromJson({'id': 5, 'name': '  '}).isValid, isFalse);
    expect(Keyword.fromJson({'id': 5, 'name': 'heist'}).isValid, isTrue);
  });

  group('search suggestions', () {
    test('an empty query suggests nothing', () async {
      final client = _FakeClient();
      final repository = SearchRepository(client: client);

      expect(await repository.keywords('  '), isEmpty);
      expect(client.paths, isEmpty);
    });

    test('suggestions are capped at eight and unusable rows dropped', () async {
      final repository = SearchRepository(client: _KeywordClient());

      final keywords = await repository.keywords('time');

      expect(keywords, hasLength(8));
      expect(keywords.first.name, 'keyword 1');
    });

    test('suggestions cost one request, even with the filter on', () async {
      final service = SensitiveContentService();
      await service.init();
      await service.setEnabled(true);
      final client = _KeywordClient();
      final repository = SearchRepository(client: client);

      final keywords = await repository.keywords('time');

      // Name-only: the row never asks what a keyword would return, so it stays
      // instant and never spends the key on a suggestion.
      expect(keywords, hasLength(8));
      expect(client.paths, ['/search/keyword']);
      await service.setEnabled(false);
    });
  });
  testWidgets('a grid the filter emptied says so, instead of looking broken',
      (tester) async {
    await LocalizationService().init();
    final service = SensitiveContentService();
    await service.init();
    await service.setEnabled(true);
    Services.useMovie(_EmptyKeywordRepository());

    await tester.pumpWidget(MaterialApp(
      home: const KeywordScreen(keyword: Keyword(id: 5, name: 'heist')),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final text = LocalizationService();
    expect(find.textContaining(text.t('hidden_by_filter')), findsOneWidget);
    expect(find.textContaining(text.t('hidden_by_filter_note')), findsOneWidget);
    await service.setEnabled(false);
  });
}

/// Two suggested keywords: the first has a title in its discover page, the
/// second has none.
class _KeywordClient extends TmdbClient {
  final List<String> paths = [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    paths.add(path);
    if (path == '/search/keyword') {
      return {
        'results': [
          for (var i = 1; i <= 10; i++) {'id': i, 'name': 'keyword $i'},
        ],
      };
    }
    if (path == '/discover/movie') {
      final id = int.tryParse(query?['with_keywords'] ?? '') ?? 0;
      return {
        'page': 1,
        'total_pages': 1,
        'results': id == 1
            ? [
                {'id': 900, 'title': 'A film', 'genre_ids': [18]},
              ]
            : <Map<String, dynamic>>[],
      };
    }
    return {'results': []};
  }
}

/// TMDb has titles for the keyword, the filter hides every one of them.
class _EmptyKeywordRepository extends MovieRepository {
  @override
  Future<PagedMovies> byKeyword(int keywordId, {int page = 1, bool isTv = false}) async =>
      const PagedMovies(movies: [], page: 1, totalPages: 3, totalResults: 60);
}
