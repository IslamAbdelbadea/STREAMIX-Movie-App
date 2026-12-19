import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One film the content model picked, together with the rated film that
/// carried it there.
class ContentPick {
  const ContentPick({
    required this.tmdbId,
    required this.score,
    required this.anchorTmdbId,
    required this.anchorTitle,
  });

  final int tmdbId;
  final double score;

  /// The film the person rated that contributed most to this pick.
  final int anchorTmdbId;
  final String anchorTitle;
}

/// The second recommender: films that sit close to the ones the person rated
/// well, by what they are about rather than by what other people rated.
///
/// The shipped index is a TF-IDF table over each film's genres, keywords, cast,
/// crew and overview, with the twenty nearest neighbours per film. Nothing here
/// talks to the network and nothing is trained on the device: the table is read
/// once and the rated films' neighbourhoods are pooled.
///
/// The two files are `assets/model_ai/movie_data.json` (row order and TMDb ids)
/// and `assets/model_ai/similarity_data.json` (neighbours by row).
class ContentRecommender {
  ContentRecommender._(
    this._tmdbIds,
    this._titles,
    this._indexByTmdbId,
    this._neighbours,
    this._scores,
  );

  static const String moviesAsset = 'assets/model_ai/movie_data.json';
  static const String similarityAsset = 'assets/model_ai/similarity_data.json';

  /// How much one rating pulls its neighbours. A four-star film is a "liked"
  /// film; five stars pull hardest; three is a weak pull; one and two stars
  /// pull nothing, because a film someone rated badly says more about what to
  /// avoid than what to show.
  static const Map<int, double> weightByStars = {
    5: 2.0,
    4: 1.5,
    3: 0.5,
    2: 0.0,
    1: 0.0,
  };

  final Int32List _tmdbIds;
  final List<String> _titles;
  final Map<int, int> _indexByTmdbId;
  final List<Int32List?> _neighbours;
  final List<Float32List?> _scores;

  static ContentRecommender? _instance;
  static bool _unavailable = false;

  static ContentRecommender? get instance => _instance;

  int get length => _tmdbIds.length;

  bool contains(int tmdbId) => _indexByTmdbId.containsKey(tmdbId);

  /// Reads the two files once. A failure leaves the app without this row and
  /// is remembered, so a broken asset is not retried on every rating.
  static Future<ContentRecommender?> ensureLoaded() async {
    final existing = _instance;
    if (existing != null) return existing;
    if (_unavailable) return null;
    try {
      final payload = await Future.wait([
        rootBundle.loadString(moviesAsset),
        rootBundle.loadString(similarityAsset),
      ]);
      final built = await compute(buildContentRecommender, payload);
      _instance = built;
      return built;
    } catch (error) {
      _unavailable = true;
      debugPrint('Content model unavailable: $error');
      return null;
    }
  }

  /// The row for a set of ratings: the films that sit closest to the ones the
  /// person liked, best first, never a film they have already rated.
  List<ContentPick> similar(Map<int, int> ratings, {int k = 12}) {
    if (ratings.isEmpty || k <= 0) return const [];

    final totals = <int, double>{};
    final strongest = <int, double>{};
    final anchorIds = <int, int>{};

    for (final entry in ratings.entries) {
      final weight = weightByStars[entry.value] ?? 0;
      if (weight <= 0) continue;
      final row = _indexByTmdbId[entry.key];
      if (row == null) continue;
      final neighbours = _neighbours[row];
      final scores = _scores[row];
      if (neighbours == null || scores == null) continue;

      for (var i = 0; i < neighbours.length; i++) {
        final neighbour = neighbours[i];
        if (neighbour < 0 || neighbour >= _tmdbIds.length) continue;
        final tmdbId = _tmdbIds[neighbour];
        if (tmdbId <= 0) continue;
        // A film they rated is never recommended back to them.
        if (ratings.containsKey(tmdbId)) continue;
        final contribution = scores[i] * weight;
        if (contribution <= 0) continue;
        totals[tmdbId] = (totals[tmdbId] ?? 0) + contribution;
        if (contribution > (strongest[tmdbId] ?? 0)) {
          strongest[tmdbId] = contribution;
          anchorIds[tmdbId] = entry.key;
        }
      }
    }

    final ranked = totals.entries.toList()
      ..sort((a, b) {
        final byScore = b.value.compareTo(a.value);
        return byScore != 0 ? byScore : a.key.compareTo(b.key);
      });

    return [
      for (final pick in ranked.take(k))
        ContentPick(
          tmdbId: pick.key,
          score: pick.value,
          anchorTmdbId: anchorIds[pick.key] ?? 0,
          anchorTitle: _titleFor(anchorIds[pick.key]),
        ),
    ];
  }

  /// The films closest to one film by what it is about, best first. Used by the
  /// details page, where the question is "like this one", not "like what I
  /// rated". Empty when the index does not know the film, which is every film
  /// after the dataset's cutoff.
  List<int> neighboursOf(int tmdbId, {int k = 12, Set<int> exclude = const {}}) {
    final row = _indexByTmdbId[tmdbId];
    if (row == null || k <= 0) return const [];
    final neighbours = _neighbours[row];
    if (neighbours == null) return const [];
    final out = <int>[];
    for (var i = 0; i < neighbours.length && out.length < k; i++) {
      final candidate = _tmdbIds[neighbours[i]];
      if (candidate <= 0 || candidate == tmdbId) continue;
      if (exclude.contains(candidate)) continue;
      out.add(candidate);
    }
    return out;
  }

  String _titleFor(int? tmdbId) {
    if (tmdbId == null) return '';
    final row = _indexByTmdbId[tmdbId];
    if (row == null) return '';
    return _titles[row];
  }

  /// Built from the shipped files. Visible for tests, which read them off disk.
  @visibleForTesting
  static ContentRecommender fromJsonStrings(
    String movieJson,
    String similarityJson,
  ) =>
      buildContentRecommender([movieJson, similarityJson]);
}

/// Parses the two shipped files into the table this class reads. Top level so
/// it can run on a background isolate: the files are 6.6 MB of JSON and
/// decoding them on the UI isolate would drop frames.
ContentRecommender buildContentRecommender(List<String> payload) {
  final movies = (json.decode(payload[0]) as List).whereType<Map<String, dynamic>>().toList();
  final similarity = json.decode(payload[1]) as Map<String, dynamic>;

  final count = movies.length;
  final tmdbIds = Int32List(count);
  final titles = List<String>.filled(count, '');
  final indexByTmdbId = <int, int>{};
  for (var i = 0; i < count; i++) {
    final row = movies[i];
    final id = (row['movie_id'] as num?)?.toInt() ?? 0;
    tmdbIds[i] = id;
    titles[i] = '${row['title'] ?? ''}';
    if (id > 0) indexByTmdbId[id] = i;
  }

  final neighbours = List<Int32List?>.filled(count, null);
  final scores = List<Float32List?>.filled(count, null);
  for (var i = 0; i < count; i++) {
    final row = similarity['$i'];
    if (row is! Map) continue;
    final indices = (row['indices'] as List?) ?? const [];
    final values = (row['scores'] as List?) ?? const [];
    final length = indices.length < values.length ? indices.length : values.length;
    final rows = Int32List(length);
    final weights = Float32List(length);
    for (var j = 0; j < length; j++) {
      rows[j] = (indices[j] as num).toInt();
      weights[j] = (values[j] as num).toDouble();
    }
    neighbours[i] = rows;
    scores[i] = weights;
  }

  return ContentRecommender._(tmdbIds, titles, indexByTmdbId, neighbours, scores);
}

/// The similar row computed for one film, kept so a returning visitor does not
/// pay for the index parse again. Twelve ids per film, on the device: a server
/// cache would be a backend for a row that is deterministic and cheap.
class SimilarRowCache {
  SimilarRowCache._();

  static final SimilarRowCache instance = SimilarRowCache._();

  static const String _prefix = 'similar_row_';

  SharedPreferences? _prefs;
  final Map<int, List<int>> _rows = {};

  List<int>? rowFor(int tmdbId) => _rows[tmdbId];

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (error) {
      debugPrint('Similar row cache unavailable: $error');
    }
  }

  /// Reads a film's stored row. Kept out of [load] because there is one key per
  /// film and only the film being opened is worth reading.
  Future<List<int>?> read(int tmdbId) async {
    final cached = _rows[tmdbId];
    if (cached != null) return cached;
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$tmdbId');
      if (raw == null || raw.isEmpty) return null;
      final ids = raw.split(',').map(int.tryParse).whereType<int>().toList();
      if (ids.isEmpty) return null;
      _rows[tmdbId] = ids;
      return ids;
    } catch (error) {
      debugPrint('Stored similar row for $tmdbId could not be read: $error');
      return null;
    }
  }

  Future<void> remember(int tmdbId, List<int> ids) async {
    if (ids.isEmpty) return;
    _rows[tmdbId] = ids;
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setString('$_prefix$tmdbId', ids.join(','));
    } catch (error) {
      debugPrint('Similar row for $tmdbId could not be saved: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _prefs = null;
    _rows.clear();
  }
}
