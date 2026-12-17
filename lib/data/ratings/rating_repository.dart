import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ratings the recommendation model learns from.
///
/// Kept on the device only: no account, no network, no upload. Ratings are
/// stored against the TMDb id because that is the id the app can show; the
/// recommender maps them to its own item ids when it scores.
class RatingRepository extends ChangeNotifier {
  RatingRepository._();

  static final RatingRepository instance = RatingRepository._();

  static const String _prefsKey = 'movie_ratings';
  static const String _titlesKey = 'movie_rating_titles';
  static const int minStars = 1;
  static const int maxStars = 5;

  /// How many ratings before recommendations are worth showing at all.
  static const int minimumForRecommendations = 3;

  final Map<int, int> _ratings = {};
  final Map<int, String> _titles = {};
  SharedPreferences? _prefs;
  bool _loaded = false;

  bool get isLoaded => _loaded;
  int get count => _ratings.length;
  Map<int, int> get ratings => Map.unmodifiable(_ratings);

  /// Titles of the rated films, so a recommendation can name the film it came from.
  Map<int, String> get titles => Map.unmodifiable(_titles);
  List<int> get ratedMovieIds => _ratings.keys.toList();

  bool get canRecommend => _ratings.length >= minimumForRecommendations;

  int? ratingFor(int tmdbId) => _ratings[tmdbId];

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs?.getString(_prefsKey);
    _ratings.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          final id = int.tryParse(key);
          final stars = value is num ? value.toInt() : int.tryParse('$value');
          if (id != null && stars != null && stars >= minStars && stars <= maxStars) {
            _ratings[id] = stars;
          }
        });
      } catch (error) {
        debugPrint('Stored ratings could not be read: $error');
      }
    }
    final titlesRaw = _prefs?.getString(_titlesKey);
    if (titlesRaw != null && titlesRaw.isNotEmpty) {
      try {
        final decoded = json.decode(titlesRaw) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          final id = int.tryParse(key);
          if (id != null && value is String && value.isNotEmpty) _titles[id] = value;
        });
      } catch (error) {
        debugPrint('Stored rating titles could not be read: $error');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// Sets a rating. Tapping the same star again removes it, so a mis-tap is
  /// one tap away from undone.
  Future<void> setRating(int tmdbId, int stars, {String? title}) async {
    final clamped = stars.clamp(minStars, maxStars);
    if (title != null && title.isNotEmpty) _titles[tmdbId] = title;
    if (_ratings[tmdbId] == clamped) {
      _ratings.remove(tmdbId);
    } else {
      _ratings[tmdbId] = clamped;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> clearRating(int tmdbId) async {
    if (_ratings.remove(tmdbId) == null) return;
    notifyListeners();
    await _persist();
  }

  Future<void> clearAll() async {
    if (_ratings.isEmpty) return;
    _ratings.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    _prefs ??= await SharedPreferences.getInstance();
    final encoded = json.encode(_ratings.map((key, value) => MapEntry('$key', value)));
    await _prefs!.setString(_prefsKey, encoded);
    final titles = json.encode(_titles.map((key, value) => MapEntry('$key', value)));
    await _prefs!.setString(_titlesKey, titles);
  }
}
