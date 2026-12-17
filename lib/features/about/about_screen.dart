import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_assets.dart';
import '../../core/config/api_config.dart';
import '../../widgets/tmdb_credit.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String routeName = 'about';
  static const String version = '1.0.0';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Streamix')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Image.asset('assets/images/logo.png', width: 56, height: 56),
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
                  const Text('Version $version', style: TextStyle(color: Colors.white38)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Streamix helps you decide what to watch: browse by genre, search any title, '
            'keep a watchlist that follows you between devices, and see everything about a film '
            'before you start it.',
            style: TextStyle(color: Colors.white70, height: 1.6),
          ),
          const SizedBox(height: 28),
          Text(
            'Where the data comes from',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text(
            'All movie information, posters and artwork are supplied by The Movie Database (TMDb). '
            'Streamix stores none of it and shows the credit TMDb asks for wherever their data appears.',
            style: TextStyle(color: Colors.white70, height: 1.6),
          ),
          const SizedBox(height: 12),
          const TmdbCredit(textAlign: TextAlign.start),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.open_in_new_rounded, color: AppAssets.primary),
            title: const Text('The Movie Database'),
            subtitle: const Text('themoviedb.org', style: TextStyle(color: Colors.white38)),
            onTap: () => launchUrl(
              Uri.parse(ApiConfig.tmdbSiteUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 20),
          const Divider(color: Colors.white12),
          const SizedBox(height: 12),
          const Text(
            'Built with Flutter. Streamix is an independent project and is not affiliated with TMDb.',
            style: TextStyle(color: Colors.white38, height: 1.5, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
