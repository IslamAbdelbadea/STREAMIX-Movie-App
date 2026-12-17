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
  const MovieVideo({required this.key, required this.name, required this.site, required this.type});

  final String key;
  final String name;
  final String site;
  final String type;

  bool get isYouTubeTrailer => site.toLowerCase() == 'youtube' && key.isNotEmpty;

  factory MovieVideo.fromJson(Map<String, dynamic> json) => MovieVideo(
        key: (json['key'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        site: (json['site'] ?? '') as String,
        type: (json['type'] ?? '') as String,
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
    for (final video in videos) {
      if (video.type == 'Trailer' && video.isYouTubeTrailer) return video;
    }
    for (final video in videos) {
      if (video.isYouTubeTrailer) return video;
    }
    return null;
  }
}
