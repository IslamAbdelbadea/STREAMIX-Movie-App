import '../../core/config/qa_artwork.dart';
import 'media_item.dart';

class Person {
  const Person({
    required this.id,
    required this.name,
    this.biography = '',
    this.profilePath,
    this.knownFor = '',
    this.knownForTitles = '',
    this.birthday,
    this.placeOfBirth,
  });

  final int id;
  final String name;
  final String biography;
  final String? profilePath;
  final String knownFor;

  /// The films a search result is best known for, as one line.
  final String knownForTitles;
  final String? birthday;
  final String? placeOfBirth;

  factory Person.fromJson(Map<String, dynamic> json) => Person(
        id: (json['id'] as num?)?.toInt() ?? -1,
        name: (json['name'] ?? '') as String,
        biography: (json['biography'] ?? '') as String,
        profilePath: (json['profile_path'] as String?)?.isNotEmpty == true
            ? json['profile_path'] as String
            : null,
        knownFor: (json['known_for_department'] ?? '') as String,
        knownForTitles: ((json['known_for'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map((m) => (m['title'] ?? m['name'] ?? '') as String)
            .where((t) => t.isNotEmpty)
            .take(3)
            .join(', '),
        birthday: json['birthday'] as String?,
        placeOfBirth: json['place_of_birth'] as String?,
      );

  String? get photoUrl =>
      profilePath == null ? null : 'https://image.tmdb.org/t/p/w342$profilePath';

  String? get thumbUrl =>
      profilePath == null ? null : 'https://image.tmdb.org/t/p/w185$profilePath';
}

/// One entry in a person's filmography.
class Credit {
  const Credit({
    required this.id,
    required this.type,
    required this.title,
    this.character = '',
    this.job = '',
    this.department = '',
    this.year,
    this.posterPath,
    this.voteAverage = 0,
  });

  final int id;
  final MediaType type;
  final String title;
  final String character;
  final String job;
  final String department;
  final String? year;
  final String? posterPath;
  final double voteAverage;

  factory Credit.fromJson(Map<String, dynamic> json) {
    final date = (json['release_date'] ?? json['first_air_date']) as String?;
    return Credit(
      id: (json['id'] as num?)?.toInt() ?? -1,
      type: json['media_type'] == 'tv' ? MediaType.tv : MediaType.movie,
      title: (json['title'] ?? json['name'] ?? '') as String,
      character: (json['character'] ?? '') as String,
      job: (json['job'] ?? '') as String,
      department: (json['department'] ?? '') as String,
      year: (date != null && date.length >= 4) ? date.substring(0, 4) : null,
      posterPath: (json['poster_path'] as String?)?.isNotEmpty == true
          ? json['poster_path'] as String
          : null,
      voteAverage: (json['vote_average'] as num?)?.toDouble() ?? 0,
    );
  }

  String? get posterUrl => QaArtwork.poster(
      posterPath == null ? null : 'https://image.tmdb.org/t/p/w185$posterPath', id);

  /// What the person did here: their character when acting, their job otherwise.
  String get role => character.isNotEmpty ? character : job;
}

class PagedPeople {
  const PagedPeople({required this.people, required this.page, required this.totalPages});

  const PagedPeople.empty()
      : people = const [],
        page = 1,
        totalPages = 0;

  final List<Person> people;
  final int page;
  final int totalPages;

  bool get hasMore => page < totalPages;
}

class PersonCredits {
  const PersonCredits({required this.person, this.acting = const [], this.crew = const []});

  final Person person;
  final List<Credit> acting;
  final List<Credit> crew;

  bool get isEmpty => acting.isEmpty && crew.isEmpty;

  /// Newest first, because that is how people read a filmography.
  static List<Credit> byYearDescending(Iterable<Credit> credits) {
    final list = credits.toList();
    list.sort((a, b) => (b.year ?? '0').compareTo(a.year ?? '0'));
    return list;
  }

  factory PersonCredits.fromJson(Map<String, dynamic> json, {required Person person}) {
    final cast = ((json['cast'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Credit.fromJson)
        .where((c) => c.id > 0 && c.title.isNotEmpty)
        .toList();

    final crew = ((json['crew'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Credit.fromJson)
        .where((c) => c.id > 0 && c.title.isNotEmpty)
        .toList();

    // A person can appear twice in the same film (actor and writer); keep one.
    final seen = <String>{};
    List<Credit> dedupe(Iterable<Credit> items) => items
        .where((c) => seen.add('${c.type.name}:${c.id}'))
        .toList();

    return PersonCredits(
      person: person,
      acting: byYearDescending(dedupe(cast)),
      crew: byYearDescending(dedupe(crew)),
    );
  }
}
