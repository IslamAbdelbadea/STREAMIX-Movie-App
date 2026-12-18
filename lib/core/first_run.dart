import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the app has shown its first-run sign-up screen yet.
///
/// Onboarding ends in an account screen with a guest option underneath, so a
/// new person sees what an account is for. After that first visit the app opens
/// straight into browsing: the screen is an introduction, not a gate.
class FirstRun {
  static const String seenKey = 'first_run_auth_seen';

  static Future<bool> seen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(seenKey) ?? false;
    } catch (error) {
      debugPrint('First-run flag was not read: $error');
      // Failing open: an unknown state must never trap someone on a screen.
      return true;
    }
  }

  static Future<void> markSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(seenKey, true);
    } catch (error) {
      debugPrint('First-run flag was not saved: $error');
    }
  }
}
