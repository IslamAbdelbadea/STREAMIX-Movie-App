import 'movie.dart';

/// One page of a paginated TMDb list.
class PagedMovies {
  const PagedMovies({
    required this.movies,
    required this.page,
    required this.totalPages,
    required this.totalResults,
  });

  const PagedMovies.empty()
      : movies = const [],
        page = 1,
        totalPages = 0,
        totalResults = 0;

  final List<Movie> movies;
  final int page;
  final int totalPages;
  final int totalResults;

  bool get hasMore => page < totalPages;

  PagedMovies copyWith({
    List<Movie>? movies,
    int? page,
    int? totalPages,
    int? totalResults,
  }) =>
      PagedMovies(
        movies: movies ?? this.movies,
        page: page ?? this.page,
        totalPages: totalPages ?? this.totalPages,
        totalResults: totalResults ?? this.totalResults,
      );

  factory PagedMovies.fromJson(Map<String, dynamic> json) {
    final results = (json['results'] as List?) ?? const [];
    return PagedMovies(
      movies: results
          .whereType<Map<String, dynamic>>()
          .map(Movie.fromJson)
          .where((m) => m.id > 0)
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
      totalResults: (json['total_results'] as num?)?.toInt() ?? results.length,
    );
  }
}
