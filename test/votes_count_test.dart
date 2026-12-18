import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';

/// The line under a title on the details page: year, runtime, votes. The first
/// two are numbers; the word after them has to be in the reader's language.
void main() {
  final l10n = LocalizationService();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => l10n.setLocale(const Locale('en')));

  test('the votes label exists in both languages and takes a count', () {
    l10n.setLocale(const Locale('en'));
    expect(l10n.t('votes_count').replaceFirst('%n', '450'), '450 votes');
    l10n.setLocale(const Locale('ar'));
    expect(l10n.t('votes_count').replaceFirst('%n', '450'), '450 تصويت');
  });

  test('no screen hardcodes the English word for votes', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (RegExp(r'''\$\{[^}]*\}\s+votes|["']\s*votes["']''').hasMatch(line)) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'an Arabic screen must not say "votes"');
  });
}
