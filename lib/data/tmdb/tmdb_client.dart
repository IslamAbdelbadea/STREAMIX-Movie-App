import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/localization/localization_service.dart';

/// A request that failed in a way the UI should explain to the person.
class TmdbException implements Exception {
  const TmdbException(
    this.message, {
    this.messageKey,
    this.isNetworkIssue = false,
    this.statusCode,
  });

  final String message;

  /// Key the UI can translate; [message] is the English fallback.
  final String? messageKey;
  final bool isNetworkIssue;
  final int? statusCode;

  @override
  String toString() => message;
}

class _CacheEntry {
  _CacheEntry(this.body, this.storedAt);

  final Map<String, dynamic> body;
  final DateTime storedAt;

  bool isFresh(Duration ttl) => DateTime.now().difference(storedAt) < ttl;
}

/// The only place the app talks to TMDb.
///
/// Every response is cached twice: in memory for the session and on disk so a
/// cold start is instant and the app still shows something when offline.
/// Concurrent callers asking for the same thing share one request.
class TmdbClient {
  TmdbClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static final Map<String, _CacheEntry> _memoryCache = {};
  static final Map<String, Future<Map<String, dynamic>>> _inFlight = {};
  static const int _maxAttempts = 3;

  Future<SharedPreferences>? _prefs;

  Future<SharedPreferences> get _preferences => _prefs ??= SharedPreferences.getInstance();

  static String _diskKey(String url) =>
      'tmdb_cache_${base64Url.encode(utf8.encode(url))}';

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    Duration ttl = ApiConfig.listCacheTtl,
  }) async {
    final url = _buildUrl(path, query);
    final cached = _memoryCache[url];
    if (cached != null && cached.isFresh(ttl)) return cached.body;

    final pending = _inFlight[url];
    if (pending != null) return pending;

    final future = _load(url, ttl);
    _inFlight[url] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(url);
    }
  }

  Future<Map<String, dynamic>> _load(String url, Duration ttl) async {
    final disk = await _readDisk(url);
    if (disk != null && disk.isFresh(ttl)) {
      _memoryCache[url] = disk;
      return disk.body;
    }

    try {
      final body = await _fetch(url);
      final entry = _CacheEntry(body, DateTime.now());
      _memoryCache[url] = entry;
      unawaited(_writeDisk(url, entry));
      return body;
    } on TmdbException {
      // A stale copy is better than an error screen.
      if (disk != null) {
        _memoryCache[url] = disk;
        return disk.body;
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fetch(String url) async {
    Object? lastError;

    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      try {
        final response = await _http.get(Uri.parse(url)).timeout(ApiConfig.requestTimeout);

        if (response.statusCode == 200) {
          final decoded = json.decode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) return decoded;
          throw const TmdbException('TMDb returned an unexpected response.', messageKey: 'err_bad_data');
        }

        if (response.statusCode == 401) {
          throw const TmdbException(
            'TMDb rejected the API key. Add a valid key and rebuild.',
            messageKey: 'err_api_key',
            statusCode: 401,
          );
        }

        if (response.statusCode == 404) {
          throw const TmdbException('That movie could not be found.', messageKey: 'err_not_found', statusCode: 404);
        }

        if (response.statusCode == 429) {
          throw const TmdbException(
            'TMDb is rate limiting requests. Try again in a moment.',
            messageKey: 'err_rate_limited',
            statusCode: 429,
          );
        }

        if (response.statusCode >= 500 && attempt < _maxAttempts) {
          await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
          continue;
        }

        throw TmdbException(
          'TMDb is having trouble (error ${response.statusCode}).',
          messageKey: 'err_server',
          statusCode: response.statusCode,
        );
      } on TimeoutException {
        lastError = const TmdbException(
          'The request timed out. Check your connection and try again.',
          messageKey: 'err_timeout',
          isNetworkIssue: true,
        );
      } on http.ClientException catch (error) {
        lastError = TmdbException(
          'No connection to TMDb. ${error.message}',
          messageKey: 'err_offline',
          isNetworkIssue: true,
        );
      } on FormatException {
        throw const TmdbException('TMDb sent data the app could not read.', messageKey: 'err_bad_data');
      }

      if (attempt < _maxAttempts) {
        await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
      }
    }

    if (lastError is TmdbException) throw lastError;
    throw const TmdbException('Could not reach TMDb.', messageKey: 'err_offline', isNetworkIssue: true);
  }

  /// The language parameters every request carries.
  ///
  /// ar-SA rather than bare ar: it is the variant TMDb actually populates.
  /// include_image_language asks for Arabic artwork too, and keeps English and
  /// textless in the list so a film with no Arabic poster still shows one.
  @visibleForTesting
  static Map<String, String> languageParams({required bool arabic}) => {
        'language': arabic ? 'ar-SA' : 'en-US',
        'include_image_language': arabic ? 'ar,en,null' : 'en,null',
      };

  String _buildUrl(String path, Map<String, String>? query) {
    final key = ApiConfig.tmdbApiKey;
    if (key.isEmpty) {
      throw const TmdbException(
        'No TMDb API key is configured. Rebuild with --dart-define=TMDB_API_KEY=your_key.',
        messageKey: 'err_no_key',
      );
    }
    final params = <String, String>{
      'api_key': key,
      ...languageParams(arabic: LocalizationService().isArabic),
      ...?query,
    };
    final uri = Uri.parse('${ApiConfig.tmdbBaseUrl}$path').replace(queryParameters: params);
    return uri.toString();
  }

  Future<_CacheEntry?> _readDisk(String url) async {
    try {
      final prefs = await _preferences;
      final raw = prefs.getString(_diskKey(url));
      if (raw == null) return null;
      final map = json.decode(raw) as Map<String, dynamic>;
      final storedAt = DateTime.fromMillisecondsSinceEpoch((map['t'] as num).toInt());
      final body = map['b'];
      if (body is! Map<String, dynamic>) return null;
      return _CacheEntry(body, storedAt);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeDisk(String url, _CacheEntry entry) async {
    try {
      final prefs = await _preferences;
      await prefs.setString(
        _diskKey(url),
        json.encode({'t': entry.storedAt.millisecondsSinceEpoch, 'b': entry.body}),
      );
    } catch (error) {
      debugPrint('TMDb cache write failed: $error');
    }
  }

  /// Wipes every cached TMDb response (memory and disk).
  static Future<void> clearCache() async {
    _memoryCache.clear();
    _inFlight.clear();
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith('tmdb_cache_')).toList()) {
      await prefs.remove(key);
    }
  }
}
