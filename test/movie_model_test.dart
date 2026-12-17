import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';

void main() {
  group('Movie.fromJson', () {
    test('reads a normal TMDb list item', () {
      final movie = Movie.fromJson({
        'id': 603,
        'title': 'The Matrix',
        'overview': 'A hacker learns the truth.',
        'poster_path': '/abc.jpg',
        'backdrop_path': '/def.jpg',
        'release_date': '1999-03-31',
        'vote_average': 8.2,
        'vote_count': 24000,
        'genre_ids': [28, 878],
        'original_language': 'en',
        'popularity': 120.5,
      });

      expect(movie.id, 603);
      expect(movie.title, 'The Matrix');
      expect(movie.year, 1999);
      expect(movie.ratingLabel, '8.2');
      expect(movie.hasPoster, isTrue);
      expect(movie.posterUrl(), 'https://image.tmdb.org/t/p/w500/abc.jpg');
      expect(movie.genreIds, [28, 878]);
    });

    test('survives missing and empty fields without inventing a year', () {
      final movie = Movie.fromJson({
        'id': 1,
        'title': 'Unknown',
        'poster_path': null,
        'release_date': '',
        'vote_average': null,
      });

      expect(movie.year, isNull);
      expect(movie.hasPoster, isFalse);
      expect(movie.posterUrl(), isNull);
      expect(movie.ratingLabel, '—');
      expect(movie.runtimeLabel, isNull);
    });

    test('formats long runtimes as hours and minutes', () {
      const movie = Movie(id: 1, title: 'X', runtime: 135);
      expect(movie.runtimeLabel, '2h 15m');
      const short = Movie(id: 2, title: 'Y', runtime: 45);
      expect(short.runtimeLabel, '45m');
    });

    test('round trips through toJson', () {
      const original = Movie(id: 5, title: 'Heat', releaseDate: '1995-12-15');
      final copy = Movie.fromJson(original.toJson());
      expect(copy.id, original.id);
      expect(copy.title, original.title);
      expect(copy.year, 1995);
    });
  });

  group('PagedMovies', () {
    test('drops results without an id and reports paging', () {
      final page = PagedMovies.fromJson({
        'page': 2,
        'total_pages': 5,
        'total_results': 100,
        'results': [
          {'id': 10, 'title': 'A'},
          {'title': 'no id'},
          {'id': 11, 'title': 'B'},
        ],
      });

      expect(page.movies.map((m) => m.id), [10, 11]);
      expect(page.hasMore, isTrue);
      expect(page.totalResults, 100);
    });

    test('the last page reports no more results', () {
      final page = PagedMovies.fromJson({'page': 5, 'total_pages': 5, 'results': []});
      expect(page.hasMore, isFalse);
    });
  });
}
