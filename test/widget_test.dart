// Unit tests for the parts of the recommender that do not touch the network
// or Firebase: intent detection and tag-overlap scoring.

import 'package:flutter_test/flutter_test.dart';
import 'package:movies/chatbot/intent_detector.dart';
import 'package:movies/chatbot/recommendation_engine.dart';
import 'package:movies/models/movie_model.dart';

void main() {
  group('IntentDetector.detectIntent', () {
    test('treats "movies like X" as a similar-movie request', () {
      expect(
        IntentDetector.detectIntent('movies like Inception'),
        'similar_movie',
      );
    });

    test('treats "recommend an action movie" as a genre request', () {
      expect(
        IntentDetector.detectIntent('recommend an action movie'),
        'genre_recommend',
      );
    });
  });

  group('RecommendationEngine.recommendSimilar', () {
    final movies = [
      Movie(id: 1, title: 'Inception', tags: 'dream heist thriller scifi'),
      Movie(id: 2, title: 'Dream Heist', tags: 'dream heist thriller'),
      Movie(id: 3, title: 'Picnic Romance', tags: 'love romance picnic'),
    ];

    test('ranks the closest tag overlap first', () {
      final results =
          RecommendationEngine.recommendSimilar(movies, 'Inception');
      expect(results, isNotEmpty);
      expect(results.first.id, 2);
    });

    test('leaves out the base movie and movies with no overlap', () {
      final results =
          RecommendationEngine.recommendSimilar(movies, 'Inception');
      expect(results.any((m) => m.id == 1), isFalse);
      expect(results.any((m) => m.id == 3), isFalse);
    });
  });
}
