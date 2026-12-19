import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive.dart';

/// Whether the navigation rail shows its labels.
///
/// Left unset, the rail follows the window: a small one gets icons only, a wide
/// one gets the labelled rail. Once someone collapses or expands the rail
/// themselves, that choice wins over the window on every screen size and is
/// remembered across launches, so a rail collapsed on a desktop stays collapsed
/// the next time the app opens.
class RailPreferenceService {
  static final RailPreferenceService _instance =
      RailPreferenceService._internal();

  factory RailPreferenceService() => _instance;

  RailPreferenceService._internal();

  static const String _key = 'rail_expanded';

  /// null means nobody has chosen yet, so the window decides.
  final ValueNotifier<bool?> _expanded = ValueNotifier<bool?>(null);
  SharedPreferences? _prefs;

  ValueNotifier<bool?> get notifier => _expanded;

  /// The choice someone made, or null if they have not made one.
  bool? get choice => _expanded.value;

  /// What the rail should do at this window size: the choice if there is one,
  /// otherwise the width rule.
  bool isExpanded(WindowSize size) => _expanded.value ?? size.isExpanded;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final stored = _prefs?.getBool(_key);
      if (stored != null) _expanded.value = stored;
    } catch (error) {
      debugPrint('Rail preference was not read: $error');
    }
  }

  Future<void> setExpanded(bool value) async {
    if (_expanded.value != value) _expanded.value = value;
    try {
      // Opening the store lazily means a failed init still keeps the choice
      // for this session.
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (error) {
      debugPrint('Rail preference was not saved: $error');
    }
  }

  /// Back to following the window, for tests that share a process.
  @visibleForTesting
  void resetForTesting() {
    _expanded.value = null;
    _prefs = null;
  }
}
