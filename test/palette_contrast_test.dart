import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/theme/app_theme.dart';

/// Contrast is not a matter of taste, so it is checked rather than eyeballed.
/// Every pair here is text on a surface the app actually draws: body copy,
/// secondary copy, button labels, and accent text such as a "See more" link.
double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color foreground, Color background) {
  final a = _relativeLuminance(foreground);
  final b = _relativeLuminance(background);
  final hi = math.max(a, b);
  final lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('dark theme contrast', () {
    test('body and secondary text', () {
      expect(contrast(AppPalette.darkOnSurface, AppPalette.darkSurface),
          greaterThanOrEqualTo(7));
      expect(contrast(AppPalette.darkOnSurface, AppPalette.darkContainer),
          greaterThanOrEqualTo(7));
      expect(contrast(AppPalette.darkOnVariant, AppPalette.darkSurface),
          greaterThanOrEqualTo(4.5));
      expect(contrast(AppPalette.darkOnVariant, AppPalette.darkContainer),
          greaterThanOrEqualTo(4.5));
      expect(contrast(AppPalette.darkOnVariant, AppPalette.darkHigh),
          greaterThanOrEqualTo(4.5));
    });

    test('accent text and button labels', () {
      expect(contrast(AppPalette.accent, AppPalette.darkSurface),
          greaterThanOrEqualTo(4.5));
      expect(contrast(AppPalette.accent, AppPalette.darkContainer),
          greaterThanOrEqualTo(4.5));
      final onPrimary = AppTheme.dark().colorScheme.onPrimary;
      expect(contrast(onPrimary, AppPalette.accent), greaterThanOrEqualTo(4.5));
    });
  });

  group('light theme contrast', () {
    test('body and secondary text', () {
      expect(contrast(AppPalette.lightOnSurface, AppPalette.lightSurface),
          greaterThanOrEqualTo(7));
      expect(contrast(AppPalette.lightOnSurface, AppPalette.lightContainer),
          greaterThanOrEqualTo(7));
      expect(contrast(AppPalette.lightOnVariant, AppPalette.lightSurface),
          greaterThanOrEqualTo(4.5));
      expect(contrast(AppPalette.lightOnVariant, AppPalette.lightHigh),
          greaterThanOrEqualTo(4.5));
    });

    test('accent text and button labels', () {
      expect(contrast(AppPalette.accentDeep, AppPalette.lightSurface),
          greaterThanOrEqualTo(4.5));
      expect(contrast(AppPalette.accentDeep, AppPalette.lightHigh),
          greaterThanOrEqualTo(4.5));
      final onPrimary = AppTheme.light().colorScheme.onPrimary;
      expect(contrast(onPrimary, AppPalette.accentDeep),
          greaterThanOrEqualTo(4.5));
    });
  });

  test('dark is navy and light is cool, with no warm tones left', () {
    // Blue channel leads in every surface and in the accent.
    for (final c in [
      AppPalette.darkSurface,
      AppPalette.darkContainer,
      AppPalette.darkHigh,
      AppPalette.accent,
      AppPalette.lightSurface,
      AppPalette.lightHigh,
      AppPalette.accentDeep,
    ]) {
      expect(c.b, greaterThan(c.r), reason: 'expected a cool colour, got $c');
    }
    // The navy base really is dark, and the light paper really is light.
    expect(_relativeLuminance(AppPalette.darkSurface), lessThan(0.02));
    expect(_relativeLuminance(AppPalette.lightSurface), greaterThan(0.85));
  });
}
