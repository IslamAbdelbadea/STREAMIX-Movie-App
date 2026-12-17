/// One place a film can be watched, as TMDb lists it for a country.
class WatchProvider {
  const WatchProvider({
    required this.id,
    required this.name,
    this.logoPath,
    this.link,
    this.access = ProviderAccess.flatrate,
  });

  final int id;
  final String name;
  final String? logoPath;

  /// TMDb's watch page for this film in this country. TMDb does not publish a
  /// per-provider deep link, so this is the link that lands on the film there.
  final String? link;

  final ProviderAccess access;

  String? get logoUrl =>
      logoPath == null ? null : 'https://image.tmdb.org/t/p/w92$logoPath';
}

enum ProviderAccess { flatrate, free, ads, rent, buy }

/// What TMDb knows about where to watch one film in one country.
class WatchProviders {
  const WatchProviders({
    required this.region,
    this.providers = const [],
    this.link,
  });

  const WatchProviders.empty(this.region) : providers = const [], link = null;

  final String region;
  final List<WatchProvider> providers;
  final String? link;

  bool get isEmpty => providers.isEmpty;

  factory WatchProviders.fromJson(Map<String, dynamic> json, String region) {
    final results = json['results'];
    if (results is! Map<String, dynamic>) return WatchProviders.empty(region);

    final forRegion = results[region] ?? results['US'];
    if (forRegion is! Map<String, dynamic>) return WatchProviders.empty(region);

    final link = forRegion['link'] as String?;
    final providers = <WatchProvider>[];
    final seen = <int>{};

    void addAll(dynamic list, ProviderAccess access) {
      if (list is! List) return;
      for (final entry in list) {
        if (entry is! Map<String, dynamic>) continue;
        final id = (entry['provider_id'] as num?)?.toInt();
        final name = entry['provider_name'] as String?;
        if (id == null || name == null || !seen.add(id)) continue;
        providers.add(WatchProvider(
          id: id,
          name: name,
          logoPath: entry['logo_path'] as String?,
          link: link,
          access: access,
        ));
      }
    }

    addAll(forRegion['flatrate'], ProviderAccess.flatrate);
    addAll(forRegion['free'], ProviderAccess.free);
    addAll(forRegion['ads'], ProviderAccess.ads);
    addAll(forRegion['rent'], ProviderAccess.rent);
    addAll(forRegion['buy'], ProviderAccess.buy);

    return WatchProviders(region: region, providers: providers, link: link);
  }
}
