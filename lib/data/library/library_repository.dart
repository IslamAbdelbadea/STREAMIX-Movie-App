import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/movie.dart';

/// One place for the person's watchlist, favourites and watch history.
///
/// SharedPreferences is the source the UI reads, so the lists work instantly,
/// offline and without an account. When someone is signed in, every change is
/// mirrored to Firestore with `arrayUnion`/`arrayRemove`, which cannot race
/// with a second device the way a read-modify-write can.
/// The three lists a person keeps.
enum LibraryList { watchlist, favorites, history }

class LibraryRepository extends ChangeNotifier {
  LibraryRepository._();

  static final LibraryRepository instance = LibraryRepository._();

  static const String _watchlistKey = 'watchlist';
  static const String _favoritesKey = 'favorites';
  static const String _historyKey = 'history';

  final Set<int> _watchlist = {};
  final Set<int> _favorites = {};
  final List<int> _history = [];
  final Map<int, Movie> _movies = {};

  SharedPreferences? _prefs;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Firebase is optional: the app runs without it, so reading the current user
  /// must not throw when the app never started.
  String? get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  List<int> get watchlistIds => _watchlist.toList();
  List<int> get favoriteIds => _favorites.toList();
  List<int> get historyIds => List.unmodifiable(_history);

  List<Movie> get watchlist => _moviesFor(_watchlist);
  List<Movie> get favorites => _moviesFor(_favorites);
  List<Movie> get history => _history.map((id) => _movies[id]).whereType<Movie>().toList();

  int get watchlistCount => _watchlist.length;
  int get favoriteCount => _favorites.length;
  int get historyCount => _history.length;

  bool isInWatchlist(int id) => _watchlist.contains(id);
  bool isFavorite(int id) => _favorites.contains(id);

  Movie? movie(int id) => _movies[id];

  List<Movie> _moviesFor(Iterable<int> ids) =>
      ids.map((id) => _movies[id]).whereType<Movie>().toList();

  /// Forgets everything held in memory, so a test starts from a known phone.
  @visibleForTesting
  void reset() {
    _prefs = null;
    _movies.clear();
    _watchlist.clear();
    _favorites.clear();
    _history.clear();
    _loaded = false;
  }

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    _readList(_watchlistKey, (ids) {
      _watchlist
        ..clear()
        ..addAll(ids);
    });
    _readList(_favoritesKey, (ids) {
      _favorites
        ..clear()
        ..addAll(ids);
    });
    _readHistory();
    _readMovies();
    _loaded = true;
    notifyListeners();
  }

  void _readList(String key, void Function(List<int>) apply) {
    final raw = _prefs?.getStringList(key) ?? const <String>[];
    apply(raw.map(int.tryParse).whereType<int>().toList());
  }

  void _readHistory() {
    final raw = _prefs?.getStringList(_historyKey) ?? const <String>[];
    _history
      ..clear()
      ..addAll(raw.map(int.tryParse).whereType<int>());
  }

  /// The ids alone are not enough to draw a poster: after a reload the lists
  /// came back with a count and no artwork, because the film records were only
  /// ever kept in memory. Every saved film is read back from its own record.
  void _readMovies() {
    final ids = <int>{..._watchlist, ..._favorites, ..._history};
    for (final id in ids) {
      if (_movies.containsKey(id)) continue;
      final raw = _prefs?.getString('movie_json_$id');
      if (raw == null) continue;
      try {
        final json = jsonDecode(raw);
        if (json is Map<String, dynamic>) _movies[id] = Movie.fromStoredJson(json);
      } catch (error) {
        debugPrint('Saved film $id could not be read: $error');
      }
    }
  }

  Future<bool> toggleWatchlist(Movie movie) async {
    final added = !_watchlist.contains(movie.id);
    if (added) {
      _watchlist.add(movie.id);
    } else {
      _watchlist.remove(movie.id);
    }
    await _persistMovie(movie);
    await _saveList(_watchlistKey, _watchlist);
    notifyListeners();
    unawaited(_syncToCloud(_watchlistKey, movie, added: added));
    return added;
  }

  Future<bool> toggleFavorite(Movie movie) async {
    final added = !_favorites.contains(movie.id);
    if (added) {
      _favorites.add(movie.id);
    } else {
      _favorites.remove(movie.id);
    }
    await _persistMovie(movie);
    await _saveList(_favoritesKey, _favorites);
    notifyListeners();
    unawaited(_syncToCloud(_favoritesKey, movie, added: added));
    return added;
  }

  /// Which list a bulk change is aimed at.
  Future<void> removeMany(LibraryList list, Iterable<Movie> movies) async {
    final ids = movies.map((m) => m.id).toSet();
    if (ids.isEmpty) return;

    switch (list) {
      case LibraryList.watchlist:
        _watchlist.removeAll(ids);
        await _saveList(_watchlistKey, _watchlist);
      case LibraryList.favorites:
        _favorites.removeAll(ids);
        await _saveList(_favoritesKey, _favorites);
      case LibraryList.history:
        _history.removeWhere(ids.contains);
        final prefs = _prefs ??= await SharedPreferences.getInstance();
        await prefs.setStringList(_historyKey, _history.map((id) => '$id').toList());
    }

    notifyListeners();
    for (final movie in movies) {
      final field = switch (list) {
        LibraryList.watchlist => _watchlistKey,
        LibraryList.favorites => _favoritesKey,
        LibraryList.history => _historyKey,
      };
      unawaited(_syncToCloud(field, movie, added: false));
    }
  }

  /// Puts films back where they were, for undo.
  Future<void> restoreMany(LibraryList list, List<Movie> movies) async {
    if (movies.isEmpty) return;

    switch (list) {
      case LibraryList.watchlist:
        _watchlist.addAll(movies.map((m) => m.id));
        await _saveList(_watchlistKey, _watchlist);
      case LibraryList.favorites:
        _favorites.addAll(movies.map((m) => m.id));
        await _saveList(_favoritesKey, _favorites);
      case LibraryList.history:
        // Restored in the order they were shown, newest first.
        final ids = movies.map((m) => m.id).toList();
        _history.removeWhere(ids.contains);
        _history.insertAll(0, ids);
        final prefs = _prefs ??= await SharedPreferences.getInstance();
        await prefs.setStringList(_historyKey, _history.map((id) => '$id').toList());
    }

    for (final movie in movies) {
      await _persistMovie(movie);
    }
    notifyListeners();
    for (final movie in movies) {
      final field = switch (list) {
        LibraryList.watchlist => _watchlistKey,
        LibraryList.favorites => _favoritesKey,
        LibraryList.history => _historyKey,
      };
      unawaited(_syncToCloud(field, movie, added: true));
    }
  }

  /// Records that a movie was opened. Newest first, capped so it stays useful.
  Future<void> recordOpened(Movie movie) async {
    _history.remove(movie.id);
    _history.insert(0, movie.id);
    if (_history.length > 100) _history.removeRange(100, _history.length);
    await _persistMovie(movie);
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, _history.map((id) => '$id').toList());
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history.clear();
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    notifyListeners();
    final uid = _uid;
    if (uid == null) return;
    try {
      await _userDoc(uid).set({'history': <int>[]}, SetOptions(merge: true));
    } catch (error) {
      debugPrint('History sync skipped: $error');
    }
  }

  /// Pulls the cloud lists once after sign-in so a new device sees them.
  Future<void> syncFromCloud() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final snapshot = await _userDoc(uid).get().timeout(const Duration(seconds: 6));
      final data = snapshot.data();
      if (data == null) return;

      final cloudWatchlist = _ids(data['watchlist']);
      final cloudFavorites = _ids(data['favorites']);
      final cloudHistory = _ids(data['history']);
      final changed = _merge(_watchlist, cloudWatchlist) |
          _merge(_favorites, cloudFavorites) |
          _mergeHistory(cloudHistory);

      if (changed) {
        await _saveList(_watchlistKey, _watchlist);
        await _saveList(_favoritesKey, _favorites);
        await _saveHistory();
        notifyListeners();
      }
      await _hydrateMovies(uid, {...cloudWatchlist, ...cloudFavorites, ...cloudHistory},
          legacy: data['movieData']);
    } catch (error) {
      debugPrint('Library sync skipped: $error');
    }
  }

  bool _merge(Set<int> target, List<int> incoming) {
    final before = target.length;
    target.addAll(incoming);
    return target.length != before;
  }

  /// History is a list, so it merges by appending what the phone does not have
  /// yet, in the order the account holds it.
  bool _mergeHistory(List<int> incoming) {
    var changed = false;
    for (final id in incoming) {
      if (_history.contains(id)) continue;
      _history.add(id);
      changed = true;
    }
    if (_history.length > 100) _history.removeRange(100, _history.length);
    return changed;
  }

  Future<void> _saveHistory() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, _history.map((id) => '$id').toList());
  }

  /// Brings the films behind the ids onto this phone.
  ///
  /// The version before the rebuild kept every film in one map on the account
  /// document; this one keeps a document per film. An account from back then
  /// has ids but no film documents, so the lists drew a count and no posters.
  Future<void> _hydrateMovies(String uid, Set<int> ids, {Object? legacy}) async {
    final missing = ids.where((id) => !_movies.containsKey(id)).toList();
    if (missing.isEmpty) return;

    if (legacy is Map) await adoptStoredRecords(legacy);

    final stillMissing = missing.where((id) => !_movies.containsKey(id)).take(40).toList();
    if (stillMissing.isEmpty) return;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('movies')
          .get()
          .timeout(const Duration(seconds: 8));
      for (final doc in snapshot.docs) {
        final id = int.tryParse(doc.id);
        if (id == null || _movies.containsKey(id)) continue;
        final movie = Movie.fromStoredJson(doc.data());
        _movies[id] = movie;
        await _persistMovie(movie, writeToPrefsOnly: true);
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Library movie sync skipped: $error');
    }
  }

  /// Reads the films an older version kept in one map on the account document,
  /// keyed by film id, with the older field names. Returns how many it added.
  @visibleForTesting
  Future<int> adoptStoredRecords(Map<dynamic, dynamic> records) async {
    var adopted = 0;
    for (final entry in records.entries) {
      final id = int.tryParse('${entry.key}');
      final raw = entry.value;
      if (id == null || raw is! Map) continue;
      if (_movies.containsKey(id)) continue;
      final movie = Movie.fromStoredJson(Map<String, dynamic>.from(raw));
      _movies[id] = movie;
      await _persistMovie(movie, writeToPrefsOnly: true);
      adopted++;
    }
    if (adopted > 0) notifyListeners();
    return adopted;
  }

  List<int> _ids(dynamic value) {
    if (value is! List) return const [];
    return value.map((e) => e is num ? e.toInt() : int.tryParse('$e')).whereType<int>().toList();
  }

  Future<void> _saveList(String key, Set<int> ids) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setStringList(key, ids.map((id) => '$id').toList());
  }

  Future<void> _persistMovie(Movie movie, {bool writeToPrefsOnly = false}) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    if (writeToPrefsOnly && await _keepsSavedRecord(movie, prefs)) return;
    _movies[movie.id] = movie;
    await prefs.setString('movie_json_${movie.id}', jsonEncode(movie.toJson()));
  }

  /// A record coming back from the cloud can be thinner than the one the phone
  /// already holds. Writing it over the saved one is how a list ends up with a
  /// count and no posters, so the fuller record wins.
  Future<bool> _keepsSavedRecord(Movie movie, SharedPreferences prefs) async {
    final saved = _movies[movie.id];
    if (saved != null && isFullerRecord(saved, movie)) return true;
    final raw = prefs.getString('movie_json_${movie.id}');
    if (raw == null) return false;
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic>) return isFullerRecord(Movie.fromStoredJson(json), movie);
    } catch (error) {
      debugPrint('Saved film ${movie.id} could not be read: $error');
    }
    return false;
  }

  /// Whether [existing] carries more of a film than [candidate] does.
  @visibleForTesting
  static bool isFullerRecord(Movie existing, Movie candidate) =>
      _recordWeight(existing) > _recordWeight(candidate);

  static int _recordWeight(Movie movie) =>
      (movie.title.isNotEmpty ? 2 : 0) +
      (movie.posterUrl() != null ? 2 : 0) +
      (movie.overview.isNotEmpty ? 1 : 0) +
      (movie.voteAverage > 0 ? 1 : 0) +
      (movie.releaseDate != null ? 1 : 0);

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  Future<void> _syncToCloud(String field, Movie movie, {required bool added}) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _userDoc(uid).set({
        field: added ? FieldValue.arrayUnion([movie.id]) : FieldValue.arrayRemove([movie.id]),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));

      final movieDoc = _userDoc(uid).collection('movies').doc('${movie.id}');
      if (added) {
        await movieDoc.set(movie.toJson()).timeout(const Duration(seconds: 8));
      } else {
        await movieDoc.delete().timeout(const Duration(seconds: 8));
      }
    } catch (error) {
      // The local list already changed; the cloud catches up next time.
      debugPrint('Library sync failed for $field: $error');
    }
  }
}
