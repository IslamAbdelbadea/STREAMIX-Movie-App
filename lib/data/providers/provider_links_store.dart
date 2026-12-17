import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'provider_links.dart';

/// Loads the Egypt provider link table once and remembers native ids we learn.
///
/// TMDb never returns a provider-native id, so a link is a search link until an
/// id is cached here. Nothing in this file invents an id.
class ProviderLinksStore {
  ProviderLinksStore._();

  static final ProviderLinksStore instance = ProviderLinksStore._();

  static const String assetPath = 'assets/providers_eg.json';
  static const String _prefsPrefix = 'provider_native_id_';

  ProviderLinks? _links;
  SharedPreferences? _prefs;

  ProviderLinks? get links => _links;

  Future<ProviderLinks> ensureLoaded() async {
    final existing = _links;
    if (existing != null) return existing;
    final raw = await rootBundle.loadString(assetPath);
    final parsed = ProviderLinks.parse(raw);
    _links = parsed;
    return parsed;
  }

  Future<SharedPreferences> get _preferences async =>
      _prefs ??= await SharedPreferences.getInstance();

  String _key(String providerId, int tmdbId) => '$_prefsPrefix${providerId}_$tmdbId';

  Future<String?> nativeIdFor(String providerId, int tmdbId) async {
    final prefs = await _preferences;
    final value = prefs.getString(_key(providerId, tmdbId));
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> rememberNativeId(String providerId, int tmdbId, String nativeId) async {
    if (nativeId.isEmpty) return;
    final prefs = await _preferences;
    await prefs.setString(_key(providerId, tmdbId), nativeId);
  }

  /// Title page when we know the provider's id, else the provider's search,
  /// else its home page. Null when the provider is not in the table at all,
  /// so the caller can fall back to TMDb's own link instead of guessing.
  Future<Uri?> resolve({
    required String providerName,
    required int tmdbId,
    required String title,
    String kind = 'movie',
  }) async {
    final links = await ensureLoaded();
    final provider = links.byTmdbName(providerName);
    if (provider == null) return null;
    final nativeId = await nativeIdFor(provider.id, tmdbId);
    return links.resolve(
      providerId: provider.id,
      title: title,
      kind: kind,
      nativeId: nativeId,
    );
  }
}
