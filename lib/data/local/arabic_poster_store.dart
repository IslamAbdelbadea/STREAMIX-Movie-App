import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Arabic poster path for each film the app has learned one for.
///
/// TMDb's list endpoints return one poster in one language, so whether a film
/// has an Arabic poster is only knowable by asking for that film's images. That
/// answer never changes, so it is kept on the phone permanently: a film learned
/// once costs nothing on the next launch, and a film TMDb has no Arabic poster
/// for is not asked about again.
///
/// A failed request is not stored. "TMDb has none" and "the network was down"
/// look the same to the caller, and remembering a network failure would leave a
/// film on its default poster for good.
class ArabicPosterStore {
  ArabicPosterStore._();

  static final ArabicPosterStore instance = ArabicPosterStore._();

  static const String _key = 'arabic_posters';

  SharedPreferences? _prefs;
  final Map<int, String?> _paths = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// The path already known for a film. Null means either "no Arabic poster"
  /// or "not asked yet"; [knows] tells the two apart.
  String? pathFor(int tmdbId) => _paths[tmdbId];

  bool knows(int tmdbId) => _paths.containsKey(tmdbId);

  int get knownCount => _paths.length;

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs?.getString(_key);
      _paths.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = json.decode(raw);
        if (decoded is Map<String, dynamic>) {
          decoded.forEach((key, value) {
            final id = int.tryParse(key);
            if (id == null) return;
            _paths[id] = value is String && value.isNotEmpty ? value : null;
          });
        }
      }
    } catch (error) {
      debugPrint('Arabic posters could not be read: $error');
    }
    _loaded = true;
  }

  /// Remembers the answer for one film. A null path is remembered too: it means
  /// TMDb holds no Arabic poster, which is worth not asking about again.
  Future<void> remember(int tmdbId, String? path) async {
    if (tmdbId <= 0) return;
    if (_paths.containsKey(tmdbId) && _paths[tmdbId] == path) return;
    _paths[tmdbId] = path;
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      final encoded = json.encode(
        _paths.map((key, value) => MapEntry('$key', value ?? '')),
      );
      await prefs.setString(_key, encoded);
    } catch (error) {
      // The answers still hold for this session; only the memory of them is lost.
      debugPrint('Arabic posters could not be saved: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _prefs = null;
    _paths.clear();
    _loaded = false;
  }
}
