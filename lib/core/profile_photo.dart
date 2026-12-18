import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The person's own profile photo, picked from the gallery.
///
/// Stored as a small base64 image in preferences rather than a file path: the
/// app runs on the phone and in a browser, and a path means nothing on the
/// other platform. The picker already shrinks the picture before it gets here,
/// so what is stored stays in the tens of kilobytes.
///
/// The emoji presets are still the fallback: a photo is an upgrade, not a
/// requirement, and a person with no photo keeps the avatar they had.
class ProfilePhoto {
  ProfilePhoto._();

  static final ProfilePhoto instance = ProfilePhoto._();

  static const String key = 'avatar_photo';

  /// Null means no photo, and the preset avatar shows instead.
  final ValueNotifier<Uint8List?> notifier = ValueNotifier<Uint8List?>(null);

  SharedPreferences? _prefs;

  Uint8List? get bytes => notifier.value;

  bool get hasPhoto => notifier.value != null;

  Future<void> load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final stored = _prefs?.getString(key);
      if (stored == null || stored.isEmpty) return;
      notifier.value = base64Decode(stored);
    } catch (error) {
      debugPrint('Profile photo was not read: $error');
    }
  }

  /// Opens the gallery. Returns false when the person backs out or the picker
  /// is unavailable, so the caller can stay quiet rather than claim a change.
  Future<bool> pickFromGallery() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return false;
      final data = await picked.readAsBytes();
      if (data.isEmpty) return false;
      await save(data);
      return true;
    } catch (error) {
      debugPrint('Profile photo was not picked: $error');
      return false;
    }
  }

  Future<void> save(Uint8List data) async {
    notifier.value = data;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setString(key, base64Encode(data));
    } catch (error) {
      debugPrint('Profile photo was not saved: $error');
    }
  }

  Future<void> clear() async {
    notifier.value = null;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.remove(key);
    } catch (error) {
      debugPrint('Profile photo was not removed: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    notifier.value = null;
    _prefs = null;
  }
}
