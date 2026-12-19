import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';

/// TMDb's similar list, ordered by a relevance score with no floor. On a Marvel
/// page that put a 1987 martial-arts film next to a blockbuster because they
/// share two tags, which is what a person sees and judges the app by.
void main() {
  test('a title nobody has voted on cannot appear', () {
    final kept = MovieRepository.tidySimilar(const [
      Movie(id: 1, title: 'Obscure', voteCount: 3, voteAverage: 8.9),
      Movie(id: 2, title: 'Known', voteCount: 5000, voteAverage: 7.1),
    ]);

    expect(kept.map((m) => m.id), [2]);
  });

  test('a well-liked, well-known film comes before a marginal one', () {
    final kept = MovieRepository.tidySimilar(const [
      Movie(id: 1, title: 'Faint praise', voteCount: 80, voteAverage: 4.2),
      Movie(id: 2, title: 'Loved', voteCount: 9000, voteAverage: 8.0),
      Movie(id: 3, title: 'Middling', voteCount: 2000, voteAverage: 6.0),
    ]);

    expect(kept.map((m) => m.id), [2, 3, 1]);
  });

  test('the row is capped', () {
    final many = [
      for (var i = 1; i <= 20; i++)
        Movie(id: i, title: 'Film $i', voteCount: 1000 + i, voteAverage: 7),
    ];
    expect(MovieRepository.tidySimilar(many), hasLength(12));
  });

  test('a film with no rating at all is dropped', () {
    final kept = MovieRepository.tidySimilar(const [
      Movie(id: 1, title: 'Unrated', voteCount: 4000),
    ]);
    expect(kept, isEmpty);
  });
}
