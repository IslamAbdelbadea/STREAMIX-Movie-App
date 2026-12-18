import '../../core/config/api_config.dart';
import '../../core/config/qa_artwork.dart';

/// One movie as TMDb describes it in list and search responses.
class Movie {
  const Movie({
    required this.id,
    required this.title,
    this.originalTitle,
    this.overview = '',
    this.posterPath,
    this.backdropPath,
    this.releaseDate,
    this.voteAverage = 0,
    this.voteCount = 0,
    this.genreIds = const [],
    this.runtime,
    this.originalLanguage = '',
    this.adult = false,
    this.popularity = 0,
  });

  final int id;
  final String title;
  final String? originalTitle;
  final String overview;
  final String? posterPath;
  final String? backdropPath;
  final String? releaseDate;
  final double voteAverage;
  final int voteCount;
  final List<int> genreIds;
  final int? runtime;
  final String originalLanguage;
  final bool adult;
  final double popularity;

  factory Movie.fromJson(Map<String, dynamic> json) {
    return Movie(
      id: (json['id'] as num?)?.toInt() ?? -1,
      title: (json['title'] ?? json['name'] ?? '') as String,
      originalTitle: json['original_title'] as String?,
      overview: (json['overview'] ?? '') as String,
      posterPath: _cleanPath(json['poster_path']),
      backdropPath: _cleanPath(json['backdrop_path']),
      releaseDate: _cleanDate(json['release_date'] ?? json['first_air_date']),
      voteAverage: (json['vote_average'] as num?)?.toDouble() ?? 0,
      voteCount: (json['vote_count'] as num?)?.toInt() ?? 0,
      genreIds: (json['genre_ids'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
      runtime: (json['runtime'] as num?)?.toInt() ??
          ((json['episode_run_time'] as List?)?.isNotEmpty == true
              ? ((json['episode_run_time'] as List).first as num?)?.toInt()
              : null),
      originalLanguage: (json['original_language'] ?? '') as String,
      adult: json['adult'] == true,
      popularity: (json['popularity'] as num?)?.toDouble() ?? 0,
    );
  }

  static String? _cleanPath(dynamic value) {
    final path = value as String?;
    if (path == null || path.isEmpty) return null;
    return path;
  }

  static String? _cleanDate(dynamic value) {
    final date = value as String?;
    if (date == null || date.length < 4) return null;
    return date;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'original_title': originalTitle,
        'overview': overview,
        'poster_path': posterPath,
        'backdrop_path': backdropPath,
        'release_date': releaseDate,
        'vote_average': voteAverage,
        'vote_count': voteCount,
        'genre_ids': genreIds,
        'runtime': runtime,
        'original_language': originalLanguage,
        'adult': adult,
        'popularity': popularity,
      };

  int? get year {
    final date = releaseDate;
    if (date == null) return null;
    final parsed = int.tryParse(date.substring(0, 4));
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  bool get hasPoster => posterPath != null;
  bool get hasBackdrop => backdropPath != null;
  bool get hasVotes => voteCount > 0;

  String? posterUrl({String size = 'w500'}) => QaArtwork.poster(
      hasPoster ? '${ApiConfig.tmdbImageBase}/$size$posterPath' : null, id);

  String? backdropUrl({String size = 'w780'}) => QaArtwork.backdrop(
      hasBackdrop ? '${ApiConfig.tmdbImageBase}/$size$backdropPath' : null, id);

  String get ratingLabel => voteAverage > 0 ? voteAverage.toStringAsFixed(1) : '—';

  String? get runtimeLabel {
    final minutes = runtime;
    if (minutes == null || minutes <= 0) return null;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '${rest}m';
    return '${hours}h ${rest}m';
  }

  Movie copyWith({
    String? posterPath,
    String? overview,
    int? runtime,
    List<int>? genreIds,
  }) {
    return Movie(
      id: id,
      title: title,
      originalTitle: originalTitle,
      overview: overview ?? this.overview,
      posterPath: posterPath ?? this.posterPath,
      backdropPath: backdropPath,
      releaseDate: releaseDate,
      voteAverage: voteAverage,
      voteCount: voteCount,
      genreIds: genreIds ?? this.genreIds,
      runtime: runtime ?? this.runtime,
      originalLanguage: originalLanguage,
      adult: adult,
      popularity: popularity,
    );
  }

  @override
  bool operator ==(Object other) => other is Movie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
