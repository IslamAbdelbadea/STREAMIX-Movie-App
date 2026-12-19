import '../../core/config/api_config.dart';
import '../../core/config/qa_artwork.dart';
import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';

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
    this.storedPosterUrl,
    this.storedBackdropUrl,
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

  /// A full artwork URL saved by the version before the rebuild, which kept a
  /// complete TMDb address instead of the path. Used only when the film has no
  /// [posterPath], so a list saved back then still draws its posters.
  final String? storedPosterUrl;
  final String? storedBackdropUrl;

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
      storedPosterUrl: _text(json['stored_poster_url']),
      storedBackdropUrl: _text(json['stored_backdrop_url']),
    );
  }

  /// Reads a film record saved by this version, or by the version before the
  /// rebuild.
  ///
  /// The old record used different names: a full artwork URL in
  /// `largeCoverImage`, the overview in `summary`, the rating in `rating` and
  /// the release year as a plain number. Reading only today's names is why an
  /// account saved before the rebuild came back with a count and no films.
  factory Movie.fromStoredJson(Map<String, dynamic> json) {
    final year = _number(json['year'])?.toInt();
    final storedYear = year != null && year > 0 ? '$year-01-01' : null;
    final paths = _numberList(json['genre_ids']);

    return Movie(
      id: _number(json['id'] ?? json['movie_id'])?.toInt() ?? -1,
      title: _firstText(json, const ['title', 'titleLong', 'name', 'titleEnglish']) ?? '',
      originalTitle: _firstText(json, const ['original_title', 'titleEnglish']),
      overview: _firstText(json, const ['overview', 'summary', 'descriptionFull', 'synopsis']) ?? '',
      posterPath: _cleanPath(json['poster_path']),
      backdropPath: _cleanPath(json['backdrop_path']),
      releaseDate: _cleanDate(json['release_date'] ?? json['first_air_date']) ?? storedYear,
      voteAverage: _number(json['vote_average'])?.toDouble() ??
          _number(json['rating'])?.toDouble() ??
          0,
      voteCount: _number(json['vote_count'])?.toInt() ?? 0,
      genreIds: paths.isNotEmpty ? paths : _genreIdsByName(json['genres']),
      runtime: _number(json['runtime'])?.toInt(),
      originalLanguage: _firstText(json, const ['original_language', 'language']) ?? '',
      adult: json['adult'] == true,
      popularity: _number(json['popularity'])?.toDouble() ?? 0,
      storedPosterUrl: _firstText(json, const [
        'stored_poster_url',
        'largeCoverImage',
        'mediumCoverImage',
        'smallCoverImage',
        'posterUrl',
        'poster_url',
      ]),
      storedBackdropUrl: _firstText(json, const [
        'stored_backdrop_url',
        'backgroundImage',
        'backgroundImageOriginal',
        'backdrop_url',
      ]),
    );
  }

  static num? _number(dynamic value) => value is num ? value : num.tryParse('${value ?? ''}');

  static String? _text(dynamic value) => value is String && value.isNotEmpty ? value : null;

  static String? _firstText(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = _text(json[key]);
      if (value != null) return value;
    }
    return null;
  }

  static List<int> _numberList(dynamic value) {
    if (value is! List) return const [];
    return value.map(_number).whereType<num>().map((n) => n.toInt()).toList();
  }

  /// The old record kept genre names; the app speaks TMDb ids.
  static List<int> _genreIdsByName(dynamic value) {
    if (value is! List) return const [];
    final byName = {
      for (final entry in Genres.byId.entries) entry.value.toLowerCase(): entry.key,
      'sci-fi': 878,
    };
    return value
        .whereType<String>()
        .map((name) => byName[name.toLowerCase()])
        .whereType<int>()
        .toList();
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
        'stored_poster_url': storedPosterUrl,
        'stored_backdrop_url': storedBackdropUrl,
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
      hasPoster
          ? '${ApiConfig.tmdbImageBase}/$size$posterPath'
          : storedPosterUrl,
      id);

  String? backdropUrl({String size = 'w780'}) => QaArtwork.backdrop(
      hasBackdrop
          ? '${ApiConfig.tmdbImageBase}/$size$backdropPath'
          : storedBackdropUrl,
      id);

  String get ratingLabel => voteAverage > 0 ? voteAverage.toStringAsFixed(1) : '—';

  String? get runtimeLabel {
    final minutes = runtime;
    if (minutes == null || minutes <= 0) return null;
    return LocalizationService().runtimeLabel(minutes);
  }

  Movie copyWith({
    String? title,
    String? posterPath,
    String? overview,
    int? runtime,
    List<int>? genreIds,
  }) {
    return Movie(
      id: id,
      title: title ?? this.title,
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
      storedPosterUrl: storedPosterUrl,
      storedBackdropUrl: storedBackdropUrl,
    );
  }

  @override
  bool operator ==(Object other) => other is Movie && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
