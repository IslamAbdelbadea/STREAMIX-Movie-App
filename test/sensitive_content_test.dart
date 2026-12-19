import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/core/sensitive_content.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/tmdb/sensitive_gate.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';

/// TMDb answers for the titles the tests ask about: one adult-rated film, one
/// with a sexual keyword, and one ordinary film.
class _FakeClient extends TmdbClient {
  final List<String> calls = [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    calls.add(path);
    if (path == '/movie/1/release_dates') {
      return {
        'results': [
          {
            'iso_3166_1': 'US',
            'release_dates': [
              {'certification': 'R'},
            ],
          },
        ],
      };
    }
    if (path == '/movie/2/keywords') {
      return {
        'keywords': [
          {'id': 1, 'name': 'sexual content'},
        ],
      };
    }
    if (path == '/movie/1/keywords' || path == '/movie/2/release_dates') {
      return {'results': [], 'keywords': []};
    }
    return {'results': [], 'keywords': []};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SensitiveContentService().resetForTesting();
  });

  group('the policy', () {
    test('blocks the adult certifications', () {
      for (final rating in ['R', 'NC-17', 'TV-MA', '18', '18+', 'X', ' r ']) {
        expect(SensitiveContentPolicy.blocksCertification(rating), isTrue,
            reason: '$rating is an adults-only mark');
      }
    });

    test('leaves the ordinary certifications alone', () {
      for (final rating in ['PG', 'PG-13', 'TV-14', 'TV-PG', '', null, 'G']) {
        expect(SensitiveContentPolicy.blocksCertification(rating), isFalse,
            reason: '$rating is not an adults-only mark');
      }
    });

    test('blocks the sexual keywords, whatever the case', () {
      expect(SensitiveContentPolicy.blocksKeyword('Sex'), isTrue);
      expect(SensitiveContentPolicy.blocksKeyword('sexual content'), isTrue);
      expect(SensitiveContentPolicy.blocksKeyword('Erotic'), isTrue);
      expect(SensitiveContentPolicy.blocksKeyword('rape'), isTrue);
    });

    test('leaves the rest of the vocabulary alone', () {
      expect(SensitiveContentPolicy.blocksKeyword('violence'), isFalse);
      expect(SensitiveContentPolicy.blocksKeyword('murder'), isFalse);
      expect(SensitiveContentPolicy.blocksKeyword(''), isFalse);
    });

    test('a list is blocked when any keyword is', () {
      expect(SensitiveContentPolicy.blocksAnyKeyword(['space', 'nudity']), isTrue);
      expect(SensitiveContentPolicy.blocksAnyKeyword(['space', 'robots']), isFalse);
    });
  });

  group('the setting', () {
    test('starts off and stays off', () async {
      await SensitiveContentService().init();
      expect(SensitiveContentService().isEnabled, isFalse,
          reason: 'nothing is hidden until the person asks for it');
    });

    test('survives a restart', () async {
      await SensitiveContentService().setEnabled(true);
      SensitiveContentService().resetForTesting();
      await SensitiveContentService().init();
      expect(SensitiveContentService().isEnabled, isTrue);
    });
  });

  group('the gate', () {
    test('drops an R-rated film and a sexual-keyword film, keeps the rest', () async {
      await SensitiveContentService().setEnabled(true);
      final gate = SensitiveGate(_FakeClient());

      final visible = await gate.filter(const [
        Movie(id: 1, title: 'Rated R'),
        Movie(id: 2, title: 'Keyword'),
        Movie(id: 3, title: 'Ordinary'),
        Movie(id: 4, title: 'Flagged', adult: true),
      ]);

      expect(visible.map((m) => m.id), [3],
          reason: 'only the ordinary film survives');
    });

    test('does nothing while the filter is off', () async {
      final client = _FakeClient();
      final gate = SensitiveGate(client);
      const movies = [
        Movie(id: 1, title: 'Rated R'),
        Movie(id: 4, title: 'Flagged', adult: true),
      ];

      expect(await gate.filter(movies), movies);
      expect(client.calls, isEmpty, reason: 'no lookups are made at all');
    });

    test('asks TMDb once per title and remembers the answer', () async {
      await SensitiveContentService().setEnabled(true);
      final client = _FakeClient();
      final gate = SensitiveGate(client);

      await gate.isSensitive(1);
      await gate.isSensitive(1);

      expect(client.calls.where((path) => path == '/movie/1/release_dates'), hasLength(1));
    });
  });
}
