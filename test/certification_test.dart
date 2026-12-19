import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';

/// TMDb holds a film's certifications inside release_dates and a series'
/// inside content_ratings, in country blocks.
class _FakeClient extends TmdbClient {
  _FakeClient(this.answers);

  final Map<String, Map<String, dynamic>> answers;
  final List<String> paths = [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    paths.add(path);
    return answers[path] ?? {'results': []};
  }
}

void main() {
  test('a film takes its certification from the release dates', () async {
    final client = _FakeClient({
      '/movie/1/release_dates': {
        'results': [
          {
            'iso_3166_1': 'US',
            'release_dates': [
              {'certification': 'PG-13'},
            ],
          },
        ],
      },
    });

    expect(await MovieRepository(client: client).certification(1), 'PG-13');
  });

  test('Egypt wins when both countries have a mark, and only one is returned', () async {
    final client = _FakeClient({
      '/movie/2/release_dates': {
        'results': [
          {
            'iso_3166_1': 'US',
            'release_dates': [
              {'certification': 'R'},
            ],
          },
          {
            'iso_3166_1': 'EG',
            'release_dates': [
              {'certification': '+16'},
            ],
          },
        ],
      },
    });

    expect(await MovieRepository(client: client).certification(2), '+16');
  });

  test('a series takes its rating from the content ratings', () async {
    final client = _FakeClient({
      '/tv/1399/content_ratings': {
        'results': [
          {'iso_3166_1': 'US', 'rating': 'TV-MA'},
        ],
      },
    });

    final rating = await MovieRepository(client: client).certification(1399, isTv: true);
    expect(rating, 'TV-MA');
    expect(client.paths, contains('/tv/1399/content_ratings'));
  });

  test('a title TMDb holds no certification for shows nothing', () async {
    final client = _FakeClient({});
    expect(await MovieRepository(client: client).certification(3), isNull);
  });

  test('the answer is asked once and remembered', () async {
    final client = _FakeClient({
      '/movie/4/release_dates': {
        'results': [
          {
            'iso_3166_1': 'US',
            'release_dates': [
              {'certification': 'R'},
            ],
          },
        ],
      },
    });
    final repository = MovieRepository(client: client);

    await repository.certification(4);
    await repository.certification(4);

    expect(client.paths.where((p) => p == '/movie/4/release_dates'), hasLength(1));
  });
}
