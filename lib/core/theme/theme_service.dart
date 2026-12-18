import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

class ThemeService {
  static final ThemeService _instance = ThemeService._internal();

  factory ThemeService() => _instance;

  ThemeService._internal();

  late SharedPreferences _prefs;
  bool _isDarkMode = true;
  late ValueNotifier<bool> _themeNotifier = ValueNotifier(true);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _isDarkMode = _prefs.getBool('isDarkMode') ?? true;
    _themeNotifier = ValueNotifier(_isDarkMode);
  }

  bool get isDarkMode => _isDarkMode;

  ValueNotifier<bool> get themeNotifier => _themeNotifier;

  Future<void> setDarkMode(bool isDark) async {
    if (_isDarkMode != isDark) {
      _isDarkMode = isDark;
      _themeNotifier.value = isDark;
    }
    try {
      await _prefs.setBool('isDarkMode', isDark);
    } catch (error) {
      debugPrint('Theme preference was not saved: $error');
    }
  }

  ThemeData getTheme() => _isDarkMode
      ? AppTheme.dark(arabic: isArabicLocale)
      : AppTheme.light(arabic: isArabicLocale);
}
