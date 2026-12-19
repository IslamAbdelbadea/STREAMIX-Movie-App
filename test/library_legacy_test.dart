import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/data/models/movie.dart';

/// One film exactly as the version before the rebuild saved it: the artwork is
/// a full URL, the overview is called `summary`, the rating is called `rating`,
/// the year is a plain number and the genres are names.
Map<String, dynamic> oldRecord(int id, String title, {String poster = ''}) => {
      'id': id,
      'url': 'https://yts.mx/movies/$title',
      'imdbCode': '',
      'title': title,
      'titleEnglish': title,
      'titleLong': title,
      'slug': title,
      'year': 1999,
      'rating': 8.7,
      'runtime': 136,
      'genres': ['Action', 'Sci-Fi'],
      'summary': 'A summary the old app wrote.',
      'descriptionFull': 'A summary the old app wrote.',
      'synopsis': 'A summary the old app wrote.',
      'ytTrailerCode': '',
      'language': 'en',
      'mpaRating': 'R',
      'backgroundImage': 'https://image.tmdb.org/t/p/original/back$id.jpg',
      'backgroundImageOriginal': 'https://image.tmdb.org/t/p/original/back$id.jpg',
      'smallCoverImage': 'https://image.tmdb.org/t/p/w200/$poster$id.jpg',
      'mediumCoverImage': 'https://image.tmdb.org/t/p/w342/$poster$id.jpg',
      'largeCoverImage': 'https://image.tmdb.org/t/p/w500/$poster$id.jpg',
      'state': '',
      'dateUploaded': '',
      'dateUploadedUnix': 0,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LibraryRepository.instance.reset();
    SharedPreferences.setMockInitialValues({});
  });

  group('a film saved before the rebuild still reads', () {
    test('the old names are understood', () {
      final movie = Movie.fromStoredJson(oldRecord(550, 'Fight Club'));

      expect(movie.id, 550);
      expect(movie.title, 'Fight Club');
      expect(movie.overview, 'A summary the old app wrote.');
      expect(movie.voteAverage, 8.7);
      expect(movie.year, 1999);
      expect(movie.runtime, 136);
      expect(movie.genreIds, [28, 878]);
    });

    test('the artwork keeps its full URL', () {
      final movie = Movie.fromStoredJson(oldRecord(550, 'Fight Club'));

      expect(movie.posterPath, isNull);
      expect(movie.posterUrl(), 'https://image.tmdb.org/t/p/w500/550.jpg');
      expect(movie.backdropUrl(), 'https://image.tmdb.org/t/p/original/back550.jpg');
    });

    test('a record written today still reads the same way', () {
      const today = Movie(
        id: 550,
        title: 'Fight Club',
        posterPath: '/poster.jpg',
        backdropPath: '/back.jpg',
        releaseDate: '1999-10-15',
        voteAverage: 8.4,
        genreIds: [18],
      );

      final back = Movie.fromStoredJson(jsonDecode(jsonEncode(today.toJson())) as Map<String, dynamic>);

      expect(back.id, 550);
      expect(back.title, 'Fight Club');
      expect(back.releaseDate, '1999-10-15');
      expect(back.posterUrl(), contains('/w500/poster.jpg'));
      expect(back.genreIds, [18]);
    });
  });

  group('an account saved before the rebuild', () {
    test('draws the films the phone already holds', () async {
      final library = LibraryRepository.instance;
      SharedPreferences.setMockInitialValues({
        'watchlist': ['550'],
        'favorites': ['680'],
        'movie_json_550': jsonEncode(oldRecord(550, 'Fight Club')),
        'movie_json_680': jsonEncode(oldRecord(680, 'Pulp Fiction')),
      });

      await library.load();

      expect(library.watchlistCount, 1);
      expect(library.watchlist.single.title, 'Fight Club');
      expect(library.watchlist.single.posterUrl(), isNotNull);
      expect(library.favorites.single.title, 'Pulp Fiction');
      expect(library.favorites.single.posterUrl(), isNotNull);
    });

    test('draws the films the account kept in one map on the document', () async {
      final library = LibraryRepository.instance;
      // The ids arrived from the cloud; the films live in `movieData`, so the
      // lists showed a count and nothing to look at.
      SharedPreferences.setMockInitialValues({
        'watchlist': ['550', '680'],
      });
      await library.load();
      expect(library.watchlistCount, 2);
      expect(library.watchlist, isEmpty);

      final adopted = await library.adoptStoredRecords({
        '550': oldRecord(550, 'Fight Club'),
        '680': oldRecord(680, 'Pulp Fiction'),
      });

      expect(adopted, 2);
      expect(library.watchlistCount, 2);
      expect(library.watchlist.map((m) => m.title), ['Fight Club', 'Pulp Fiction']);
      expect(library.watchlist.every((m) => m.posterUrl() != null), isTrue);
    });

    test('a thinner cloud record never replaces a fuller saved one', () async {
      final library = LibraryRepository.instance;
      final full = Movie.fromStoredJson({
        'id': 550,
        'title': 'Fight Club',
        'overview': 'The full overview.',
        'poster_path': '/poster.jpg',
        'release_date': '1999-10-15',
        'vote_average': 8.4,
      });
      SharedPreferences.setMockInitialValues({
        'watchlist': ['550'],
        'movie_json_550': jsonEncode(full.toJson()),
      });

      await library.load();
      final before = library.watchlist.single.posterUrl();

      await library.adoptStoredRecords({'550': {'id': 550, 'title': 'Fight Club'}});

      expect(library.watchlist.single.posterUrl(), before);
      expect(library.watchlist.single.overview, 'The full overview.');
      expect(LibraryRepository.isFullerRecord(full, const Movie(id: 550, title: 'Fight Club')), isTrue);
      expect(LibraryRepository.isFullerRecord(const Movie(id: 550, title: 'Fight Club'), full), isFalse);
    });

    test('a fetch that cannot run leaves the saved lists alone', () async {
      final library = LibraryRepository.instance;
      SharedPreferences.setMockInitialValues({
        'watchlist': ['550'],
        'history': ['680'],
        'movie_json_550': jsonEncode(oldRecord(550, 'Fight Club')),
        'movie_json_680': jsonEncode(oldRecord(680, 'Pulp Fiction')),
      });

      await library.load();
      // Firebase is not running in a test: the sync must give up quietly.
      await library.syncFromCloud();

      expect(library.watchlistCount, 1);
      expect(library.historyCount, 1);
      expect(library.watchlist.single.title, 'Fight Club');
      expect(library.history.single.title, 'Pulp Fiction');
    });
  });
}
