import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// One recommendation, already mapped back to a TMDb movie.
class Recommendation {
  const Recommendation({
    required this.tmdbId,
    required this.movieId,
    required this.score,
    this.reason,
  });

  final int tmdbId;
  final int movieId;
  final double score;
  final String? reason;
}

/// The on-device recommender.
///
/// This is the trained matrix-factorisation model, shipped as quantised item
/// factors. A person's ratings are folded in with one regularised least-squares
/// solve, which is what gives them a user vector without training anything on
/// the device. Scoring never touches the network.
///
/// The model file is `assets/model/streamix_model.bin`, built from the
/// recommender's `item_factors_f16.npy` (84k items x 32 factors) with
/// MovieLens `links.csv` supplying the TMDb id for each row.
class StreamixModel {
  StreamixModel._({
    required this.movieIds,
    required this.tmdbIds,
    required this.ratingsCount,
    required this.factors,
    required this.nFactors,
    required this.factorScale,
    required this.gram,
  });

  static const String assetPath = 'assets/model/streamix_model.bin';
  static const String _magic = 'STREAMIX1';

  /// ALS parameters, from the model's own `model.json`.
  static const double alpha = 15.0;
  static const double regularisation = 0.1;
  static const double confidenceK = 10.0;

  final Int32List movieIds;
  final Int32List tmdbIds;
  final Int32List ratingsCount;
  final Int8List factors;
  final int nFactors;
  final double factorScale;

  /// `Y^T Y + reg * I`, computed once at load.
  final Float64List gram;

  int get length => movieIds.length;

  late final Map<int, int> _rowByTmdbId = {
    for (var i = 0; i < tmdbIds.length; i++) tmdbIds[i]: i,
  };

  static StreamixModel? _instance;

  static StreamixModel? get instance => _instance;

  static Future<StreamixModel> ensureLoaded() async {
    final existing = _instance;
    if (existing != null) return existing;
    final data = await rootBundle.load(assetPath);
    final model = StreamixModel.fromBytes(data.buffer.asUint8List());
    _instance = model;
    return model;
  }

  factory StreamixModel.fromBytes(Uint8List bytes) {
    final header = ByteData.sublistView(bytes, 0, 21);
    final magic = utf8.decode(bytes.sublist(0, 9));
    if (magic != _magic) {
      throw const FormatException('Not a Streamix model file.');
    }
    final nItems = header.getInt32(9, Endian.little);
    final nFactors = header.getInt32(13, Endian.little);
    final scale = header.getFloat32(17, Endian.little);

    const recordHeader = 12;
    final recordSize = recordHeader + nFactors;
    final expected = 21 + nItems * recordSize;
    if (bytes.lengthInBytes != expected) {
      throw FormatException(
        'Model file is ${bytes.lengthInBytes} bytes, expected $expected.',
      );
    }

    final movieIds = Int32List(nItems);
    final tmdbIds = Int32List(nItems);
    final ratingsCount = Int32List(nItems);
    final factors = Int8List(nItems * nFactors);
    final view = ByteData.sublistView(bytes);

    var offset = 21;
    for (var i = 0; i < nItems; i++) {
      movieIds[i] = view.getInt32(offset, Endian.little);
      tmdbIds[i] = view.getInt32(offset + 4, Endian.little);
      ratingsCount[i] = view.getInt32(offset + 8, Endian.little);
      factors.setRange(
        i * nFactors,
        (i + 1) * nFactors,
        bytes,
        offset + recordHeader,
      );
      offset += recordSize;
    }

    // Y^T Y + reg * I, over the dequantised factors.
    final gram = Float64List(nFactors * nFactors);
    for (var i = 0; i < nItems; i++) {
      final base = i * nFactors;
      for (var a = 0; a < nFactors; a++) {
        final va = factors[base + a] * scale;
        for (var b = a; b < nFactors; b++) {
          gram[a * nFactors + b] += va * factors[base + b] * scale;
        }
      }
    }
    for (var a = 0; a < nFactors; a++) {
      for (var b = a; b < nFactors; b++) {
        gram[b * nFactors + a] = gram[a * nFactors + b];
      }
      gram[a * nFactors + a] += regularisation;
    }

    return StreamixModel._(
      movieIds: movieIds,
      tmdbIds: tmdbIds,
      ratingsCount: ratingsCount,
      factors: factors,
      nFactors: nFactors,
      factorScale: scale,
      gram: gram,
    );
  }

  bool contains(int tmdbId) => _rowByTmdbId.containsKey(tmdbId);

  /// How many ratings the model holds for a film, 0 when it does not know it.
  int ratingsFor(int tmdbId) {
    final row = _rowByTmdbId[tmdbId];
    return row == null ? 0 : ratingsCount[row];
  }

  int? rowForTmdbId(int tmdbId) => _rowByTmdbId[tmdbId];

  double confidenceFor(int row) => ratingsCount[row] / (ratingsCount[row] + confidenceK);

  /// Folds a rating history into a user vector.
  ///
  /// `ratings` maps a TMDb id to 1..5. Ids the model has never seen are skipped.
  /// Returns null when nothing overlaps.
  Float64List? foldIn(Map<int, int> ratings) {
    final rows = <int>[];
    final weights = <double>[];
    ratings.forEach((tmdbId, stars) {
      final row = _rowByTmdbId[tmdbId];
      if (row == null) return;
      rows.add(row);
      weights.add(stars.toDouble());
    });
    if (rows.isEmpty) return null;

    final k = nFactors;
    final a = Float64List.fromList(gram);
    final b = Float64List(k);

    for (var n = 0; n < rows.length; n++) {
      final base = rows[n] * k;
      final cu = 1.0 + alpha * weights[n];
      final scale = factorScale;
      for (var i = 0; i < k; i++) {
        final yi = factors[base + i] * scale;
        b[i] += cu * yi;
        final delta = (cu - 1.0) * yi;
        if (delta == 0) continue;
        for (var j = i; j < k; j++) {
          a[i * k + j] += delta * factors[base + j] * scale;
        }
      }
    }
    // Mirror the upper triangle we built.
    for (var i = 0; i < k; i++) {
      for (var j = i + 1; j < k; j++) {
        a[j * k + i] = a[i * k + j];
      }
    }

    return _solveSymmetric(a, b, k);
  }

  /// Scores every item against a user vector and returns the top [k].
  ///
  /// Ranking mirrors the model's blend: the collaborative score decides, and
  /// each item's confidence in its own factors scales it, so a film with a
  /// handful of ratings does not outrank a well-supported one.
  List<Recommendation> recommend({
    required Map<int, int> ratings,
    int k = 12,
    Map<int, String> titles = const {},
  }) {
    final userVector = foldIn(ratings);
    if (userVector == null) return const [];

    final scores = _scoreAll(userVector);
    final order = _rankedIndices(scores);

    final seenRows = <int>{
      for (final tmdbId in ratings.keys)
        if (_rowByTmdbId[tmdbId] != null) _rowByTmdbId[tmdbId]!,
    };

    final ranked = List<double>.filled(length, 0);
    for (var rank = 0; rank < order.length; rank++) {
      ranked[order[rank]] = 1.0 - rank / (length - 1);
    }

    final blended = Float64List(length);
    for (var i = 0; i < length; i++) {
      blended[i] = seenRows.contains(i) ? -1e9 : confidenceFor(i) * ranked[i];
    }

    final top = _topIndices(blended, k);
    return top.map((row) {
      return Recommendation(
        tmdbId: tmdbIds[row],
        movieId: movieIds[row],
        score: scores[row],
        reason: _reasonFor(row, ratings, titles),
      );
    }).toList();
  }

  /// The nearest films to one movie, by the learned factors.
  /// Films with fewer ratings than this never appear in a similar row. The
  /// factors of a film with a handful of ratings are mostly noise, and a title
  /// that happens to point the same way as a blockbuster reads as a mistake to
  /// anyone who knows the catalogue.
  static const int minRatingsForSimilar = 50;

  /// How much the row leans on how well known a film is, on top of how close it
  /// is. Pure similarity put an obscure 1987 martial-arts film next to a Marvel
  /// film because they share "superhero" and "based on comic"; a third of the
  /// weight on how many people have rated a film is enough to keep the row
  /// recognisable without turning it into a popularity chart.
  static const double similarProminenceWeight = 0.2;

  late final double _maxLogRatings = () {
    var max = 0;
    for (var i = 0; i < ratingsCount.length; i++) {
      if (ratingsCount[i] > max) max = ratingsCount[i];
    }
    return math.log(1 + max);
  }();

  /// How well known one item is, 0 to 1 on a log scale.
  double _prominence(int row) {
    if (_maxLogRatings <= 0) return 0;
    return math.log(1 + ratingsCount[row]) / _maxLogRatings;
  }

  List<Recommendation> similarTo({
    required int tmdbId,
    int k = 12,
    Set<int> exclude = const {},
    bool sameKindOnly = true,
  }) {
    final row = _rowByTmdbId[tmdbId];
    if (row == null) return const [];

    final k32 = nFactors;
    final base = row * k32;
    final scores = Float64List(length);
    final selfNorm = _normAt(base);
    final weight = similarProminenceWeight;
    for (var i = 0; i < length; i++) {
      if (i == row || ratingsCount[i] < minRatingsForSimilar) {
        scores[i] = -1e9;
        continue;
      }
      final other = i * k32;
      var dot = 0.0;
      for (var j = 0; j < k32; j++) {
        dot += factors[base + j] * factors[other + j];
      }
      final norm = selfNorm * _normAt(other);
      final similarity = norm == 0 ? 0.0 : dot / norm;
      scores[i] = similarity * ((1 - weight) + weight * _prominence(i));
    }

    final top = _topIndices(scores, k + exclude.length);
    final out = <Recommendation>[];
    for (final i in top) {
      if (exclude.contains(tmdbIds[i])) continue;
      out.add(Recommendation(
        tmdbId: tmdbIds[i],
        movieId: movieIds[i],
        score: scores[i],
      ));
      if (out.length == k) break;
    }
    return out;
  }

  Float64List _scoreAll(Float64List userVector) {
    final k = nFactors;
    final scores = Float64List(length);
    for (var i = 0; i < length; i++) {
      final base = i * k;
      var sum = 0.0;
      for (var j = 0; j < k; j++) {
        sum += factors[base + j] * userVector[j];
      }
      scores[i] = sum * factorScale;
    }
    return scores;
  }

  List<int> _rankedIndices(Float64List scores) {
    final order = List<int>.generate(length, (i) => i);
    order.sort((a, b) => scores[b].compareTo(scores[a]));
    return order;
  }

  List<int> _topIndices(Float64List scores, int k) {
    final order = _rankedIndices(scores);
    return order.take(k.clamp(0, length)).toList();
  }

  double _normAt(int base) {
    var sum = 0.0;
    for (var j = 0; j < nFactors; j++) {
      final v = factors[base + j].toDouble();
      sum += v * v;
    }
    return sum == 0 ? 0 : _sqrt(sum);
  }

  /// Which rated film pulled this recommendation up the most. The score is a
  /// sum over the rated films, so this is a real attribution rather than a guess.
  String? _reasonFor(int row, Map<int, int> ratings, Map<int, String> titles) {
    if (ratings.isEmpty) return null;
    final k = nFactors;
    final base = row * k;
    int? bestTmdbId;
    var best = double.negativeInfinity;

    ratings.forEach((tmdbId, stars) {
      final ratedRow = _rowByTmdbId[tmdbId];
      if (ratedRow == null) return;
      final other = ratedRow * k;
      var dot = 0.0;
      for (var j = 0; j < k; j++) {
        dot += factors[base + j] * factors[other + j];
      }
      final contribution = (1.0 + alpha * stars) * dot;
      if (contribution > best) {
        best = contribution;
        bestTmdbId = tmdbId;
      }
    });

    if (bestTmdbId == null) return null;
    final title = titles[bestTmdbId];
    if (title == null || title.isEmpty) return null;
    return 'Because you liked $title';
  }

  static double _sqrt(double value) {
    if (value <= 0) return 0;
    var x = value;
    var guess = value / 2;
    for (var i = 0; i < 24; i++) {
      guess = 0.5 * (guess + x / guess);
    }
    return guess;
  }

  /// Cholesky solve for a symmetric positive-definite system.
  static Float64List _solveSymmetric(Float64List a, Float64List b, int n) {
    final l = Float64List(n * n);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j <= i; j++) {
        var sum = a[i * n + j];
        for (var p = 0; p < j; p++) {
          sum -= l[i * n + p] * l[j * n + p];
        }
        if (i == j) {
          l[i * n + i] = sum <= 0 ? 1e-9 : _sqrt(sum);
        } else {
          l[i * n + j] = sum / l[j * n + j];
        }
      }
    }
    final y = Float64List(n);
    for (var i = 0; i < n; i++) {
      var sum = b[i];
      for (var p = 0; p < i; p++) {
        sum -= l[i * n + p] * y[p];
      }
      y[i] = sum / l[i * n + i];
    }
    final x = Float64List(n);
    for (var i = n - 1; i >= 0; i--) {
      var sum = y[i];
      for (var p = i + 1; p < n; p++) {
        sum -= l[p * n + i] * x[p];
      }
      x[i] = sum / l[i * n + i];
    }
    return x;
  }
}
