import '../../core/localization/localization_service.dart';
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
    this.genreIds = const [],
    this.year,
    this.posterPath,
    this.voteAverage = 0,
    this.voteCount = 0,
    this.popularity = 0,
  });

  final int id;
  final MediaType type;
  final String title;
  final String character;
  final String job;
  final String department;
  final List<int> genreIds;
  final String? year;
  final String? posterPath;
  final double voteAverage;
  final int voteCount;
  final double popularity;

  factory Credit.fromJson(Map<String, dynamic> json) {
    final date = (json['release_date'] ?? json['first_air_date']) as String?;
    return Credit(
      id: (json['id'] as num?)?.toInt() ?? -1,
      type: json['media_type'] == 'tv' ? MediaType.tv : MediaType.movie,
      title: (json['title'] ?? json['name'] ?? '') as String,
      character: (json['character'] ?? '') as String,
      job: (json['job'] ?? '') as String,
      department: (json['department'] ?? '') as String,
      genreIds: (json['genre_ids'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      year: (date != null && date.length >= 4) ? date.substring(0, 4) : null,
      posterPath: (json['poster_path'] as String?)?.isNotEmpty == true
          ? json['poster_path'] as String
          : null,
      voteAverage: (json['vote_average'] as num?)?.toDouble() ?? 0,
      voteCount: (json['vote_count'] as num?)?.toInt() ?? 0,
      popularity: (json['popularity'] as num?)?.toDouble() ?? 0,
    );
  }

  String? get posterUrl => QaArtwork.poster(
      posterPath == null ? null : 'https://image.tmdb.org/t/p/w185$posterPath', id);

  /// What the person did here: their character when acting, their job otherwise.
  String get role => character.isNotEmpty ? character : job;

  /// Animation is a genre on the credit itself, so a filmography can be
  /// filtered by it without a second request.
  bool get isAnimation => genreIds.contains(16);

  /// What the credit says the person was here: their character, or the plain
  /// word for an appearance as themselves.
  String characterLabel(LocalizationService t) =>
      isSelf ? t.t('self') : character;

  /// TMDb writes "Self", "Self - Host" and so on when the person is on screen
  /// as themselves - a talk-show guest, an interview, a documentary about them.
  /// That is not a role, and it must never outrank one.
  bool get isSelf => character.toLowerCase().startsWith('self');

  /// Talk shows, reality and news: television the person appeared on, as
  /// opposed to a series they acted in.
  bool get isTvProgramme =>
      type == MediaType.tv && genreIds.any((g) => g == 10767 || g == 10764 || g == 10763);

  int? get releaseYear => int.tryParse(year ?? '');

  /// A rating only counts once enough people have voted on it, the same bar the
  /// rest of the app uses before it shows a score.
  bool get hasRating => voteCount >= 10;
}

/// How a filmography is ordered. Missing dates and missing ratings go to the
/// end of the list rather than dropping the credit out of it.
enum CreditSort { newest, topRated, popular }

/// What a filmography is narrowed to. Animation comes from the credit's own
/// genre; TMDb has no theatre category, so there is nothing to offer for plays.
enum CreditFilter { all, movies, series, tvProgrammes, animation }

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
  const PersonCredits({
    required this.person,
    this.acting = const [],
    this.crew = const [],
    this.self = const [],
  });

  final Person person;
  final List<Credit> acting;
  final List<Credit> crew;

  /// Appearances as themselves - a talk-show guest, an interview, a
  /// documentary about them. Not a role, so it gets its own group rather than
  /// sitting at the end of the acting list and breaking its order.
  final List<Credit> self;

  bool get isEmpty => acting.isEmpty && crew.isEmpty && self.isEmpty;

  /// Newest first, because that is how people read a filmography.
  static List<Credit> byYearDescending(Iterable<Credit> credits) {
    final list = credits.toList();
    list.sort((a, b) => (b.year ?? '0').compareTo(a.year ?? '0'));
    return list;
  }

  /// What a person is known for, not what they are in next.
  ///
  /// A filmography sorted by year leads with whatever has not come out yet, so
  /// the first cells of the page were unreleased titles with no rating and no
  /// poster. Released titles with real votes come first, most popular first;
  /// anything else follows, so a page never opens on a placeholder card.
  static List<Credit> knownForOrder(Iterable<Credit> credits, {int? thisYear}) {
    final year = thisYear ?? DateTime.now().year;
    final list = credits.toList();
    bool released(Credit c) {
      final y = int.tryParse(c.year ?? '');
      return y != null && y <= year;
    }

    bool hasVotes(Credit c) => c.voteCount >= 10;

    int rank(Credit c) {
      if (released(c) && hasVotes(c) && c.posterPath != null) return 0;
      if (released(c) && hasVotes(c)) return 1;
      if (released(c) && c.posterPath != null) return 2;
      if (released(c)) return 3;
      return 4;
    }

    list.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      final byPopularity = b.popularity.compareTo(a.popularity);
      if (byPopularity != 0) return byPopularity;
      final byVotes = b.voteCount.compareTo(a.voteCount);
      if (byVotes != 0) return byVotes;
      return (b.year ?? '0').compareTo(a.year ?? '0');
    });
    return list;
  }

  /// The credits a filter keeps, in the order asked for.
  static List<Credit> arrange(
    Iterable<Credit> credits, {
    CreditFilter filter = CreditFilter.all,
    CreditSort sort = CreditSort.newest,
  }) {
    final list = credits.where((c) {
      switch (filter) {
        case CreditFilter.all:
          return true;
        case CreditFilter.movies:
          return c.type == MediaType.movie;
        case CreditFilter.series:
          return c.type == MediaType.tv && !c.isTvProgramme;
        case CreditFilter.tvProgrammes:
          return c.isTvProgramme;
        case CreditFilter.animation:
          return c.isAnimation;
      }
    }).toList();

    list.sort((a, b) {
      switch (sort) {
        case CreditSort.newest:
          final ay = a.releaseYear, by = b.releaseYear;
          if (ay == null && by == null) return b.voteCount.compareTo(a.voteCount);
          if (ay == null) return 1;
          if (by == null) return -1;
          if (ay != by) return by.compareTo(ay);
          return b.voteCount.compareTo(a.voteCount);
        case CreditSort.topRated:
          final ar = a.hasRating, br = b.hasRating;
          if (!ar && !br) return b.voteCount.compareTo(a.voteCount);
          if (!ar) return 1;
          if (!br) return -1;
          final byScore = b.voteAverage.compareTo(a.voteAverage);
          if (byScore != 0) return byScore;
          return b.voteCount.compareTo(a.voteCount);
        case CreditSort.popular:
          final byPop = b.popularity.compareTo(a.popularity);
          if (byPop != 0) return byPop;
          return b.voteCount.compareTo(a.voteCount);
      }
    });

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

    final allCast = dedupe(cast);
    return PersonCredits(
      person: person,
      acting: knownForOrder(allCast.where((c) => !c.isSelf)),
      crew: knownForOrder(dedupe(crew)),
      self: knownForOrder(allCast.where((c) => c.isSelf)),
    );
  }
}
