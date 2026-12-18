import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/api_config.dart';

/// The attribution TMDb's terms require wherever their data is shown.
class TmdbCredit extends StatelessWidget {
  const TmdbCredit({super.key, this.textAlign = TextAlign.center});

  final TextAlign textAlign;

  static const String sentence =
      'This product uses the TMDb API but is not endorsed or certified by TMDb.';

  /// On a narrow phone the sentence is wider than the screen. Wrapped by the
  /// layout alone it breaks wherever it runs out, leaving "TMDb." stranded on
  /// a line of its own, which reads as a mistake. So when it cannot fit on one
  /// line, break it at the word that makes the two lines closest in width.
  static String balancedFor(
    String text,
    TextStyle style,
    double maxWidth,
    TextScaler scaler,
  ) {
    double widthOf(String s) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      return painter.width;
    }

    if (widthOf(text) <= maxWidth) return text;

    final words = text.split(' ');
    var bestWidth = double.infinity;
    var bestBreak = 1;
    for (var i = 1; i < words.length; i++) {
      final widest = math.max(
        widthOf(words.sublist(0, i).join(' ')),
        widthOf(words.sublist(i).join(' ')),
      );
      if (widest < bestWidth) {
        bestWidth = widest;
        bestBreak = i;
      }
    }
    return '${words.sublist(0, bestBreak).join(' ')}\n${words.sublist(bestBreak).join(' ')}';
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          height: 1.4,
        );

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
          child: LayoutBuilder(
            builder: (context, constraints) => Text(
              balancedFor(
                sentence,
                style ?? const TextStyle(),
                constraints.maxWidth,
                MediaQuery.textScalerOf(context),
              ),
              textAlign: textAlign,
              semanticsLabel: sentence,
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}
