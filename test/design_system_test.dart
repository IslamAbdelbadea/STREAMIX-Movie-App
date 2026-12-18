import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('both themes are first class', () {
    test('text on the background is readable in both', () {
      final dark = AppTheme.dark();
      final light = AppTheme.light();

      expect(_contrast(dark.colorScheme.onSurface, dark.colorScheme.surface), greaterThan(7));
      expect(_contrast(light.colorScheme.onSurface, light.colorScheme.surface), greaterThan(7));
      expect(
        _contrast(dark.colorScheme.onSurfaceVariant, dark.colorScheme.surface),
        greaterThan(4.5),
      );
      expect(
        _contrast(light.colorScheme.onSurfaceVariant, light.colorScheme.surface),
        greaterThan(4.5),
      );
    });

    test('the accent is used for one thing and reads on both backgrounds', () {
      final dark = AppTheme.dark();
      final light = AppTheme.light();

      // The button label has to survive on top of the accent itself.
      expect(_contrast(dark.colorScheme.onPrimary, dark.colorScheme.primary), greaterThan(4.5));
      expect(_contrast(light.colorScheme.onPrimary, light.colorScheme.primary), greaterThan(4.5));
    });
  });

  group('Arabic gets its own scale', () {
    test('Arabic lines are taller than Latin at the same style', () {
      final latin = AppTheme.light().textTheme;
      final arabic = AppTheme.light(arabic: true).textTheme;

      expect(arabic.bodyMedium!.height!, greaterThan(latin.bodyMedium!.height!));
      expect(arabic.titleMedium!.height!, greaterThan(latin.titleMedium!.height!));
      expect(arabic.bodyLarge!.height!, greaterThan(latin.bodyLarge!.height!));
    });

    test('Arabic is set lighter, because it reads heavier', () {
      final latin = AppTheme.light().textTheme;
      final arabic = AppTheme.light(arabic: true).textTheme;

      final latinIndex = FontWeight.values.indexOf(latin.titleMedium!.fontWeight!);
      final arabicIndex = FontWeight.values.indexOf(arabic.titleMedium!.fontWeight!);
      expect(arabicIndex, lessThan(latinIndex));
    });

    test('Arabic drops Latin letter spacing', () {
      final latin = AppTheme.light().textTheme;
      final arabic = AppTheme.light(arabic: true).textTheme;

      expect(arabic.labelSmall!.letterSpacing, 0);
      expect(latin.labelSmall!.letterSpacing, greaterThan(0));
    });
  });

  test('the spacing scale grows in order', () {
    expect(AppSpacing.xs, lessThan(AppSpacing.sm));
    expect(AppSpacing.sm, lessThan(AppSpacing.md));
    expect(AppSpacing.md, lessThan(AppSpacing.lg));
    expect(AppSpacing.lg, lessThan(AppSpacing.xl));
    expect(AppSpacing.xl, lessThan(AppSpacing.xxl));
    expect(AppSpacing.xxl, lessThan(AppSpacing.xxxl));
  });
}
