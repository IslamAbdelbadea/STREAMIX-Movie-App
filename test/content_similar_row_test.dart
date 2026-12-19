import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/recommender/content_recommender.dart';

/// The details page asks "what is like this film", which is what the content
/// index answers, rather than "what did people who liked this also like".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ContentRecommender index;

  setUpAll(() {
    index = ContentRecommender.fromJsonStrings(
      File(ContentRecommender.moviesAsset).readAsStringSync(),
      File(ContentRecommender.similarityAsset).readAsStringSync(),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SimilarRowCache.instance.resetForTesting();
    await SimilarRowCache.instance.load();
  });

  test('a film in the index gets neighbours that are not itself', () {
    final ids = index.neighboursOf(862, k: 12);
    expect(ids, hasLength(12));
    expect(ids, isNot(contains(862)));
    expect(ids.toSet(), hasLength(ids.length), reason: 'no duplicates in a row');
  });

  test('a film after the index cutoff has no neighbours, so the page falls back', () {
    // Avengers: Doomsday is newer than the index; the row must come from the
    // re-ranked TMDb list instead of going blank.
    expect(index.neighboursOf(1003596), isEmpty);
  });

  test('the collection row is excluded', () {
    final first = index.neighboursOf(862, k: 12).first;
    final ids = index.neighboursOf(862, k: 12, exclude: {first});
    expect(ids, isNot(contains(first)));
  });

  test('a computed row is cached and read back', () async {
    final ids = index.neighboursOf(862, k: 12);
    await SimilarRowCache.instance.remember(862, ids);

    // A fresh session, same phone.
    SimilarRowCache.instance.resetForTesting();
    await SimilarRowCache.instance.load();

    expect(await SimilarRowCache.instance.read(862), ids);
    expect(await SimilarRowCache.instance.read(999999), isNull);
  });
}
