import 'keyword.dart';
import 'movie.dart';

class CastMember {
  const CastMember({
    required this.id,
    required this.name,
    this.character = '',
    this.profilePath,
  });

  final int id;
  final String name;
  final String character;
  final String? profilePath;

  factory CastMember.fromJson(Map<String, dynamic> json) => CastMember(
        id: (json['id'] as num?)?.toInt() ?? -1,
        name: (json['name'] ?? '') as String,
        character: (json['character'] ?? '') as String,
        profilePath: (json['profile_path'] as String?)?.isNotEmpty == true
            ? json['profile_path'] as String
            : null,
      );
}

class MovieVideo {
  const MovieVideo({
    required this.key,
    required this.name,
    required this.site,
    required this.type,
    this.official = false,
  });

  final String key;
  final String name;
  final String site;
  final String type;

  /// TMDb marks the studio's own uploads as official. They embed far more
  /// reliably than a re-upload, so they are tried first.
  final bool official;

  bool get isYouTubeTrailer => site.toLowerCase() == 'youtube' && key.isNotEmpty;

  factory MovieVideo.fromJson(Map<String, dynamic> json) => MovieVideo(
        key: (json['key'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        site: (json['site'] ?? '') as String,
        type: (json['type'] ?? '') as String,
        official: json['official'] == true,
      );

  String get watchUrl => 'https://www.youtube.com/watch?v=$key';
}


/// One season of a series, as the series' own details response lists it.
class TvSeason {
  const TvSeason({
    required this.seasonNumber,
    required this.name,
    this.episodeCount = 0,
    this.airDate,
    this.posterPath,
  });

  final int seasonNumber;
  final String name;
  final int episodeCount;
  final String? airDate;
  final String? posterPath;

  factory TvSeason.fromJson(Map<String, dynamic> json) => TvSeason(
        seasonNumber: (json['season_number'] as num?)?.toInt() ?? 0,
        name: (json['name'] ?? '') as String,
        episodeCount: (json['episode_count'] as num?)?.toInt() ?? 0,
        airDate: (json['air_date'] as String?)?.isNotEmpty == true
            ? json['air_date'] as String
            : null,
        posterPath: (json['poster_path'] as String?)?.isNotEmpty == true
            ? json['poster_path'] as String
            : null,
      );

  String? get year =>
      airDate != null && airDate!.length >= 4 ? airDate!.substring(0, 4) : null;

  /// The seasons TMDb lists on a series, in order, without season zero.
  /// Season zero is the specials, and a selector that starts there would put
  /// behind-the-scenes clips in front of the series itself.
  static List<TvSeason> listFrom(List<dynamic>? raw) {
    final seasons = (raw ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TvSeason.fromJson)
        .where((s) => s.seasonNumber > 0)
        .toList()
      ..sort((a, b) => a.seasonNumber.compareTo(b.seasonNumber));
    return seasons;
  }
}

/// One episode: the number, the name, when it aired and how long it runs.
class TvEpisode {
  const TvEpisode({
    required this.episodeNumber,
    required this.name,
    this.airDate,
    this.runtime,
    this.stillPath,
    this.overview = '',
  });

  final int episodeNumber;
  final String name;
  final String? airDate;
  final int? runtime;
  final String? stillPath;
  final String overview;

  factory TvEpisode.fromJson(Map<String, dynamic> json) => TvEpisode(
        episodeNumber: (json['episode_number'] as num?)?.toInt() ?? 0,
        name: (json['name'] ?? '') as String,
        airDate: (json['air_date'] as String?)?.isNotEmpty == true
            ? json['air_date'] as String
            : null,
        runtime: (json['runtime'] as num?)?.toInt(),
        stillPath: (json['still_path'] as String?)?.isNotEmpty == true
            ? json['still_path'] as String
            : null,
        overview: (json['overview'] ?? '') as String,
      );
}

/// One season's episodes, in the order they aired.
class TvSeasonDetails {
  const TvSeasonDetails({required this.seasonNumber, this.episodes = const []});

  final int seasonNumber;
  final List<TvEpisode> episodes;

  factory TvSeasonDetails.fromJson(Map<String, dynamic> json) {
    final list = ((json['episodes'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TvEpisode.fromJson)
        .toList()
      ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
    return TvSeasonDetails(
      seasonNumber: (json['season_number'] as num?)?.toInt() ?? 0,
      episodes: list,
    );
  }
}

/// A saga: the films that belong together, in release order.
class CollectionParts {
  const CollectionParts({
    required this.id,
    required this.name,
    this.posterPath,
    this.backdropPath,
    this.movies = const [],
  });

  final int id;
  final String name;
  final String? posterPath;
  final String? backdropPath;
  final List<Movie> movies;

  factory CollectionParts.fromJson(Map<String, dynamic> json) {
    final parts = ((json['parts'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Movie.fromJson)
        .where((m) => m.id > 0)
        .toList()
      ..sort((a, b) => (a.releaseDate ?? '').compareTo(b.releaseDate ?? ''));
    return CollectionParts(
      id: (json['id'] as num?)?.toInt() ?? -1,
      name: (json['name'] ?? '') as String,
      posterPath: (json['poster_path'] as String?)?.isNotEmpty == true
          ? json['poster_path'] as String
          : null,
      backdropPath: (json['backdrop_path'] as String?)?.isNotEmpty == true
          ? json['backdrop_path'] as String
          : null,
      movies: parts,
    );
  }
}

/// Everything the details screen needs, from a single request.
class MovieDetails {
  const MovieDetails({
    required this.movie,
    this.cast = const [],
    this.videos = const [],
    this.similar = const [],
    this.crossKind = const [],
    this.seasons = const [],
    this.keywords = const [],
    this.collectionId,
    this.collectionName,
  });

  final Movie movie;
  final List<CastMember> cast;
  final List<MovieVideo> videos;
  final List<Movie> similar;

  /// Titles of the other kind that share this one's genres and keywords. TMDb
  /// has no film-to-series relation, so this row is synthesised by discover.
  final List<Movie> crossKind;

  /// A series lists its seasons here; a film has none.
  final List<TvSeason> seasons;

  /// What the title is about, as TMDb keywords. Shown as chips that open a
  /// browse grid; TMDb does not translate them, so they stay English.
  final List<Keyword> keywords;

  /// The saga a film belongs to, when TMDb files it in one.
  final int? collectionId;
  final String? collectionName;

  bool get isSeries => seasons.isNotEmpty;

  MovieVideo? get trailer {
    final candidates = trailerCandidates;
    return candidates.isEmpty ? null : candidates.first;
  }

  /// Every YouTube video worth trying, best first: official trailers, then any
  /// trailer, then teasers, then whatever else the film has. The player walks
  /// this list when one of them refuses to play embedded.
  List<MovieVideo> get trailerCandidates {
    final youtube = videos.where((v) => v.isYouTubeTrailer).toList();
    bool isType(MovieVideo v, String type) => v.type.toLowerCase() == type;
    bool isOther(MovieVideo v) => !isType(v, 'trailer') && !isType(v, 'teaser');

    return [
      ...youtube.where((v) => isType(v, 'trailer') && v.official),
      ...youtube.where((v) => isType(v, 'trailer') && !v.official),
      ...youtube.where((v) => isType(v, 'teaser') && v.official),
      ...youtube.where((v) => isType(v, 'teaser') && !v.official),
      ...youtube.where(isOther),
    ];
  }
}
