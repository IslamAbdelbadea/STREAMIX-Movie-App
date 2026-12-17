import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tmdb/tmdb_client.dart';

/// On-device caches the person can clear from Settings.
class AppCache {
  AppCache._();

  static const String imageCacheName = 'streamix_images';

  static final CacheManager imageCache = CacheManager(
    Config(
      imageCacheName,
      stalePeriod: const Duration(days: 14),
      maxNrOfCacheObjects: 600,
    ),
  );

  static Future<void> clearAll() async {
    await clearMovieData();
    try {
      await imageCache.emptyCache();
    } catch (_) {
      // Nothing cached yet.
    }
  }

  /// Clears cached TMDb responses but keeps downloaded artwork.
  static Future<void> clearMovieData() async {
    await TmdbClient.clearCache();
    final prefs = await SharedPreferences.getInstance();
    final stale = prefs.getKeys().where((key) => key.startsWith('movie_json_')).toList();
    for (final key in stale) {
      await prefs.remove(key);
    }
  }
}
