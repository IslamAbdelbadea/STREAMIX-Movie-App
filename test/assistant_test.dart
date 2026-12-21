import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/assistant/assistant_engine.dart';
import 'package:streamix/features/assistant/assistant_intent.dart';

/// The assistant is a parser over TMDb, so the two things worth pinning are
/// what it reads out of a sentence and what it does with what it read.
class _FakeCatalog extends MovieRepository {
  _FakeCatalog({this.results = const [], this.searchHits = const []});

  final List<Movie> results;
  final List<Movie> searchHits;

  Map<String, Object?>? lastDiscover;
  int? lastSimilar;

  static const int hidden = 603;

  @override
  Future<PagedMovies> discover({
    int? genreId,
    String sortBy = 'popularity.desc',
    int? minVotes,
    int? yearFrom,
    int? yearTo,
    int? maxRuntime,
    int page = 1,
  }) async {
    lastDiscover = {
      'genreId': genreId,
      'sortBy': sortBy,
      'yearFrom': yearFrom,
      'yearTo': yearTo,
      'maxRuntime': maxRuntime,
    };
    return PagedMovies(
      movies: results,
      page: 1,
      totalPages: 1,
      totalResults: results.length,
    );
  }

  @override
  Future<PagedMovies> search(String query, {int page = 1}) async => PagedMovies(
        movies: searchHits,
        page: 1,
        totalPages: 1,
        totalResults: searchHits.length,
      );

  @override
  Future<PagedMovies> similar(int movieId, {int page = 1}) async {
    lastSimilar = movieId;
    return PagedMovies(
      movies: results,
      page: 1,
      totalPages: 1,
      totalResults: results.length,
    );
  }

  @override
  Future<List<Movie>> filterSensitive(List<Movie> movies) async =>
      [for (final m in movies) if (m.id != hidden) m];
}

Movie _film(int id, String title) =>
    Movie(id: id, title: title, voteCount: 4000, voteAverage: 7.8);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    LocalizationService().setLocale(const Locale('en'));
  });
  tearDown(() => LocalizationService().setLocale(const Locale('en')));

  group('what it reads', () {
    test('a genre in English and in Arabic', () {
      expect(parseAssistantIntent('something funny tonight').genres, {35});
      expect(parseAssistantIntent('عايز حاجة مضحكة').genres, {35});
    });

    test('a decade, written either way', () {
      final english = parseAssistantIntent('action movies from the 90s');
      expect(english.yearFrom, 1990);
      expect(english.yearTo, 1999);
      expect(english.genres, {28});

      final arabic = parseAssistantIntent('أكشن من التسعينات');
      expect(arabic.yearFrom, 1990);
      expect(arabic.yearTo, 1999);
    });

    test('a year on its own, and after or before one', () {
      expect(parseAssistantIntent('a film from 2014').yearFrom, 2014);
      expect(parseAssistantIntent('a film from 2014').yearTo, 2014);
      expect(parseAssistantIntent('movies after 2010').yearFrom, 2010);
      expect(parseAssistantIntent('movies after 2010').yearTo, isNull);
      expect(parseAssistantIntent('movies before 2000').yearTo, 2000);
      expect(parseAssistantIntent('أفلام قبل 2000').yearTo, 2000);
    });

    test('how long the person has, in minutes or hours', () {
      expect(parseAssistantIntent('under 100 minutes').maxRuntime, 100);
      expect(parseAssistantIntent('أقل من ساعتين').maxRuntime, 120);
      expect(parseAssistantIntent('I have two hours').maxRuntime, 120);
    });

    test('a film to be like, in either language', () {
      expect(parseAssistantIntent('something like Inception').likeTitle, 'Inception');
      expect(parseAssistantIntent('عايز حاجة زي Interstellar').likeTitle, 'Interstellar');
    });

    test('a request to be surprised', () {
      expect(parseAssistantIntent('surprise me').surprise, isTrue);
      expect(parseAssistantIntent('فاجئني').surprise, isTrue);
    });

    test('a sentence it cannot use reads as empty, not as a guess', () {
      expect(parseAssistantIntent('what is the weather tomorrow').isEmpty, isTrue);
      expect(parseAssistantIntent('ازيك عامل ايه').isEmpty, isTrue);
    });
  });

  group('what it answers', () {
    test('a genre and a decade reach TMDb as one query', () async {
      final catalog = _FakeCatalog(results: [_film(1, 'Heat')]);
      final reply = await AssistantEngine(catalog)
          .answer('action movies from the 90s');

      expect(catalog.lastDiscover!['genreId'], 28);
      expect(catalog.lastDiscover!['yearFrom'], 1990);
      expect(catalog.lastDiscover!['yearTo'], 1999);
      expect(reply.picks.single.movie.title, 'Heat');
      expect(reply.picks.single.reason, contains('Action'));
    });

    test('the content filter decides what it may show', () async {
      final catalog = _FakeCatalog(results: [
        _film(_FakeCatalog.hidden, 'Hidden'),
        _film(2, 'Heat'),
      ]);
      final reply = await AssistantEngine(catalog).answer('crime films');

      expect(reply.picks.map((p) => p.movie.title), ['Heat'],
          reason: 'the assistant obeys the same filter as every other screen');
    });

    test('a named film becomes films like it', () async {
      final catalog = _FakeCatalog(
        searchHits: [_film(27205, 'Inception')],
        results: [_film(157336, 'Interstellar')],
      );
      final reply = await AssistantEngine(catalog).answer('something like Inception');

      expect(catalog.lastSimilar, 27205);
      expect(reply.picks.single.movie.title, 'Interstellar');
      expect(reply.picks.single.reason, contains('Inception'));
    });

    test('a named film that does not exist is said, not worked around', () async {
      final reply =
          await AssistantEngine(_FakeCatalog()).answer('something like Zzzznotafilm');

      expect(reply.hasPicks, isFalse);
      expect(reply.sentence, contains('Zzzznotafilm'));
    });

    test('a sentence with nothing in it gets a question with choices', () async {
      final reply = await AssistantEngine(_FakeCatalog()).answer('tell me a joke');

      expect(reply.hasPicks, isFalse);
      expect(reply.choices, hasLength(3),
          reason: 'a question a person can answer by tapping beats "tell me more"');
      // Each choice is a real sentence, so the same parser handles the answer.
      expect(parseAssistantIntent(reply.choices.first.message).isEmpty, isFalse);
    });

    test('the second question is a different one, and every answer works',
        () async {
      final engine = AssistantEngine(_FakeCatalog(results: [_film(1, 'Heat')]));
      final first = await engine.answer('tell me a joke');
      final second = await engine.answer('still nothing useful', askedBefore: true);

      expect(second.choices, hasLength(3));
      expect(
        second.sentence,
        isNot(first.sentence),
        reason: 'asking the same question twice is what makes it feel broken',
      );
      expect(
        second.choices.map((c) => c.label).toList(),
        isNot(first.choices.map((c) => c.label).toList()),
      );
      for (final choice in second.choices) {
        expect(parseAssistantIntent(choice.message).isEmpty, isFalse,
            reason: 'tapping "${choice.label}" must be answerable');
      }
    });

    test('"more like these" goes to the similar list without searching again',
        () async {
      final catalog = _FakeCatalog(results: [_film(157336, 'Interstellar')]);
      final reply = await AssistantEngine(catalog).similarTo(_film(27205, 'Inception'));

      expect(catalog.lastSimilar, 27205,
          reason: 'the film is already in hand, so there is nothing to look up');
      expect(reply.picks.single.movie.title, 'Interstellar');
      expect(reply.picks.single.reason, contains('Inception'));
    });

    test('the reply is in the language the app is in', () async {
      LocalizationService().setLocale(const Locale('ar'));
      final reply = await AssistantEngine(_FakeCatalog()).answer('tell me a joke');

      expect(reply.sentence, contains('عايز'));
    });
  });
}
