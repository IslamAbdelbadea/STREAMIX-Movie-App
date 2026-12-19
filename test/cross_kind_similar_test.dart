import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/core/sensitive_content.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/details/movie_details_screen.dart';

/// A film with three genres and keywords, and a discover answer with one film
/// already in the same-kind row, one duplicate and three usable series.
class _FakeClient extends TmdbClient {
  _FakeClient({this.keywords = const [1, 2, 3, 4]});

  final List<int> keywords;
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
          for (final id in keywords) {'id': id, 'name': 'keyword $id'},
        ],
        'results': [
          for (final id in keywords) {'id': id, 'name': 'keyword $id'},
        ],
      };
    }
    if (path == '/discover/tv') {
      return {
        'results': [
          {'id': 10, 'name': 'Already in the row'},
          {'id': 11, 'name': 'House of the Dragon'},
          {'id': 11, 'name': 'Duplicate'},
          {'id': 12, 'name': 'The Last of Us'},
          {'id': 13, 'name': 'Andor'},
          {'id': 14, 'name': 'The Bear'},
        ],
      };
    }
    return {'results': []};
  }
}

const _film = Movie(
  id: 1,
  title: 'A film',
  genreIds: [12, 28, 878],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SensitiveContentService().resetForTesting();
  });

  group('the cross-kind row', () {
    test('asks discover on the other media type with the genres and keywords', () async {
      final client = _FakeClient();
      final repository = MovieRepository(client: client);

      final cross = await repository.crossKindSimilar(_film, isTv: false, exclude: {10});

      expect(client.paths, contains('/discover/tv'),
          reason: 'a film asks the series catalogue');
      final query = client.queries[client.paths.indexOf('/discover/tv')]!;
      expect(query['with_genres'], '12|28|878');
      expect(query['with_keywords'], '1|2|3|4');
      expect(query['sort_by'], 'popularity.desc');
      expect(query['vote_count.gte'], '200');
      expect(cross.map((m) => m.title), ['House of the Dragon', 'The Last of Us', 'Andor', 'The Bear'],
          reason: 'duplicates collapse and the title itself is never returned');
    });

    test('a series asks the film catalogue', () async {
      final client = _FakeClient();
      final repository = MovieRepository(client: client);

      await repository.crossKindSimilar(_film, isTv: true);

      expect(client.paths, contains('/discover/movie'));
    });

    test('a title with fewer than two genres shows nothing at all', () async {
      final client = _FakeClient();
      final repository = MovieRepository(client: client);

      final cross = await repository.crossKindSimilar(
        const Movie(id: 2, title: 'Thin', genreIds: [18]),
        isTv: false,
      );

      expect(cross, isEmpty);
      expect(client.paths, isEmpty, reason: 'no request is made for a thin match');
    });

    test('a title with fewer than two keywords shows nothing at all', () async {
      final client = _FakeClient(keywords: [1]);
      final repository = MovieRepository(client: client);

      final cross = await repository.crossKindSimilar(_film, isTv: false);

      expect(cross, isEmpty);
      expect(client.paths.where((p) => p.startsWith('/discover')), isEmpty);
    });

    test('titles already in the same-kind row are not repeated', () async {
      final client = _FakeClient();
      final repository = MovieRepository(client: client);

      final cross = await repository.crossKindSimilar(
        _film,
        isTv: false,
        exclude: {11},
      );

      expect(cross.map((m) => m.id), isNot(contains(11)));
    });
  });

  group('the row itself', () {
    const same = [
      Movie(id: 1, title: 'One'),
      Movie(id: 2, title: 'Two'),
      Movie(id: 3, title: 'Three'),
      Movie(id: 4, title: 'Four'),
    ];
    const cross = [
      Movie(id: 10, title: 'Cross one'),
      Movie(id: 11, title: 'Cross two'),
      Movie(id: 12, title: 'Cross three'),
      Movie(id: 13, title: 'Cross four'),
    ];

    test('same-kind matches stay first and the cross-kind part is a third', () {
      final row = similarRow(same: same, cross: cross);

      expect(row.take(4).map((m) => m.id), [1, 2, 3, 4]);
      expect(row.length, 6, reason: 'four same-kind plus at most two cross-kind');
    });

    test('no cross-kind titles means the same row as before', () {
      expect(similarRow(same: same, cross: const []), same);
    });

    test('a page with no same-kind matches still shows the cross-kind ones', () {
      expect(similarRow(same: const [], cross: cross), cross);
    });
  });
}
