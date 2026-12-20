/// What someone asked the assistant for, before any film is looked up.
///
/// The assistant has no language model behind it and does not pretend to. It
/// reads a sentence for the few things TMDb can actually answer - a genre, a
/// year or a decade, how long the person has, a film to be like, or a request
/// to be surprised - and everything else is left unread rather than guessed at.
class AssistantIntent {
  const AssistantIntent({
    this.genres = const <int>{},
    this.yearFrom,
    this.yearTo,
    this.maxRuntime,
    this.likeTitle,
    this.surprise = false,
  });

  /// TMDb genre ids, in the order the words appeared.
  final Set<int> genres;
  final int? yearFrom;
  final int? yearTo;

  /// Minutes. "under two hours" is 120.
  final int? maxRuntime;

  /// A film named as an example: "something like Inception".
  final String? likeTitle;

  final bool surprise;

  bool get isEmpty =>
      genres.isEmpty &&
      yearFrom == null &&
      yearTo == null &&
      maxRuntime == null &&
      likeTitle == null &&
      !surprise;
}

/// The words that mean a genre, in both languages. TMDb genre ids, so the
/// parse lands straight on the query the rest of the app already uses.
const Map<String, int> _genreWords = {
  // Action
  'action': 28, 'أكشن': 28, 'اكشن': 28, 'حركة': 28,
  // Adventure
  'adventure': 12, 'مغامرة': 12, 'مغامرات': 12,
  // Animation
  'animation': 16, 'animated': 16, 'أنيميشن': 16, 'انيميشن': 16, 'كرتون': 16,
  // Comedy
  'comedy': 35, 'funny': 35, 'كوميدي': 35, 'كوميديا': 35, 'مضحك': 35, 'مضحكة': 35,
  // Crime
  'crime': 80, 'جريمة': 80, 'جرائم': 80,
  // Documentary
  'documentary': 99, 'وثائقي': 99, 'وثائقية': 99,
  // Drama
  'drama': 18, 'دراما': 18,
  // Family
  'family': 10751, 'عائلي': 10751, 'عائلية': 10751,
  // Fantasy
  'fantasy': 14, 'فانتازيا': 14, 'خيال': 14,
  // History
  'history': 36, 'historical': 36, 'تاريخي': 36,
  // Horror
  'horror': 27, 'scary': 27, 'رعب': 27, 'مرعب': 27,
  // Music
  'music': 10402, 'musical': 10402, 'موسيقي': 10402, 'موسيقى': 10402,
  // Mystery
  'mystery': 9648, 'غموض': 9648, 'لغز': 9648,
  // Romance
  'romance': 10749, 'romantic': 10749, 'رومانسي': 10749, 'رومانسية': 10749,
  // Science fiction
  'sci-fi': 878, 'scifi': 878, 'science fiction': 878,
  'خيال علمي': 878, 'علمي': 878,
  // Thriller
  'thriller': 53, 'suspense': 53, 'إثارة': 53, 'اثارة': 53, 'تشويق': 53,
  // War
  'war': 10752, 'حربي': 10752, 'حرب': 10752,
  // Western
  'western': 37, 'غربي': 37,
};

/// Decades, as ranges. Written out because "the nineties" is not a number.
const Map<String, List<int>> _decades = {
  'الستينات': [1960, 1969], 'ستينات': [1960, 1969], 'sixties': [1960, 1969], '60s': [1960, 1969],
  'السبعينات': [1970, 1979], 'سبعينات': [1970, 1979], 'seventies': [1970, 1979], '70s': [1970, 1979],
  'الثمانينات': [1980, 1989], 'ثمانينات': [1980, 1989], 'eighties': [1980, 1989], '80s': [1980, 1989],
  'التسعينات': [1990, 1999], 'تسعينات': [1990, 1999], 'nineties': [1990, 1999], '90s': [1990, 1999],
  'الألفينات': [2000, 2009], 'الالفينات': [2000, 2009], 'الفينات': [2000, 2009],
  'noughties': [2000, 2009], '2000s': [2000, 2009],
  'العشرينات': [2010, 2019], 'العشرية': [2010, 2019], '2010s': [2010, 2019],
};

const List<String> _surpriseWords = [
  'فاجئني', 'مفاجأة', 'مفاجاه', 'أي حاجة', 'اي حاجه', 'اي حاجة', 'أي فيلم',
  'surprise me', 'surprise', 'anything', 'random', 'whatever',
];

const List<String> _likeWords = [
  'زي', 'زى', 'مثل', 'شبه', 'على غرار', 'like', 'similar to', 'something like',
];

/// Arabic is written with optional diacritics and with letter shapes that vary
/// by keyboard. Normalising first means one lexicon covers both spellings.
String _normalise(String text) {
  var out = text.toLowerCase();
  const marks = ['\u064B', '\u064C', '\u064D', '\u064E', '\u064F', '\u0650', '\u0651', '\u0652'];
  for (final mark in marks) {
    out = out.replaceAll(mark, '');
  }
  return out
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
}

/// One word as a pattern that only matches the whole word.
///
/// Built once, not per sentence: a unicode word-boundary regex is not cheap to
/// compile, and compiling fifty of them for every message made a chat reply
/// take seconds on the device. Same behaviour, paid for once.
class _WordPattern {
  _WordPattern(this.word, this.value)
      : pattern = RegExp(
          '(^|[^\\p{L}])${RegExp.escape(_normalise(word))}([^\\p{L}]|\$)',
          unicode: true,
        );

  final String word;
  final int value;
  final RegExp pattern;
}

final List<_WordPattern> _genrePatterns = [
  for (final entry in _genreWords.entries) _WordPattern(entry.key, entry.value),
];

final List<RegExp> _surprisePatterns = [
  for (final word in _surpriseWords) _WordPattern(word, 0).pattern,
];

final RegExp _likePattern = RegExp(
  '(?:^|[^\\p{L}])(${_likeWords.map((w) => RegExp.escape(_normalise(w))).join('|')})'
  '[^\\p{L}]+(.+)\$',
  unicode: true,
);

/// Reads a sentence into the few things that can be answered.
AssistantIntent parseAssistantIntent(String text) {
  final source = _normalise(text);
  final genres = <int>{};

  for (final entry in _genrePatterns) {
    if (entry.pattern.hasMatch(source)) genres.add(entry.value);
  }

  int? yearFrom;
  int? yearTo;

  for (final entry in _decades.entries) {
    if (source.contains(_normalise(entry.key))) {
      yearFrom = entry.value[0];
      yearTo = entry.value[1];
      break;
    }
  }

  // "after 2010", "before 2000", or a year on its own.
  final yearMatch = RegExp(r'\b(19|20)\d{2}\b').firstMatch(source);
  if (yearMatch != null) {
    final year = int.parse(yearMatch.group(0)!);
    final before = RegExp('(قبل|before|older than|قبل من)').hasMatch(source);
    final after = RegExp('(بعد|after|since|من)').hasMatch(source);
    if (before) {
      yearTo = year;
      yearFrom = null;
    } else if (after) {
      yearFrom = year;
      yearTo = null;
    } else if (yearFrom == null) {
      yearFrom = year;
      yearTo = year;
    }
  }

  int? maxRuntime;
  final minutes = RegExp(r'(\d+)\s*(دقيق|دقايق|دقائق|min|mins|minute|minutes)')
      .firstMatch(source);
  final hours = RegExp(r'(\d+)\s*(ساع|ساعات|hour|hours|hrs|hr)')
      .firstMatch(source);
  if (minutes != null) {
    maxRuntime = int.parse(minutes.group(1)!);
  } else if (hours != null) {
    maxRuntime = int.parse(hours.group(1)!) * 60;
  } else if (source.contains('ساعتين') || source.contains('two hours')) {
    maxRuntime = 120;
  } else if (source.contains('نص ساعه') || source.contains('half an hour')) {
    maxRuntime = 30;
  }

  // The words have to stand alone: "زي" sits inside "ازيك", and reading that
  // as "a film like ..." is how an assistant starts answering a greeting with
  // a film.
  String? likeTitle;
  final likeMatch = _likePattern.firstMatch(source);
  if (likeMatch != null) {
    // Dart's Match does not expose where a group starts, so the remainder is
    // located in the normalised copy and mapped back to the original.
    final start = _mapNormalisedIndex(text, source.indexOf(likeMatch.group(2)!));
    final rest = text.substring(start).replaceAll(RegExp(r'^[:\s,،-]+'), '').trim();
    // "like" has to introduce something; a bare word is not a film.
    if (rest.length >= 2) likeTitle = rest;
  }

  final surprise = _surprisePatterns.any((pattern) => pattern.hasMatch(source));

  return AssistantIntent(
    genres: genres,
    yearFrom: yearFrom,
    yearTo: yearTo,
    maxRuntime: maxRuntime,
    likeTitle: likeTitle,
    surprise: surprise,
  );
}

/// Normalising can change a string's length (diacritics are removed one for
/// one, but a ligature is not), so an index in the normalised copy is mapped
/// back by walking both strings.
int _mapNormalisedIndex(String original, int normalisedIndex) {
  var normalised = 0;
  for (var i = 0; i < original.length; i++) {
    if (normalised >= normalisedIndex) return i;
    normalised += _normalise(original[i]).length;
  }
  return original.length;
}
