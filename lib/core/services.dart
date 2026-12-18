import '../data/tmdb/movie_repository.dart';
import '../data/tmdb/person_repository.dart';
import '../data/tmdb/search_repository.dart';

/// The repositories the screens use.
///
/// One place to swap them, which is what lets a test drive the real screens
/// against a fake backend instead of the network.
class Services {
  Services._();

  static MovieRepository movie = MovieRepository();
  static SearchRepository search = SearchRepository();
  static PersonRepository person = PersonRepository();

  static void useMovie(MovieRepository repository) => movie = repository;

  static void useSearch(SearchRepository repository) => search = repository;

  static void usePerson(PersonRepository repository) => person = repository;

  static void reset() {
    movie = MovieRepository();
    search = SearchRepository();
    person = PersonRepository();
  }
}
