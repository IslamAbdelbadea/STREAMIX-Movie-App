import '../models/media_item.dart';
import '../models/person.dart';
import 'tmdb_client.dart';

/// One place for every kind of search the app offers.
///
/// TMDb has no way to combine a text query with genre filters: `/search` takes
/// text, `/discover` takes filters. So the filtered tabs browse by filter when
/// the field is empty, and search by text then keep only what matches when it
/// is not. Both behaviours are stated in the UI rather than hidden.
class SearchRepository {
  SearchRepository({TmdbClient? client}) : _client = client ?? TmdbClient();

  final TmdbClient _client;

  Future<PagedMedia> movies(String query, {int page = 1}) async {
    final json = await _client.get('/search/movie', query: {'query': query, 'page': '$page'});
    return PagedMedia.fromJson(json, type: MediaType.movie);
  }

  Future<PagedMedia> series(String query, {int page = 1}) async {
    final json = await _client.get('/search/tv', query: {'query': query, 'page': '$page'});
    return PagedMedia.fromJson(json, type: MediaType.tv);
  }

  /// Animation. Anime is animation from Japan; cartoons are the rest.
  Future<PagedMedia> animation({
    required bool animeOnly,
    required bool excludeAnime,
    String query = '',
    int page = 1,
  }) async {
    if (query.trim().isEmpty) {
      final json = await _client.get('/discover/movie', query: {
        'with_genres': '16',
        if (animeOnly) 'with_original_language': 'ja',
        if (excludeAnime) 'without_original_language': 'ja',
        'sort_by': 'popularity.desc',
        'page': '$page',
        'vote_count.gte': '20',
      });
      final page1 = PagedMedia.fromJson(json, type: MediaType.movie);
      if (!excludeAnime) return page1;
      // TMDb has no "without this language" filter, so a Japanese title still
      // comes back in the cartoons list. Dropping it here is the only way to
      // keep anime out of cartoons.
      return PagedMedia(
        items: page1.items.where((item) => !item.isAnime).toList(),
        page: page1.page,
        totalPages: page1.totalPages,
      );
    }

    final json = await _client.get('/search/movie', query: {'query': query, 'page': '$page'});
    final page1 = PagedMedia.fromJson(json, type: MediaType.movie);
    final filtered = page1.items.where((item) {
      if (!item.isAnimation) return false;
      return animeOnly ? item.originalLanguage == 'ja' : !item.isAnime;
    }).toList();
    return PagedMedia(items: filtered, page: page1.page, totalPages: page1.totalPages);
  }

  /// People search returns people, not titles: a result opens their page.
  Future<PagedPeople> people(String query, {int page = 1}) async {
    final json = await _client.get('/search/person', query: {'query': query, 'page': '$page'});
    final results = (json['results'] as List?) ?? const [];
    return PagedPeople(
      people: results
          .whereType<Map<String, dynamic>>()
          .map(Person.fromJson)
          .where((p) => p.id > 0 && p.name.isNotEmpty)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
    );
  }

  /// Popular people, for the People tab while the field is empty. TMDb's
  /// person search cannot browse, but it does have a popular list.
  Future<PagedPeople> popularPeople({int page = 1}) async {
    final json = await _client.get('/person/popular', query: {'page': '$page'});
    final results = (json['results'] as List?) ?? const [];
    return PagedPeople(
      people: results
          .whereType<Map<String, dynamic>>()
          .map(Person.fromJson)
          .where((p) => p.id > 0 && p.name.isNotEmpty)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
    );
  }

  Future<PagedMedia> trendingMovies({int page = 1}) async {
    final json = await _client.get('/trending/movie/week', query: {'page': '$page'});
    return PagedMedia.fromJson(json, type: MediaType.movie);
  }

  Future<PagedMedia> trendingSeries({int page = 1}) async {
    final json = await _client.get('/trending/tv/week', query: {'page': '$page'});
    return PagedMedia.fromJson(json, type: MediaType.tv);
  }
}
