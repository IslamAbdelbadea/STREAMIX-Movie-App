import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/config/api_config.dart';
import '../../core/localization/localization_service.dart';
import '../models/keyword.dart';
import '../models/movie.dart';
import '../models/movie_details.dart';
import '../models/paged_movies.dart';
import '../models/watch_providers.dart';
import '../plays/play_catalog.dart';
import 'sensitive_gate.dart';
import 'tmdb_client.dart';

/// Reads movies from TMDb and returns typed models.
///
/// Screens and cubits never build URLs or parse JSON themselves.
class MovieRepository {
  MovieRepository({TmdbClient? client}) : _client = client ?? TmdbClient();

  final TmdbClient _client;

  Future<PagedMovies> trending({int page = 1}) =>
      _paged('/trending/movie/week', page: page);

  Future<PagedMovies> popular({int page = 1}) => _paged('/movie/popular', page: page);

  /// Top rated that people actually watched. TMDb's own /movie/top_rated is
  /// sorted by a score a single vote can reach, so it is full of films nobody
  /// has seen; a vote floor is what makes the list worth reading.
  Future<PagedMovies> topRated({int page = 1}) => discover(
        sortBy: 'vote_average.desc',
        minVotes: 1000,
        page: page,
      );

  /// Popular films in one genre, with the same floor so a genre row is not
  /// filled with titles that have three votes.
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) => discover(
        genreId: genreId,
        minVotes: 200,
        page: page,
      );

  Future<PagedMovies> discover({
    int? genreId,
    String sortBy = 'popularity.desc',
    int? minVotes,
    int? yearFrom,
    int? yearTo,
    int? maxRuntime,
    int page = 1,
  }) =>
      _paged('/discover/movie', page: page, extra: {
        'include_adult': 'false',
        'sort_by': sortBy,
        if (genreId != null) 'with_genres': '$genreId',
        if (minVotes != null) 'vote_count.gte': '$minVotes',
        if (yearFrom != null) 'primary_release_date.gte': '$yearFrom-01-01',
        if (yearTo != null) 'primary_release_date.lte': '$yearTo-12-31',
        if (maxRuntime != null) 'with_runtime.lte': '$maxRuntime',
      });

  /// Theatre plays. TMDb has no plays category: the plays it knows are
  /// catalogued as films whose Arabic title starts with "مسرحية", so a title
  /// search on that word is the only way to reach them.
  Future<PagedMovies> plays(String query, {int page = 1}) {
    final trimmed = query.trim();
    return _paged('/search/movie', page: page, extra: {
      'query': trimmed.isEmpty ? PlayCatalog.term : trimmed,
    });
  }

  Future<PagedMovies> search(String query, {int page = 1}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return Future.value(const PagedMovies.empty());
    return _paged('/search/movie', page: page, extra: {'query': trimmed});
  }

  Future<PagedMovies> similar(int movieId, {int page = 1}) =>
      _paged('/movie/$movieId/similar', page: page);

  /// Where this title can be watched, for one country. TMDb answers per
  /// country and falls back to the US when it has nothing for the region.
  ///
  /// Films and series live in separate namespaces with separate provider
  /// blocks: asking the film endpoint about a series id answers with nothing,
  /// which is why a series page said it could not check where to watch.
  Future<WatchProviders> watchProviders(
    int id, {
    String region = 'EG',
    bool isTv = false,
  }) async {
    final json = await _client.get(
      '${isTv ? '/tv' : '/movie'}/$id/watch/providers',
      ttl: ApiConfig.detailCacheTtl,
    );
    return WatchProviders.fromJson(json, region);
  }

  /// Tags that say almost nothing about what a film is: they are on thousands
  /// of titles, so matching on them is what filled a Marvel page with sequels
  /// of Aladdin and Stuart Little. The specificity test is this list, kept
  /// short on purpose, applied to TMDb's own keyword order.
  static const Set<String> genericKeywords = {
    'sequel', 'prequel', 'reboot', 'remake', 'franchise', 'duringcreditsstinger',
    'aftercreditssting', 'aftercreditsstinger', 'based on novel', 'based on novel or book',
    'based on comic', 'based on comic book', 'based on true story', 'based on video game',
    'based on tv series', 'superhero', 'murder', 'violence', 'death',
    'love', 'friendship', 'family', 'revenge', 'drama', 'action', 'comedy',
    'coming of age', 'friendship between men', 'male friendship',
  };

  /// The specific tags for a title, most useful first, with the generic ones
  /// removed.
  @visibleForTesting
  static List<Keyword> specificKeywords(List<Keyword> keywords, {int take = 3}) => [
        for (final keyword in keywords)
          if (!genericKeywords.contains(keyword.name.trim().toLowerCase())) keyword,
      ].take(take).toList();

  /// Films that share a film's specific tags, chosen from TMDb's own catalogue
  /// rather than from its similar list.
  ///
  /// This is the row for a film the content index does not know. TMDb's similar
  /// list is ordered by a relevance score that a shared "sequel" tag can win, so
  /// the candidates are picked here instead: discover, restricted to the film's
  /// two most specific tags, with a vote floor, then ordered by the same
  /// prominence blend as the rest of the row.
  Future<List<Movie>> similarByKeywords(
    List<Keyword> keywords, {
    required int movieId,
    Set<int> exclude = const {},
    int maxItems = 12,
  }) async {
    final specific = specificKeywords(keywords);
    if (specific.isEmpty) return const [];
    final json = await _client.get(
      '/discover/movie',
      query: {
        'with_keywords': specific.take(2).map((k) => k.id).join('|'),
        'sort_by': 'popularity.desc',
        'vote_count.gte': '$minVotesForSimilar',
        'include_adult': 'false',
        'page': '1',
      },
    );
    final results = (json['results'] as List?) ?? const [];
    final seen = <int>{movieId, ...exclude};
    final seenYearTitle = <String>{};
    final candidates = <Movie>[];
    for (final row in results.whereType<Map<String, dynamic>>()) {
      final movie = Movie.fromJson(row);
      if (movie.id <= 0 || !seen.add(movie.id)) continue;
      // The same film can arrive twice under two language entries, and a
      // franchise can arrive four times. One card per film and one per
      // franchise-year.
      final year = movie.year ?? '';
      final fingerprint =
          '${(movie.originalTitle ?? movie.title).trim().toLowerCase()}|$year';
      if (!seenYearTitle.add(fingerprint)) continue;
      candidates.add(movie);
    }
    return tidySimilar(candidates, limit: maxItems);
  }

  /// The title to show on an Arabic page.
  ///
  /// TMDb answers a request for ar-EG with the original title when it has no
  /// Arabic translation, which is how a Malayalam title turned up in an Arabic
  /// row. The translations block is the only place that says whether an Arabic
  /// title exists, so it is asked for, and the answer is Arabic, then English,
  /// and never a third language.
  @visibleForTesting
  static String? pickLocalizedTitle(List<Map<String, dynamic>> translations) {
    String? arabic;
    String? english;
    for (final entry in translations) {
      final data = entry['data'];
      if (data is! Map) continue;
      final title = '${data['title'] ?? data['name'] ?? ''}'.trim();
      if (title.isEmpty) continue;
      if (entry['iso_639_1'] == 'ar' && arabic == null) arabic = title;
      if (entry['iso_639_1'] == 'en' && english == null) english = title;
    }
    return arabic ?? english;
  }

  Future<String?> _translatedTitle(int id, {required bool isTv}) async {
    try {
      final json = await _client.get(
        '${isTv ? '/tv' : '/movie'}/$id/translations',
        ttl: ApiConfig.detailCacheTtl,
      );
      final list = ((json['translations'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      return pickLocalizedTitle(list);
    } catch (error) {
      debugPrint('Translations unavailable for $id: $error');
      return null;
    }
  }

  /// The highest-rated films of the last few years, for someone who has not
  /// rated enough for a personal row.
  ///
  /// It is other people's votes, not an editorial list, and it is deliberately
  /// recent: the page already carries the all-time highest rated row, and a
  /// second one would say the same thing twice. Eight years and a 3,000-vote
  /// floor keeps it alive without letting a handful of votes lift a title.
  Future<List<Movie>> recentTopRated({int years = 8, int limit = 12}) async {
    final since = DateTime.now().year - years;
    final json = await _client.get(
      '/discover/movie',
      query: {
        'sort_by': 'vote_average.desc',
        'vote_count.gte': '3000',
        'primary_release_date.gte': '$since-01-01',
        'include_adult': 'false',
        'page': '1',
      },
    );
    final results = (json['results'] as List?) ?? const [];
    final movies = results
        .whereType<Map<String, dynamic>>()
        .map(Movie.fromJson)
        .where((m) => m.id > 0 && m.voteCount >= 3000 && m.voteAverage > 0)
        .toList();
    return tidySimilar(movies, limit: limit);
  }

  /// TMDb's own similar list, made presentable.
  ///
  /// Its order is a relevance score with no floor on how obscure a title is, so
  /// a Marvel page offered a 1987 martial-arts film that shares two tags. The
  /// list is filtered to titles with a real audience and re-ordered so a
  /// well-liked, well-known neighbour comes first: how many people have rated a
  /// film, on a log scale, times how well they rated it. Titles already shown
  /// elsewhere on the page are dropped by the caller.
  static const int minVotesForSimilar = 50;

  @visibleForTesting
  static List<Movie> tidySimilar(List<Movie> movies, {int limit = 12}) {
    final kept = movies
        .where((m) => m.voteCount >= minVotesForSimilar && m.voteAverage > 0)
        .toList();
    double weight(Movie m) =>
        math.log(1 + m.voteCount) * (0.5 + 0.5 * (m.voteAverage / 10));
    kept.sort((a, b) => weight(b).compareTo(weight(a)));
    return kept.take(limit).toList();
  }

  /// The Arabic poster for one film, or null when TMDb has none.
  ///
  /// The list endpoints return a single poster in one language; only this
  /// per-film images block knows whether an Arabic one exists.
  Future<String?> arabicPosterPath(int id, {bool isTv = false}) async {
    final json = await _client.get(
      '${isTv ? '/tv' : '/movie'}/$id/images',
      query: {'include_image_language': 'ar'},
      ttl: ApiConfig.detailCacheTtl,
    );
    final posters = (json['posters'] as List?) ?? const [];
    for (final poster in posters) {
      if (poster is! Map<String, dynamic>) continue;
      if (poster['iso_639_1'] != 'ar') continue;
      final path = poster['file_path'];
      if (path is String && path.isNotEmpty) return path;
    }
    return null;
  }

  /// One movie by TMDb id, cached like everything else.
  Future<Movie> byId(int tmdbId) async {
    final json = await _client.get('/movie/$tmdbId', ttl: ApiConfig.detailCacheTtl);
    return Movie.fromJson(json);
  }

  /// Fetches several movies at once, dropping the ones that fail.
  Future<List<Movie>> byIds(List<int> tmdbIds) async {
    final results = await Future.wait(tmdbIds.map((id) async {
      try {
        return await byId(id);
      } catch (_) {
        return null;
      }
    }));
    return results.whereType<Movie>().toList();
  }

  /// Everything the details screen needs: one request for the film, its cast,
  /// its images and its similar titles, plus one for its videos.
  ///
  /// Videos are asked for separately, in English, and that is the whole point.
  /// TMDb filters every appended block by the request's `language`, and the
  /// videos block is no exception: with `language=ar-SA` the app asked for
  /// Arabic trailers, TMDb has almost none, and the trailer silently vanished
  /// for anyone using the app in Arabic. Trailer keys are the same in every
  /// language, so they are fetched once, in English, whatever the app's locale.
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async {
    final path = isTv ? '/tv/$movieId' : '/movie/$movieId';
    final videosRequest = _videos(movieId, isTv: isTv);
    final json = await _client.get(
      path,
      query: {
        'append_to_response': 'credits,similar,images',
        'include_image_language': 'ar,en,null',
      },
      ttl: ApiConfig.detailCacheTtl,
    );

    var movie = Movie.fromJson(json);
    if (LocalizationService().isArabic) {
      final translated = await _translatedTitle(movieId, isTv: isTv);
      if (translated != null && translated != movie.title) {
        movie = movie.copyWith(title: translated);
      }
    }
    final localizedPoster = _localizedPoster(json);
    if (localizedPoster != null) {
      movie = movie.copyWith(posterPath: localizedPoster);
    }
    final credits = json['credits'] as Map<String, dynamic>?;
    final cast = ((credits?['cast'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .take(12)
        .map(CastMember.fromJson)
        .toList();

    final videos = await videosRequest;

    final collection = json['belongs_to_collection'];
    final collectionId = collection is Map<String, dynamic>
        ? (collection['id'] as num?)?.toInt()
        : null;

    // A film shown in the collection row one screen above is not a similarity.
    var inCollection = const <int>{};
    if (collectionId != null) {
      try {
        final parts = await collection(collectionId);
        if (parts != null) inCollection = parts.movies.map((m) => m.id).toSet();
      } catch (error) {
        debugPrint('Collection ids unavailable for the similar row: $error');
      }
    }

    final similarJson = json['similar'] as Map<String, dynamic>?;
    final similar = tidySimilar(
      ((similarJson?['results'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Movie.fromJson)
          .where((m) => m.id > 0 && m.id != movieId && !inCollection.contains(m.id))
          .toList(),
    );

    final crossKind = await crossKindSimilar(
      movie,
      isTv: isTv,
      exclude: similar.map((m) => m.id).toSet(),
    );

    final titleKeywords = await keywords(movieId, isTv: isTv);

    final seasons = TvSeason.listFrom(json['seasons'] as List?);

    return MovieDetails(
      movie: movie,
      cast: cast,
      videos: videos,
      similar: similar,
      crossKind: crossKind,
      seasons: seasons,
      keywords: titleKeywords,
      collectionId: collectionId,
      collectionName: collection is Map<String, dynamic>
          ? (collection['name'] as String?)
          : null,
    );
  }

  /// The age certification TMDb holds for this title, for the app's region
  /// first and the United States second, or null when it holds neither.
  ///
  /// A film carries its certifications inside release_dates and a series
  /// inside content_ratings, in country blocks. The value is what the country
  /// printed - "R", "PG-13", "TV-MA" - not a translation, because that is what
  /// the person sees on the box and in the cinema.
  /// Read from the same place the filter reads it, so the mark on the page and
  /// the mark the filter judged can never be two different things.
  Future<String?> certification(int id, {bool isTv = false}) =>
      contentGate.certification(id, isTv: isTv);

  /// Titles of the other kind that share this one's genres and keywords.
  ///
  /// TMDb links no film to a series, so the row is synthesised: the title's
  /// genres and its first keywords go to discover on the other media type,
  /// ranked by popularity above a vote floor. A title without at least two
  /// genres and two keywords gets nothing at all, because a thin match is
  /// noise rather than a relation.
  Future<List<Movie>> crossKindSimilar(
    Movie movie, {
    required bool isTv,
    Set<int> exclude = const {},
    int maxItems = 6,
  }) async {
    if (movie.genreIds.length < 2) return const [];
    final keywords = await contentGate.keywordIds(movie.id, isTv: isTv);
    if (keywords.length < 2) return const [];

    final json = await _client.get(
      isTv ? '/discover/movie' : '/discover/tv',
      query: {
        'with_genres': movie.genreIds.take(3).join('|'),
        'with_keywords': keywords.take(6).join('|'),
        'sort_by': 'popularity.desc',
        'vote_count.gte': isTv ? '50' : '200',
        'page': '1',
      },
    );
    final results = (json['results'] as List?) ?? const [];
    final seen = <int>{movie.id, ...exclude};
    final candidates = <Movie>[];
    for (final row in results.whereType<Map<String, dynamic>>()) {
      final candidate = Movie.fromJson(row);
      // One card per title: discover can return the same id twice, and a
      // duplicate in a strip reads as a bug.
      if (candidate.id <= 0 || !seen.add(candidate.id)) continue;
      candidates.add(candidate);
    }
    final visible = await filterSensitive(candidates);
    return visible.take(maxItems).toList();
  }

  /// One season's episodes. TMDb keeps episodes off the series response, so
  /// the season is asked for when the person picks it.
  Future<TvSeasonDetails> season(int tvId, int seasonNumber) async {
    final json = await _client.get(
      '/tv/$tvId/season/$seasonNumber',
      ttl: ApiConfig.detailCacheTtl,
    );
    return TvSeasonDetails.fromJson(json);
  }

  /// The films in a saga, in release order. A film TMDb files in no collection
  /// never asks for this.
  Future<CollectionParts?> collection(int collectionId) async {
    try {
      final json = await _client.get(
        '/collection/$collectionId',
        ttl: ApiConfig.detailCacheTtl,
      );
      final parts = CollectionParts.fromJson(json);
      return parts.movies.isEmpty ? null : parts;
    } catch (_) {
      return null;
    }
  }

  /// The film's videos, always in English.
  ///
  /// A film with no videos, or a request that fails, returns an empty list
  /// rather than breaking the screen: the trailer block is simply absent.
  Future<List<MovieVideo>> _videos(int movieId, {required bool isTv}) async {
    try {
      final json = await _client.get(
        '${isTv ? '/tv' : '/movie'}/$movieId/videos',
        query: const {'language': 'en-US'},
        ttl: ApiConfig.detailCacheTtl,
      );
      return ((json['results'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MovieVideo.fromJson)
          .where((v) => v.isYouTubeTrailer)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// TMDb list responses carry one poster; the images block carries them all.
  /// In Arabic we prefer an Arabic poster when the film has one, and keep the
  /// default otherwise rather than showing nothing.
  String? _localizedPoster(Map<String, dynamic> json) {
    if (!LocalizationService().isArabic) return null;
    final images = json['images'];
    if (images is! Map<String, dynamic>) return null;
    final posters = images['posters'];
    if (posters is! List) return null;
    for (final poster in posters) {
      if (poster is! Map<String, dynamic>) continue;
      if (poster['iso_639_1'] == 'ar') {
        final path = poster['file_path'];
        if (path is String && path.isNotEmpty) return path;
      }
    }
    return null;
  }

  Future<PagedMovies> _paged(
    String path, {
    required int page,
    Map<String, String>? extra,
  }) async {
    final json = await _client.get(path, query: {'page': '$page', ...?extra});
    final paged = PagedMovies.fromJson(json);
    return paged.copyWith(movies: await filterSensitive(paged.movies));
  }

  /// The sensitive-content check, shared with the other TMDb reader so search
  /// and the rails use one rule and one cache.
  late final SensitiveGate contentGate = SensitiveGate(_client);

  /// Keywords for a title, capped at what the details page shows.
  Future<List<Keyword>> keywords(int id, {bool isTv = false, int limit = 12}) async {
    final all = await contentGate.keywordList(id, isTv: isTv);
    return all.take(limit).toList();
  }

  /// Keyword suggestions for a typed query, best match first.
  Future<List<Keyword>> searchKeywords(String query, {int limit = 8}) async {
    final text = query.trim();
    if (text.isEmpty) return const [];
    final json = await _client.get(
      '/search/keyword',
      query: {'query': text, 'page': '1'},
      ttl: ApiConfig.listCacheTtl,
    );
    return ((json['results'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Keyword.fromJson)
        .where((keyword) => keyword.isValid)
        .take(limit)
        .toList();
  }

  /// Every title carrying one keyword, most popular first. Goes through the
  /// same paging and the same content filter as every other list.
  Future<PagedMovies> byKeyword(int keywordId, {int page = 1, bool isTv = false}) {
    return _paged(
      isTv ? '/discover/tv' : '/discover/movie',
      page: page,
      extra: {
        'with_keywords': '$keywordId',
        'sort_by': 'popularity.desc',
        'vote_count.gte': '20',
      },
    );
  }

  Future<bool> isSensitive(int id, {bool isTv = false}) =>
      contentGate.isSensitive(id, isTv: isTv);

  /// Drops the titles the sensitive-content filter hides. A no-op while the
  /// filter is off, and it never reorders what it keeps.
  Future<List<Movie>> filterSensitive(List<Movie> movies) => contentGate.filter(movies);
}
