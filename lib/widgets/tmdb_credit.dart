import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/api_config.dart';

/// The attribution TMDb's terms require wherever their data is shown.
class TmdbCredit extends StatelessWidget {
  const TmdbCredit({super.key, this.textAlign = TextAlign.center});

  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => launchUrl(
        Uri.parse(ApiConfig.tmdbSiteUrl),
        mode: LaunchMode.externalApplication,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        // The attribution is an English sentence in TMDb's exact words, so it
        // is laid out left to right even in an Arabic screen. Left to the
        // paragraph direction, its full stop jumps to the wrong end of the line.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            'This product uses the TMDb API but is not endorsed or certified by TMDb.',
            textAlign: textAlign,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ),
      ),
    );
  }
}
