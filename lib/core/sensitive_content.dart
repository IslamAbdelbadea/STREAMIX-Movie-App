import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rules behind the sensitive-content toggle, kept as pure functions so the
/// policy can be read and tested on its own.
///
/// TMDb's `adult` flag only marks hardcore pornography, so the toggle cannot
/// lean on it alone: a title is also hidden when its age certification or its
/// keywords say it is sexual or sexual-violent content.
class SensitiveContentPolicy {
  const SensitiveContentPolicy._();

  /// Ratings that mean adults only. TMDb stores certifications as free text, so
  /// they are compared upper-cased and trimmed. Films: R, NC-17, X. Series:
  /// TV-MA. Several countries' adult marks are listed because the certification
  /// a title carries depends on where TMDb got it.
  static const Set<String> blockedCertifications = {
    'R',
    'NC-17',
    'X',
    'XXX',
    '18',
    '18+',
    'R18',
    'R18+',
    'TV-MA',
    'MA 15+',
    'VM18',
    'M/18',
    '18A',
  };

  /// Keyword names, lower-cased, matched as whole words inside the keyword.
  /// Keyword ids differ between film and series namespaces, so the names are
  /// what the app matches on.
  static const List<String> blockedKeywords = [
    'sex',
    'sexual content',
    'sexuality',
    'nudity',
    'erotic',
    'eroticism',
    'pornography',
    'pornographic',
    'sexual violence',
    'rape',
    'incest',
    'paedophilia',
    'pedophilia',
    'prostitution',
    'strip club',
  ];

  /// Where a certification is looked for, in order. Egypt first because that is
  /// the app's region; the United States second because TMDb has far more US
  /// certifications than Egyptian ones.
  static const List<String> certificationCountries = ['EG', 'US'];

  static bool blocksCertification(String? certification) {
    if (certification == null) return false;
    final value = certification.trim().toUpperCase();
    if (value.isEmpty) return false;
    return blockedCertifications.contains(value);
  }

  static bool blocksKeyword(String keyword) {
    final name = keyword.trim().toLowerCase();
    if (name.isEmpty) return false;
    for (final blocked in blockedKeywords) {
      if (name == blocked) return true;
      if (name.contains(blocked)) return true;
    }
    return false;
  }

  static bool blocksAnyKeyword(Iterable<String> keywords) =>
      keywords.any(blocksKeyword);
}

/// Whether the sensitive-content filter is on, remembered across restarts.
///
/// It starts off: the app shows everything until the person asks otherwise, so
/// turning the filter on is a choice and never something they have to discover
/// by missing titles.
class SensitiveContentService {
  static final SensitiveContentService _instance = SensitiveContentService._internal();

  factory SensitiveContentService() => _instance;

  SensitiveContentService._internal();

  static const String _key = 'sensitive_content_filter';

  /// The choice a phone has before anyone signs in. Its key is the bare one, so
  /// a choice saved before accounts existed is still the guest one.
  static const String _guest = 'guest';

  final ValueNotifier<bool> _enabled = ValueNotifier<bool>(false);
  SharedPreferences? _prefs;

  /// Whose choice the phone is showing. Two people who sign in on the same
  /// phone must never inherit each other's filter, so an account keeps its own
  /// key and the guest keeps the bare one.
  String _namespace = _guest;

  /// Set in a test to stand in for the signed-in account.
  @visibleForTesting
  String? debugUid;

  ValueNotifier<bool> get notifier => _enabled;

  bool get isEnabled => _enabled.value;

  /// Firebase is optional: the app runs without it, so reading the current user
  /// must not throw when the app never started.
  String? get _uid {
    final debug = debugUid;
    if (debug != null) return debug;
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  String get _storageKey => _namespace == _guest ? _key : '${_key}_$_namespace';

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _namespace = _uid ?? _guest;
      _enabled.value = _prefs?.getBool(_storageKey) ?? false;
    } catch (error) {
      debugPrint('Content filter preference was not read: $error');
    }
    _watchAccount();
  }

  /// The account can change without any screen asking: a session restored at
  /// startup, a sign-out, a sign-in. One listener keeps the choice on the right
  /// person, the same way the library does.
  void _watchAccount() {
    try {
      FirebaseAuth.instance.authStateChanges().listen((_) {
        unawaited(onAccountChanged());
      });
    } catch (error) {
      debugPrint('Account changes are not being watched for the filter: $error');
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (_enabled.value != enabled) _enabled.value = enabled;
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setBool(_storageKey, enabled);
    } catch (error) {
      // The choice still holds for this session; only the memory of it is lost.
      debugPrint('Content filter preference was not saved: $error');
    }
    await _pushToCloud(enabled);
  }

  /// Points the filter at whoever is signed in now, and moves a guest's choice
  /// into the account the first time that account signs in on this phone.
  /// Returns whether the account changed.
  Future<bool> onAccountChanged() async {
    final target = _uid ?? _guest;
    if (target == _namespace) return false;

    final leavingGuest = _namespace == _guest;
    final guestChoice = _enabled.value;
    final guestHadChoice = _prefs?.containsKey(_key) ?? false;
    _namespace = target;

    var value = _prefs?.getBool(_storageKey) ?? false;
    final cloud = await _pullFromCloud();
    if (cloud != null) {
      value = cloud;
    } else if (target != _guest && leavingGuest && guestHadChoice) {
      final flag = '${_key}_guest_moved_$target';
      if (_prefs?.getBool(flag) != true) {
        value = guestChoice;
        await _prefs?.setBool(_storageKey, value);
        await _prefs?.setBool(flag, true);
        // The guest keys are emptied, so a second account can never inherit them.
        await _prefs?.remove(_key);
        await _pushToCloud(value);
      }
    }

    if (_enabled.value != value) _enabled.value = value;
    return true;
  }

  /// The account keeps the choice so it follows the person to another phone.
  Future<void> _pushToCloud(bool enabled) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({_key: enabled, 'updated_at': DateTime.now().toIso8601String()},
              SetOptions(merge: true))
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Content filter upload skipped: $error');
    }
  }

  Future<bool?> _pullFromCloud() async {
    final uid = _uid;
    if (uid == null) return null;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 6));
      final value = snapshot.data()?[_key];
      return value is bool ? value : null;
    } catch (error) {
      debugPrint('Content filter download skipped: $error');
      return null;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _enabled.value = false;
    _prefs = null;
    _namespace = _guest;
    debugUid = null;
  }
}

/// Keeps what is on screen in step with the content filter.
///
/// Switching the filter changes which titles exist for every list in the app,
/// so a screen that already drew its results has to fetch them again instead of
/// waiting for the next query or visit. The screen supplies the refresh; this
/// mixin only wires the listener up and takes it down again.
mixin SensitiveContentAware<T extends StatefulWidget> on State<T> {
  /// Refetch or re-check whatever this screen is showing.
  void onSensitiveContentChanged();

  @override
  void initState() {
    super.initState();
    SensitiveContentService().notifier.addListener(onSensitiveContentChanged);
  }

  @override
  void dispose() {
    SensitiveContentService().notifier.removeListener(onSensitiveContentChanged);
    super.dispose();
  }
}
