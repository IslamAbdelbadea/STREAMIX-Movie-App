/// Build-time and runtime configuration for the TMDb API.
///
/// The API key is supplied with `--dart-define=TMDB_API_KEY=your_key`.
/// Nothing secret is committed to the repository.
library;

class ApiConfig {
  ApiConfig._();

  static const String _buildTimeKey = String.fromEnvironment('TMDB_API_KEY');
  static String _runtimeKey = '';

  /// Allows tests and local runs to inject a key without rebuilding.
  static void setRuntimeKey(String key) => _runtimeKey = key.trim();

  static String get tmdbApiKey => _buildTimeKey.isNotEmpty ? _buildTimeKey : _runtimeKey;

  static bool get hasApiKey => tmdbApiKey.isNotEmpty;

  static const String tmdbBaseUrl = 'https://api.themoviedb.org/3';
  static const String tmdbImageBase = 'https://image.tmdb.org/t/p';
  static const String tmdbSiteUrl = 'https://www.themoviedb.org';

  static const Duration requestTimeout = Duration(seconds: 15);
  static const Duration listCacheTtl = Duration(minutes: 30);
  static const Duration detailCacheTtl = Duration(hours: 12);

  static const int searchDebounceMs = 450;
  static const int pageSize = 20;

  /// Genre rows shown on the home feed, in order.
  static const List<int> homeGenreIds = [28, 35, 18, 27, 878];
}
