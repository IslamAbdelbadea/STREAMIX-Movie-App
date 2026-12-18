import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// The star and the score, in the accent blue in both themes.
///
/// The number is secondary text, not blue: two blue elements side by side read
/// as a link, and the score is information rather than a control. Over artwork
/// the pair sits in a dark pill, because no theme colour can promise contrast
/// against a photograph.
class RatingLabel extends StatelessWidget {
  const RatingLabel({
    super.key,
    required this.label,
    this.starSize = 14,
    this.onArtwork = false,
    this.textStyle,
  });

  final String label;
  final double starSize;
  final bool onArtwork;
  final TextStyle? textStyle;

  /// Fixed colours rather than theme colours: this pair is drawn on a photo,
  /// where the theme's paper or navy says nothing about what is behind it.
  static const Color onArtworkText = Color(0xE6FFFFFF);
  static const Color onArtworkScrim = Color(0x8C000000);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = textStyle ??
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle());

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          size: starSize,
          color: onArtwork ? AppTheme.brand : scheme.primary,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          maxLines: 1,
          style: base.copyWith(
            color: onArtwork ? onArtworkText : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            height: 1.1,
          ),
        ),
      ],
    );

    if (!onArtwork) return row;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: onArtworkScrim,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: row,
    );
  }
}
