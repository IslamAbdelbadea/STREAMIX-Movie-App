/// TMDb genre ids, in one place so the UI never invents a filter.
library;

class Genre {
  const Genre(this.id, this.label);

  final int id;
  final String label;
}

abstract class Genres {
  static const Map<int, String> byId = {
    28: 'Action',
    12: 'Adventure',
    16: 'Animation',
    35: 'Comedy',
    80: 'Crime',
    99: 'Documentary',
    18: 'Drama',
    10751: 'Family',
    14: 'Fantasy',
    36: 'History',
    27: 'Horror',
    10402: 'Music',
    9648: 'Mystery',
    10749: 'Romance',
    878: 'Science Fiction',
    10770: 'TV Movie',
    53: 'Thriller',
    10752: 'War',
    37: 'Western',
  };

  /// Every category offered in Browse. Each one maps to a real TMDb genre id.
  static const List<Genre> browse = [
    Genre(28, 'Action'),
    Genre(12, 'Adventure'),
    Genre(16, 'Animation'),
    Genre(35, 'Comedy'),
    Genre(80, 'Crime'),
    Genre(99, 'Documentary'),
    Genre(18, 'Drama'),
    Genre(10751, 'Family'),
    Genre(14, 'Fantasy'),
    Genre(36, 'History'),
    Genre(27, 'Horror'),
    Genre(10402, 'Music'),
    Genre(9648, 'Mystery'),
    Genre(10749, 'Romance'),
    Genre(878, 'Sci-Fi'),
    Genre(53, 'Thriller'),
    Genre(10752, 'War'),
    Genre(37, 'Western'),
  ];

  static String name(int id) => byId[id] ?? '';

  static List<String> names(List<int> ids) => ids.map(name).where((n) => n.isNotEmpty).toList();
}
