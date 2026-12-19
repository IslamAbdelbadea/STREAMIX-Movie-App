import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/recommender/content_recommender.dart';

/// The shipped content index, read off disk so the test exercises the real
/// table rather than a hand-made one.
void main() {
  late ContentRecommender model;

  setUpAll(() {
    model = ContentRecommender.fromJsonStrings(
      File(ContentRecommender.moviesAsset).readAsStringSync(),
      File(ContentRecommender.similarityAsset).readAsStringSync(),
    );
  });

  test('loads the shipped index', () {
    expect(model.length, greaterThan(4000));
    expect(model.contains(862), isTrue, reason: 'Toy Story must be in the index');
  });

  test('picks films near the ones that were liked', () {
    final picks = model.similar(const {862: 5, 863: 4, 10193: 4}, k: 12);

    expect(picks, hasLength(12));
    expect(picks.every((p) => p.tmdbId > 0), isTrue);
    // Strongest first, and every pick names the rated film that carried it.
    for (var i = 1; i < picks.length; i++) {
      expect(picks[i - 1].score, greaterThanOrEqualTo(picks[i].score));
    }
    expect(picks.every((p) => p.anchorTmdbId != 0), isTrue);
  });

  test('never recommends a film the person rated', () {
    const ratings = {862: 5, 863: 4, 10193: 4};
    final picks = model.similar(ratings, k: 40);
    expect(picks.where((p) => ratings.containsKey(p.tmdbId)), isEmpty);
  });

  test('a low rating pulls nothing, and nothing liked means no row', () {
    expect(model.similar(const {862: 1, 863: 2, 10193: 1}, k: 12), isEmpty);
    expect(model.similar(const {}, k: 12), isEmpty);
  });

  test('one five-star film alone still produces a row', () {
    final picks = model.similar(const {862: 5}, k: 12);
    expect(picks, isNotEmpty);
    expect(picks.first.anchorTmdbId, 862);
  });
}
