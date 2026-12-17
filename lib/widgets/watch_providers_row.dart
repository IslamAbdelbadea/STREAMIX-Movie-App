import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/localization/localization_service.dart';
import '../data/models/watch_providers.dart';
import 'section_header.dart';

/// Where the film is showing, with each provider opening that film on its site.
class WatchProvidersRow extends StatelessWidget {
  const WatchProvidersRow({super.key, required this.providers});

  final WatchProviders providers;

  @override
  Widget build(BuildContext context) {
    if (providers.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: LocalizationService().t('where_to_watch'),
          actionLabel: providers.region,
        ),
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: providers.providers.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final provider = providers.providers[index];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(context, provider),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 56,
                          height: 56,
                          child: provider.logoUrl == null
                              ? ColoredBox(color: scheme.surfaceContainerHighest)
                              : CachedNetworkImage(
                                  imageUrl: provider.logoUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      ColoredBox(color: scheme.surfaceContainerHighest),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        provider.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurface, fontSize: 11),
                      ),
                      Text(
                        _accessLabel(provider.access),
                        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _accessLabel(ProviderAccess access) {
    final t = LocalizationService();
    return switch (access) {
      ProviderAccess.flatrate => t.t('included'),
      ProviderAccess.free => t.t('free'),
      ProviderAccess.ads => t.t('with_ads'),
      ProviderAccess.rent => t.t('rent'),
      ProviderAccess.buy => t.t('buy'),
    };
  }

  Future<void> _open(BuildContext context, WatchProvider provider) async {
    final link = provider.link;
    if (link == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService().t('no_provider_link'))),
      );
      return;
    }
    // TMDb publishes one watch page per film rather than a deep link per
    // provider, and that page hands off to the provider's own app or site.
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  }
}
