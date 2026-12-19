import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/localization_service.dart';
import '../../core/config/api_config.dart';
import '../shell/home_shell.dart';
import '../../widgets/back_arrow.dart';
import '../../widgets/tmdb_credit.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String routeName = 'about';
  /// Kept in step with pubspec.yaml; there is no package_info dependency
  /// and the build number is what the store and the About screen both show.
  static const String version = '2.0.1';

  @override
  Widget build(BuildContext context) {
    // Rebuilt on a language switch, so About never paints half in the old one.
    return ValueListenableBuilder<Locale>(
      valueListenable: LocalizationService().localeNotifier,
      builder: (context, _, __) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(LocalizationService().t('about')),
        leading: const AppBackButton(fallbackRoute: MainScreen.routeName),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Image.asset('assets/images/logo.png', height: 40),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'STREAMIX',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                  ),
                  Text('${LocalizationService().t('version')} $version', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            LocalizationService().t('about_body'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 28),
          Text(
            LocalizationService().t('about_where_data'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            LocalizationService().t('about_data'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 12),
          const TmdbCredit(textAlign: TextAlign.start),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.open_in_new_rounded, color: Theme.of(context).colorScheme.primary),
            title: const Text('The Movie Database'),
            subtitle: Text('themoviedb.org', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            onTap: () => launchUrl(
              Uri.parse(ApiConfig.tmdbSiteUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            LocalizationService().t('about_credits'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            LocalizationService().t('about_credits_body'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 14),
          Text(
            LocalizationService().t('about_ml_title'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            LocalizationService().t('about_ml_body'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 8),
          Text(
            LocalizationService().t('about_ml_citation'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Text(
            LocalizationService().t('about_justwatch'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            LocalizationService().t('about_footer'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
