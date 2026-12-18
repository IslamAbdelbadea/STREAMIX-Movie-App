import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SearchHistoryEntry {
  const SearchHistoryEntry({required this.query, required this.at});

  final String query;
  final DateTime at;

  Map<String, dynamic> toJson() => {'q': query, 't': at.toIso8601String()};

  factory SearchHistoryEntry.fromJson(Map<String, dynamic> json) => SearchHistoryEntry(
        query: (json['q'] ?? '') as String,
        at: DateTime.tryParse((json['t'] ?? '') as String) ?? DateTime.now(),
      );
}

/// Search history, kept on the device and editable one row at a time.
class SearchHistoryRepository extends ChangeNotifier {
  SearchHistoryRepository._();

  static final SearchHistoryRepository instance = SearchHistoryRepository._();

  static const String _prefsKey = 'search_history';
  static const int _maxEntries = 30;

  final List<SearchHistoryEntry> _entries = [];
  SharedPreferences? _prefs;

  List<SearchHistoryEntry> get entries => List.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs?.getString(_prefsKey);
    _entries.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw) as List<dynamic>;
        _entries.addAll(decoded
            .whereType<Map<String, dynamic>>()
            .map(SearchHistoryEntry.fromJson)
            .where((e) => e.query.trim().isNotEmpty));
      } catch (error) {
        debugPrint('Search history could not be read: $error');
      }
    }
    notifyListeners();
  }

  Future<void> add(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _entries.removeWhere((e) => e.query.toLowerCase() == trimmed.toLowerCase());
    _entries.insert(0, SearchHistoryEntry(query: trimmed, at: DateTime.now()));
    if (_entries.length > _maxEntries) _entries.removeRange(_maxEntries, _entries.length);
    notifyListeners();
    await _persist();
  }

  Future<void> remove(String query) async {
    _entries.removeWhere((e) => e.query == query);
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    if (_entries.isEmpty) return;
    _entries.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString(
      _prefsKey,
      json.encode(_entries.map((e) => e.toJson()).toList()),
    );
  }
}
