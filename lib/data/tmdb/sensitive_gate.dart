import 'package:flutter/foundation.dart';

import '../../core/config/api_config.dart';
import '../../core/sensitive_content.dart';
import '../models/movie.dart';
import '../models/keyword.dart';
import 'tmdb_client.dart';

/// The one rule that decides whether a title is sexual or sexual-violent
/// content, read from TMDb and cached for the life of the process.
///
/// Both TMDb readers share it, so a title hidden in search is hidden in the
/// rails too. Answers are cached by kind and id; a title's certification does
/// not change between screens. A failed lookup answers "not sensitive", so a
/// network problem never hides something the person can otherwise see.
class SensitiveGate {
  SensitiveGate(this._client);

  final TmdbClient _client;
  final Map<String, bool> _cache = {};

  Future<bool> isSensitive(int id, {bool isTv = false}) async {
    final key = '${isTv ? 'tv' : 'movie'}:$id';
    final cached = _cache[key];
    if (cached != null) return cached;

    var blocked = false;
    try {
      blocked = SensitiveContentPolicy.blocksCertification(
        await certification(id, isTv: isTv),
      );
      if (!blocked) {
        blocked = SensitiveContentPolicy.blocksAnyKeyword(
          await _keywords(id, isTv: isTv),
        );
      }
    } catch (error) {
      debugPrint('Content check skipped for $key: $error');
      blocked = false;
    }
    _cache[key] = blocked;
    return blocked;
  }

  final Map<String, String?> _certifications = {};

  /// The one age certification the app prints for a title: the app's region
  /// first and the United States second, taking the mark that country's first
  /// release carries. This is exactly the value the details page shows in its
  /// pill, and the filter judges on this same single value - so a title can
  /// never read PG-13 on its own page and be hidden anyway because a later cut
  /// of it was rated R.
  ///
  /// A title TMDb holds no certification for answers null, which blocks
  /// nothing: the keyword check is then the only thing that can hide it.
  Future<String?> certification(int id, {required bool isTv}) async {
    final key = '${isTv ? 'tv' : 'movie'}:$id';
    if (_certifications.containsKey(key)) return _certifications[key];

    String? found;
    final json = await _client.get(
      isTv ? '/tv/$id/content_ratings' : '/movie/$id/release_dates',
      ttl: ApiConfig.detailCacheTtl,
    );
    final results = (json['results'] as List?) ?? const [];
    for (final country in SensitiveContentPolicy.certificationCountries) {
      for (final entry in results) {
        if (entry is! Map<String, dynamic>) continue;
        if (entry['iso_3166_1'] != country) continue;
        final values = <String>[
          if (isTv) '${entry['rating'] ?? ''}',
          for (final release in (entry['release_dates'] as List?) ?? const [])
            if (release is Map<String, dynamic>) '${release['certification'] ?? ''}',
        ].map((value) => value.trim()).where((value) => value.isNotEmpty);
        if (values.isNotEmpty) {
          found = values.first;
          break;
        }
      }
      if (found != null) break;
    }
    _certifications[key] = found;
    return found;
  }

  final Map<String, List<Map<String, dynamic>>> _keywordRows = {};

  /// One keywords request per title, shared by the content check and the
  /// cross-kind row.
  Future<List<Map<String, dynamic>>> _keywordEntries(int id, {required bool isTv}) async {
    final key = '${isTv ? 'tv' : 'movie'}:$id';
    final cached = _keywordRows[key];
    if (cached != null) return cached;
    final json = await _client.get(
      isTv ? '/tv/$id/keywords' : '/movie/$id/keywords',
      ttl: ApiConfig.detailCacheTtl,
    );
    final list = isTv
        ? (json['results'] as List?) ?? const []
        : (json['keywords'] as List?) ?? const [];
    final rows = list.whereType<Map<String, dynamic>>().toList();
    _keywordRows[key] = rows;
    return rows;
  }

  Future<List<String>> _keywords(int id, {required bool isTv}) async => [
        for (final keyword in await _keywordEntries(id, isTv: isTv))
          '${keyword['name'] ?? ''}',
      ];

  /// The title's keywords as id + name, in TMDb's order. Shares the one
  /// keywords request with the content check and the cross-kind row.
  Future<List<Keyword>> keywordList(int id, {required bool isTv}) async {
    final rows = await _keywordEntries(id, isTv: isTv);
    return [
      for (final row in rows)
        if (Keyword.fromJson(row).isValid) Keyword.fromJson(row),
    ];
  }

  /// The keyword ids for a title, most useful first as TMDb orders them.
  Future<List<int>> keywordIds(int id, {required bool isTv}) async => [
        for (final keyword in await _keywordEntries(id, isTv: isTv))
          if ((keyword['id'] as num?) != null) (keyword['id'] as num).toInt(),
      ];

  /// Drops the titles the filter hides, keeping the order of the rest. Does
  /// nothing while the filter is off.
  Future<List<Movie>> filter(List<Movie> movies) async {
    if (!SensitiveContentService().isEnabled) return movies;
    if (movies.isEmpty) return movies;

    final checks = await Future.wait(movies.map((movie) async {
      if (movie.adult) return true;
      return isSensitive(movie.id);
    }));
    return [
      for (var i = 0; i < movies.length; i++)
        if (!checks[i]) movies[i],
    ];
  }
}
