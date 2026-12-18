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

  /// Arabic names for the same ids, so a row heading is never half-translated.
  static const Map<int, String> byIdArabic = {
    28: 'أكشن',
    12: 'مغامرة',
    16: 'أنيميشن',
    35: 'كوميدي',
    80: 'جريمة',
    99: 'وثائقي',
    18: 'دراما',
    10751: 'عائلي',
    14: 'فانتازيا',
    36: 'تاريخي',
    27: 'رعب',
    10402: 'موسيقى',
    9648: 'غموض',
    10749: 'رومانسي',
    878: 'خيال علمي',
    10770: 'فيلم تلفزيوني',
    53: 'إثارة',
    10752: 'حربي',
    37: 'غربي',
  };

  static String name(int id) => byId[id] ?? '';

  /// The genre as the app should show it right now.
  static String localizedName(int id, {required bool arabic}) {
    if (arabic) {
      final arabicName = byIdArabic[id];
      if (arabicName != null && arabicName.isNotEmpty) return arabicName;
    }
    return name(id);
  }

  /// Category labels for Browse, localised.
  static List<Genre> browseFor({required bool arabic}) => [
        for (final genre in browse)
          Genre(genre.id, arabic ? (byIdArabic[genre.id] ?? genre.label) : genre.label),
      ];

  static List<String> names(List<int> ids, {bool arabic = false}) =>
      ids.map((id) => localizedName(id, arabic: arabic)).where((n) => n.isNotEmpty).toList();
}
