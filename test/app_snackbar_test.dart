import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/app_snackbar.dart';
import 'package:streamix/core/theme/app_theme.dart';

/// The same contrast arithmetic the palette test uses.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a);
  final y = _luminance(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

SnackColors _colorsFor(ThemeData theme, SnackKind kind) =>
    snackColorsFor(theme, kind);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('every kind is readable in both themes', () {
    for (final entry in {
      'dark': AppTheme.dark(),
      'light': AppTheme.light(),
    }.entries) {
      for (final kind in SnackKind.values) {
        test('${entry.key}: ${kind.name}', () {
          final colors = _colorsFor(entry.value, kind);
          expect(_contrast(colors.foreground, colors.background),
              greaterThanOrEqualTo(4.5),
              reason: 'a message nobody can read is not a message');
        });
      }
    }

    test('the same kind is not the same colour on both papers', () {
      final dark = _colorsFor(AppTheme.dark(), SnackKind.success);
      final light = _colorsFor(AppTheme.light(), SnackKind.success);
      expect(dark.background, isNot(light.background),
          reason: 'a green that reads on dark paper glows on light paper');
    });
  });

  testWidgets('a message carries the words it was given, in the theme colours',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showAppSnack(context, 'تم الحفظ', kind: SnackKind.success),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('go'));
    await tester.pump();

    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    final expected = _colorsFor(AppTheme.light(), SnackKind.success);
    expect(bar.backgroundColor, expected.background);
    expect((bar.content as Text).data, 'تم الحفظ');
  });

  test('no screen names a snackbar colour of its own', () {
    // The defect this closes: a green hardcoded for the dark theme, shown on
    // the light one. Colour belongs to the helper, where both themes are known.
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      var from = source.indexOf('SnackBar(');
      while (from != -1) {
        final window = source.substring(
            from, math.min(from + 400, source.length));
        if (window.contains('backgroundColor: Colors.')) {
          offenders.add(entity.path);
        }
        from = source.indexOf('SnackBar(', from + 1);
      }
    }
    expect(offenders, isEmpty,
        reason: 'use showAppSnack, which knows the theme in force');
  });
}
