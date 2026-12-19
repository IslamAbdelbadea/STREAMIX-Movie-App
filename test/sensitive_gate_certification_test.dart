import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/sensitive_gate.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';

/// TMDb's release_dates for one film: one country block per entry, in the order
/// TMDb returns them, with the certifications that country printed.
class _ReleaseClient extends TmdbClient {
  _ReleaseClient(this.byCountry);

  final Map<String, List<String>> byCountry;
  final List<String> calls = [];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    calls.add(path);
    if (path.endsWith('/keywords')) return {'keywords': []};
    return {
      'results': [
        for (final country in byCountry.entries)
          {
            'iso_3166_1': country.key,
            'release_dates': [
              for (final certification in country.value) {'certification': certification},
            ],
          },
      ],
    };
  }
}

void main() {
  test('a later R cut does not hide a title whose own mark is PG-13', () async {
    // Batman v Superman lists PG-13 for the cinema release and R for the
    // Ultimate Edition in the same country block.
    final client = _ReleaseClient({
      'US': ['PG-13', 'R'],
    });
    final gate = SensitiveGate(client);

    expect(await gate.certification(1, isTv: false), 'PG-13');
    expect(await gate.isSensitive(1), isFalse,
        reason: 'the pill says PG-13, so the filter must not hide it');
  });

  test('a title whose own mark is R is hidden', () async {
    final gate = SensitiveGate(_ReleaseClient({
      'US': ['R'],
    }));

    expect(await gate.certification(2, isTv: false), 'R');
    expect(await gate.isSensitive(2), isTrue);
  });

  test('the region is read first, the same way the pill reads it', () async {
    final gate = SensitiveGate(_ReleaseClient({
      'EG': ['18'],
      'US': ['PG-13'],
    }));

    expect(await gate.certification(3, isTv: false), '18');
    expect(await gate.isSensitive(3), isTrue);
  });

  test('no certification at all blocks nothing on the rating', () async {
    final gate = SensitiveGate(_ReleaseClient({}));

    expect(await gate.certification(4, isTv: false), isNull);
    expect(await gate.isSensitive(4), isFalse,
        reason: 'a title TMDb holds no mark for is judged on its keywords alone');
  });

  test('the repository and the gate answer with the same mark', () async {
    final repository = MovieRepository(client: _ReleaseClient({
      'US': ['PG-13', 'R'],
    }));

    expect(await repository.certification(5), 'PG-13');
    expect(await repository.isSensitive(5), isFalse);
  });

  test('one certification request serves both the pill and the filter', () async {
    final client = _ReleaseClient({
      'US': ['PG-13'],
    });
    final repository = MovieRepository(client: client);

    await repository.certification(6);
    await repository.isSensitive(6);

    expect(client.calls.where((path) => path == '/movie/6/release_dates'), hasLength(1),
        reason: 'the mark is read once and cached, not twice');
  });
}
