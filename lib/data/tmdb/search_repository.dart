import '../../core/sensitive_content.dart';
import '../models/keyword.dart';
import '../models/media_item.dart';
import '../models/person.dart';
import 'sensitive_gate.dart';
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

  /// The same sensitive-content rule the rails use, so search cannot leak what
  /// the rails hide.
  late final SensitiveGate contentGate = SensitiveGate(_client);

  Future<PagedMedia> _filtered(PagedMedia paged) async {
    if (!SensitiveContentService().isEnabled || paged.items.isEmpty) return paged;
    final hidden = await Future.wait(paged.items.map(
      (item) => contentGate.isSensitive(item.id, isTv: item.type == MediaType.tv),
    ));
    return PagedMedia(
      items: [
        for (var i = 0; i < paged.items.length; i++)
          if (!hidden[i]) paged.items[i],
      ],
      page: paged.page,
      totalPages: paged.totalPages,
    );
  }

  /// Keyword suggestions for a typed query, shown above the results as
  /// categories. With the content filter on, a keyword whose whole first page
  /// is hidden is dropped, so a chip can never open an empty grid.
  Future<List<Keyword>> keywords(String query, {int limit = 8}) async {
    final text = query.trim();
    if (text.isEmpty) return const [];
    final json = await _client.get('/search/keyword', query: {'query': text, 'page': '1'});
    final found = ((json['results'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Keyword.fromJson)
        .where((keyword) => keyword.isValid)
        .take(limit)
        .toList();
    if (!SensitiveContentService().isEnabled || found.isEmpty) return found;

    final visible = await Future.wait(found.map((keyword) async {
      final page = await _client.get(
        '/discover/movie',
        query: {'with_keywords': '${keyword.id}', 'page': '1'},
      );
      final ids = ((page['results'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((row) => (row['id'] as num?)?.toInt())
          .whereType<int>()
          .take(6)
          .toList();
      if (ids.isEmpty) return false;
      final hidden = await Future.wait(ids.map((id) => contentGate.isSensitive(id)));
      return hidden.any((isHidden) => !isHidden);
    }));
    return [
      for (var i = 0; i < found.length; i++)
        if (visible[i]) found[i],
    ];
  }

  Future<PagedMedia> movies(String query, {int page = 1}) async {
    final json = await _client.get('/search/movie', query: {'query': query, 'page': '$page'});
    return _filtered(PagedMedia.fromJson(json, type: MediaType.movie));
  }

  Future<PagedMedia> series(String query, {int page = 1}) async {
    final json = await _client.get('/search/tv', query: {'query': query, 'page': '$page'});
    return _filtered(PagedMedia.fromJson(json, type: MediaType.tv));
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
      if (!excludeAnime) return _filtered(page1);
      // TMDb has no "without this language" filter, so a Japanese title still
      // comes back in the cartoons list. Dropping it here is the only way to
      // keep anime out of cartoons.
      return _filtered(PagedMedia(
        items: page1.items.where((item) => !item.isAnime).toList(),
        page: page1.page,
        totalPages: page1.totalPages,
      ));
    }

    final json = await _client.get('/search/movie', query: {'query': query, 'page': '$page'});
    final page1 = PagedMedia.fromJson(json, type: MediaType.movie);
    final filtered = page1.items.where((item) {
      if (!item.isAnimation) return false;
      return animeOnly ? item.originalLanguage == 'ja' : !item.isAnime;
    }).toList();
    return _filtered(PagedMedia(items: filtered, page: page1.page, totalPages: page1.totalPages));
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
    return _filtered(PagedMedia.fromJson(json, type: MediaType.movie));
  }

  Future<PagedMedia> trendingSeries({int page = 1}) async {
    final json = await _client.get('/trending/tv/week', query: {'page': '$page'});
    return _filtered(PagedMedia.fromJson(json, type: MediaType.tv));
  }
}
