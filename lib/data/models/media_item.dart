import 'movie.dart';

enum MediaType { movie, tv }

/// A film or a series as search returns it. Both share a poster, a title and a
/// year, which is all a result cell needs; the type decides where a tap goes.
class MediaItem {
  const MediaItem({
    required this.type,
    required this.id,
    required this.title,
    this.posterPath,
    this.year,
    this.voteAverage = 0,
    this.overview = '',
    this.genreIds = const [],
    this.originalLanguage = '',
  });

  final MediaType type;
  final int id;
  final String title;
  final String? posterPath;
  final String? year;
  final double voteAverage;
  final String overview;
  final List<int> genreIds;
  final String originalLanguage;

  factory MediaItem.fromJson(Map<String, dynamic> json, {MediaType? type}) {
    final resolved = type ??
        (json['media_type'] == 'tv' ? MediaType.tv : MediaType.movie);
    final date = (json['release_date'] ?? json['first_air_date']) as String?;
    return MediaItem(
      type: resolved,
      id: (json['id'] as num?)?.toInt() ?? -1,
      title: (json['title'] ?? json['name'] ?? '') as String,
      posterPath: (json['poster_path'] as String?)?.isNotEmpty == true
          ? json['poster_path'] as String
          : null,
      year: (date != null && date.length >= 4) ? date.substring(0, 4) : null,
      voteAverage: (json['vote_average'] as num?)?.toDouble() ?? 0,
      overview: (json['overview'] ?? '') as String,
      genreIds: (json['genre_ids'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
      originalLanguage: (json['original_language'] ?? '') as String,
    );
  }

  String? posterUrl({String size = 'w500'}) =>
      posterPath == null ? null : 'https://image.tmdb.org/t/p/$size$posterPath';

  bool get isAnime => genreIds.contains(16) && originalLanguage == 'ja';
  bool get isAnimation => genreIds.contains(16);

  /// The film page needs a Movie; a series uses the same shape with its own id.
  Movie toMovie() => Movie(
        id: id,
        title: title,
        overview: overview,
        posterPath: posterPath,
        releaseDate: year == null ? null : '$year-01-01',
        voteAverage: voteAverage,
        genreIds: genreIds,
        originalLanguage: originalLanguage,
      );
}

class PagedMedia {
  const PagedMedia({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  const PagedMedia.empty()
      : items = const [],
        page = 1,
        totalPages = 0;

  final List<MediaItem> items;
  final int page;
  final int totalPages;

  bool get hasMore => page < totalPages;

  factory PagedMedia.fromJson(Map<String, dynamic> json, {MediaType? type}) {
    final results = (json['results'] as List?) ?? const [];
    return PagedMedia(
      items: results
          .whereType<Map<String, dynamic>>()
          .map((e) => MediaItem.fromJson(e, type: type))
          .where((m) => m.id > 0 && m.title.isNotEmpty)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
    );
  }
}
