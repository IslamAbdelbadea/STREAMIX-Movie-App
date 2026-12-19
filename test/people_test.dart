import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/person_repository.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/person/person_screen.dart';
import 'package:streamix/features/search/search_tab.dart';

const _keanu = Person(
  id: 6384,
  name: 'Keanu Reeves',
  biography: 'A Canadian actor.',
  knownFor: 'Acting',
  knownForTitles: 'The Matrix, John Wick',
  birthday: '1964-09-02',
  placeOfBirth: 'Beirut, Lebanon',
);

const _film = Movie(
  id: 603,
  title: 'The Matrix',
  overview: 'A hacker learns the truth about his reality.',
  releaseDate: '1999-03-31',
  voteAverage: 8.2,
  voteCount: 24000,
  runtime: 136,
  genreIds: [28, 878],
);

class _FakePerson extends PersonRepository {
  int creditLoads = 0;

  @override
  Future<Person> person(int id) async => _keanu;

  @override
  Future<PersonCredits> credits(int id) async {
    creditLoads++;
    return const PersonCredits(
      person: _keanu,
      acting: [
        Credit(id: 603, type: MediaType.movie, title: 'The Matrix', character: 'Neo', year: '1999'),
        Credit(id: 245891, type: MediaType.movie, title: 'John Wick', character: 'John Wick', year: '2014'),
      ],
      crew: [
        Credit(id: 245891, type: MediaType.movie, title: 'John Wick', job: 'Producer', year: '2014'),
      ],
    );
  }
}

class _FakeSearch extends SearchRepository {
  final List<String> peopleQueries = [];

  @override
  Future<PagedPeople> people(String query, {int page = 1}) async {
    peopleQueries.add(query);
    if (query.toLowerCase().contains('nobody')) {
      return const PagedPeople.empty();
    }
    return const PagedPeople(people: [_keanu], page: 1, totalPages: 1);
  }

  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async => PagedMedia(
        items: const [MediaItem(type: MediaType.movie, id: 603, title: 'The Matrix')],
        page: 1,
        totalPages: 1,
      );
}

class _FakeMovies extends MovieRepository {
  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);

  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async =>
      WatchProviders.empty(region);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePerson person;
  late _FakeSearch search;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    person = _FakePerson();
    search = _FakeSearch();
    Services.usePerson(person);
    Services.useSearch(search);
    Services.useMovie(_FakeMovies());
    await RatingRepository.instance.load();
    await SearchHistoryRepository.instance.load();
  });

  tearDown(Services.reset);

  Future<void> openPerson(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: PersonScreen(personId: 6384, personName: 'Keanu Reeves')),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the person page shows the person and their filmography', (tester) async {
    await openPerson(tester);

    expect(person.creditLoads, 1);
    expect(find.text('Keanu Reeves'), findsWidgets);
    expect(find.textContaining('Beirut'), findsOneWidget);
    expect(find.text('The Matrix'), findsOneWidget);
    // The character he plays in it is also called John Wick, and the poster
    // tile now shows both the title and the role.
    expect(find.text('John Wick'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the crew tab shows what the person worked on', (tester) async {
    await openPerson(tester);

    await tester.tap(find.textContaining('Behind the camera'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Producer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a credit opens the title', (tester) async {
    await openPerson(tester);

    await tester.tap(find.text('The Matrix'));
    await tester.pumpAndSettle();

    expect(find.text('The Matrix'), findsWidgets);
    expect(find.byType(Scaffold), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the search field finds people and a person opens their page', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: SearchTab()));
    await tester.pumpAndSettle();

    // The category tabs appear once there is something to search for.
    await tester.enterText(find.byType(TextField), 'keanu');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();

    expect(search.peopleQueries, contains('keanu'));
    expect(find.text('Keanu Reeves'), findsOneWidget);
    expect(find.textContaining('The Matrix'), findsOneWidget);

    await tester.tap(find.text('Keanu Reeves'));
    await tester.pumpAndSettle();

    expect(find.byType(PersonScreen), findsOneWidget);
    expect(find.text('The Matrix'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a people search with no matches says so', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: SearchTab()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nobody at all');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();

    expect(find.text('Keanu Reeves'), findsNothing);
    expect(find.text('No results found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
