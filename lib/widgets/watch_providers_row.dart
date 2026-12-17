import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/localization/localization_service.dart';
import '../data/models/watch_providers.dart';
import '../data/providers/provider_links_store.dart';
import 'section_header.dart';

/// Where the film is showing. A tap opens the film on the provider when we can
/// resolve a link for it, otherwise on TMDb's watch page; a long press copies
/// the link so it can be pasted anywhere.
class WatchProvidersRow extends StatelessWidget {
  const WatchProvidersRow({
    super.key,
    required this.providers,
    required this.tmdbId,
    required this.title,
  });

  final WatchProviders providers;
  final int tmdbId;
  final String title;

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
          height: 112,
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
                onLongPress: () => _copy(context, provider),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text(
            LocalizationService().t('availability_by_justwatch'),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 10),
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

  Future<Uri?> _linkFor(WatchProvider provider) async {
    final resolved = await ProviderLinksStore.instance.resolve(
      providerName: provider.name,
      tmdbId: tmdbId,
      title: title,
    );
    if (resolved != null) return resolved;
    final fallback = provider.link;
    return fallback == null ? null : Uri.tryParse(fallback);
  }

  Future<void> _open(BuildContext context, WatchProvider provider) async {
    final uri = await _linkFor(provider);
    if (uri == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService().t('no_provider_link'))),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copy(BuildContext context, WatchProvider provider) async {
    final uri = await _linkFor(provider);
    if (uri == null) return;
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(LocalizationService().t('link_copied'))),
    );
  }
}
