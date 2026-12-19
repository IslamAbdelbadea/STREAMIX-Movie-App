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

  final ValueNotifier<bool> _enabled = ValueNotifier<bool>(false);
  SharedPreferences? _prefs;

  ValueNotifier<bool> get notifier => _enabled;

  bool get isEnabled => _enabled.value;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _enabled.value = _prefs?.getBool(_key) ?? false;
    } catch (error) {
      debugPrint('Content filter preference was not read: $error');
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (_enabled.value != enabled) _enabled.value = enabled;
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setBool(_key, enabled);
    } catch (error) {
      // The choice still holds for this session; only the memory of it is lost.
      debugPrint('Content filter preference was not saved: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _enabled.value = false;
    _prefs = null;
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
