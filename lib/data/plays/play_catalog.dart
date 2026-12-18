/// The plays the app offers before anyone searches.
///
/// TMDb has no theatre category, so this is a short list of well-known plays
/// that TMDb does hold, checked one by one against the API. A search covers
/// the rest.
class PlayCatalog {
  PlayCatalog._();

  /// The word TMDb uses in the Arabic titles of the plays it has.
  static const String term = 'مسرحية';

  static const List<int> ids = [
    57004, // مدرسة المشاغبين (1973)
    56334, // مسرحية العيال كبرت (1979)
    187302, // مسرحية المتزوجون (1976)
    327312, // مسرحية ريا وسكينة (1982)
    183445, // مسرحية باي باي لندن (1982)
    352975, // مسرحية سيف العرب (1992)
    223850, // مسرحية الطرطنجي (2011)
    1191809, // عودة مدرسة المشاغبين (2002)
  ];
}
