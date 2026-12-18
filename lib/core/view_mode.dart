import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How a collection of films is drawn: poster tiles in a grid, or one film per
/// row with its title, year and a line of its overview.
enum CollectionView { grid, list }

/// One layout choice for the whole app, so the posters do not change shape
/// between the search results, a genre and the watchlist.
class ViewModeService {
  static final ViewModeService _instance = ViewModeService._internal();

  factory ViewModeService() => _instance;

  ViewModeService._internal();

  static const String _key = 'collection_view';

  final ValueNotifier<CollectionView> _view = ValueNotifier(CollectionView.grid);
  SharedPreferences? _prefs;

  ValueNotifier<CollectionView> get notifier => _view;

  CollectionView get view => _view.value;

  bool get isList => _view.value == CollectionView.list;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      if (_prefs?.getString(_key) == 'list') {
        _view.value = CollectionView.list;
      }
    } catch (error) {
      debugPrint('Layout preference was not read: $error');
    }
  }

  Future<void> set(CollectionView view) async {
    if (_view.value != view) _view.value = view;
    try {
      // Opening the store lazily means a failed init still keeps the choice.
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setString(_key, view == CollectionView.list ? 'list' : 'grid');
    } catch (error) {
      // The choice still holds for this session; only the memory of it is lost.
      debugPrint('Layout preference was not saved: $error');
    }
  }

  Future<void> toggle() =>
      set(isList ? CollectionView.grid : CollectionView.list);

  /// Back to the default, for tests that share a process.
  @visibleForTesting
  void resetForTesting() {
    _view.value = CollectionView.grid;
    _prefs = null;
  }
}
