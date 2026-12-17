/// Resolves a where-to-watch provider into a tappable URL.
///
/// Load `assets/providers_eg.json` yourself and hand the decoded string to
/// [ProviderLinks.parse]. Pure Dart on purpose: no Flutter imports, so this
/// file can be unit-tested and analysed on its own.
///
///     final links = ProviderLinks.parse(await rootBundle.loadString('assets/providers_eg.json'));
///     final uri = links.resolve(providerId: 'netflix', title: movie.title, kind: 'movie');
///     if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
library;

import 'dart:convert';

class ProviderLink {
  ProviderLink({
    required this.id,
    required this.displayEn,
    required this.displayAr,
    required this.matchNames,
    this.searchUrl,
    required this.titleUrls,
    required this.homeUrl,
  });

  final String id;
  final String displayEn;
  final String displayAr;
  final List<String> matchNames;
  final String? searchUrl;
  final Map<String, String> titleUrls;
  final String homeUrl;

  String get label => displayAr.isNotEmpty ? displayAr : displayEn;

  factory ProviderLink.fromJson(Map<String, dynamic> json) => ProviderLink(
        id: json['id'] as String,
        displayEn: json['display_en'] as String? ?? '',
        displayAr: json['display_ar'] as String? ?? '',
        matchNames: (json['tmdb_match_names'] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim().toLowerCase())
            .toList(),
        searchUrl: json['search_url'] as String?,
        titleUrls: Map<String, String>.fromEntries(
          ((json['title_urls'] as Map?) ?? const {}).entries.map(
            (e) => MapEntry(e.key.toString(), e.value.toString()),
          ),
        ),
        homeUrl: json['home_url'] as String,
      );
}

class ProviderLinks {
  ProviderLinks(this._byId);

  final Map<String, ProviderLink> _byId;

  static ProviderLinks parse(String jsonString) {
    final root = jsonDecode(jsonString) as Map<String, dynamic>;
    final providers = (root['providers'] as List<dynamic>)
        .map((e) => ProviderLink.fromJson(e as Map<String, dynamic>));
    return ProviderLinks({for (final p in providers) p.id: p});
  }

  ProviderLink? operator [](String providerId) => _byId[providerId];

  /// TMDb reports a display name, never a native id. Match on that name.
  ProviderLink? byTmdbName(String providerName) {
    final needle = providerName.trim().toLowerCase();
    for (final p in _byId.values) {
      if (p.matchNames.contains(needle)) return p;
    }
    return null;
  }

  /// Order: title page (only when a native id is cached) -> search -> home.
  ///
  /// [kind] is 'movie' or 'series'. [nativeId] is the provider's own id
  /// (netflix_title_id, asin, umc id, ...). [slug] is cosmetic on every
  /// provider checked, so 'x' is a safe placeholder.
  Uri? resolve({
    required String providerId,
    required String title,
    String kind = 'movie',
    String? nativeId,
    String? slug,
  }) {
    final provider = _byId[providerId];
    if (provider == null) return null;

    final template = provider.titleUrls[kind] ?? provider.titleUrls['movie'];
    if (nativeId != null && nativeId.isNotEmpty && template != null) {
      return Uri.tryParse(_fill(template, title, nativeId, slug));
    }
    if (provider.searchUrl != null) {
      return Uri.tryParse(_fill(provider.searchUrl!, title, null, slug));
    }
    return Uri.tryParse(provider.homeUrl);
  }

  String _fill(String template, String title, String? nativeId, String? slug) {
    var out = template
        .replaceAll('{query}', Uri.encodeQueryComponent(title))
        .replaceAll('{slug}', Uri.encodeComponent(slug ?? 'x'));
    if (nativeId != null) {
      out = out
          .replaceAll('{id}', nativeId)
          .replaceAll('{asin}', nativeId)
          .replaceAll('{umc_id}', nativeId);
    }
    return out;
  }
}
