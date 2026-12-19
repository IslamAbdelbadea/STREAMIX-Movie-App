import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/recommender/streamix_model.dart';

/// Produced by the reference Python implementation (`streamix_demo.py` in the
/// recommender bundle) over the same quantised factors. The user vector is the
/// exact quantity the fold-in must reproduce; the film list is compared as a
/// set because the reference sorts equal scores in its own order.
const List<double> _referenceUserVector = [
  0.06992, -0.78132, 0.32438, -0.33161, -0.20390, -0.09730, -0.26610, -0.21610,
  -0.36419, 0.25984, -0.31158, 0.25788, 0.09065, -0.30958, 0.76345, 0.97263,
  -0.20455, 0.67617, -1.31106, -0.44805, -0.72682, 0.36416, 0.09066, 1.05260,
  0.54122, -0.19407, 0.00281, -0.27771, 0.09029, -0.15646, -0.44725, 0.23616,
];

const List<int> _referenceTop12 = [278, 274, 680, 424, 329, 11, 197, 280, 629, 807, 275, 238];

void main() {
  late StreamixModel model;

  setUpAll(() {
    final bytes = File('assets/model/streamix_model.bin').readAsBytesSync();
    model = StreamixModel.fromBytes(bytes);
  });

  test('loads the shipped model', () {
    expect(model.length, greaterThan(80000));
    expect(model.nFactors, 32);
    expect(model.contains(862), isTrue, reason: 'Toy Story must be in the model');
  });

  test('fold-in reproduces the reference user vector', () {
    final vector = model.foldIn(const {862: 5, 13: 4, 603: 5, 157336: 4, 8844: 4});

    expect(vector, isNotNull);
    expect(vector, hasLength(32));
    for (var i = 0; i < 32; i++) {
      expect(
        vector![i],
        closeTo(_referenceUserVector[i], 0.002),
        reason: 'factor $i drifted from the Python fold-in',
      );
    }
  });

  test('recommends the same films as the reference implementation', () {
    final result = model.recommend(
      ratings: const {862: 5, 13: 4, 603: 5, 157336: 4, 8844: 4},
      k: 12,
    );

    expect(result, hasLength(12));
    final recommended = result.map((r) => r.tmdbId).toSet();
    final overlap = recommended.intersection(_referenceTop12.toSet()).length;
    expect(
      overlap,
      greaterThanOrEqualTo(9),
      reason: 'the top 12 should match the reference apart from near-ties: $recommended',
    );
    expect(result.first.tmdbId, _referenceTop12.first);
  });


  test('never recommends a film the person already rated', () {
    const ratings = {862: 5, 13: 4, 603: 5, 157336: 4, 8844: 4};
    final result = model.recommend(ratings: ratings, k: 12);
    for (final tmdbId in ratings.keys) {
      expect(result.any((r) => r.tmdbId == tmdbId), isFalse);
    }
  });

  test('explains a recommendation with a rated film', () {
    final result = model.recommend(
      ratings: const {862: 5, 13: 4, 603: 5},
      k: 5,
      titles: const {862: 'Toy Story', 13: 'Star Wars', 603: 'The Matrix'},
    );
    expect(result, isNotEmpty);
    expect(result.first.reason, isNotNull);
    expect(result.first.reason, startsWith('Because you liked'));
  });

  test('no ratings means no recommendations', () {
    expect(model.recommend(ratings: const {}, k: 5), isEmpty);
  });

  test('similarTo returns neighbours of a known film', () {
    final similar = model.similarTo(tmdbId: 862, k: 10);
    expect(similar, hasLength(10));
    expect(similar.any((r) => r.tmdbId == 862), isFalse);
  });

  test('a similar row never offers a film nobody has rated', () {
    final similar = model.similarTo(tmdbId: 862, k: 12);
    for (final row in similar) {
      expect(
        model.ratingsFor(row.tmdbId),
        greaterThanOrEqualTo(StreamixModel.minRatingsForSimilar),
        reason: '${row.tmdbId} is below the floor and would read as noise',
      );
    }
  });

  test('a similar row is recognisable, not just tag-adjacent', () {
    // Toy Story's neighbours should be films people know. Before the
    // prominence term this row was full of near-unvoted titles.
    final similar = model.similarTo(tmdbId: 862, k: 6);
    final counts = similar.map((r) => model.ratingsFor(r.tmdbId)).toList();
    final median = (counts..sort())[counts.length ~/ 2];
    expect(median, greaterThan(200),
        reason: 'the middle of the row should be a film with a real audience: $counts');
  });

  test('similarTo skips the ids it is told to skip', () {
    final similar = model.similarTo(tmdbId: 862, k: 12, exclude: const {863, 10193});
    expect(similar.any((r) => r.tmdbId == 863 || r.tmdbId == 10193), isFalse);
  });

  test('scoring stays fast enough for the main thread', () {
    final watch = Stopwatch()..start();
    model.recommend(ratings: const {862: 5, 13: 4, 603: 5}, k: 12);
    watch.stop();
    expect(watch.elapsedMilliseconds, lessThan(600));
  });
}
