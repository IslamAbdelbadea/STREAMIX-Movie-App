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

/// Everything the details screen needs, from a single request.
class MovieDetails {
  const MovieDetails({
    required this.movie,
    this.cast = const [],
    this.videos = const [],
    this.similar = const [],
  });

  final Movie movie;
  final List<CastMember> cast;
  final List<MovieVideo> videos;
  final List<Movie> similar;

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
