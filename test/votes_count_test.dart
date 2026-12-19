import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';

/// Counted nouns: the word after a number has to agree with it. Arabic changes
/// the noun with the number, so "216 تصويت" is wrong and "216 تصويتًا" is right.
void main() {
  final l10n = LocalizationService();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => l10n.setLocale(const Locale('en')));

  test('English takes a count and only the singular drops the s', () {
    l10n.setLocale(const Locale('en'));
    expect(l10n.count('votes', 1), '1 vote');
    expect(l10n.count('votes', 0), '0 votes');
    expect(l10n.count('votes', 450), '450 votes');
    expect(l10n.count('rate_stars', 1), 'Rate 1 star');
    expect(l10n.count('rate_stars', 5), 'Rate 5 stars');
  });

  test('Arabic agrees the counted noun with the number', () {
    l10n.setLocale(const Locale('ar'));
    // zero, one, two are their own forms
    expect(l10n.count('votes', 0), 'لا تصويت');
    expect(l10n.count('votes', 1), 'تصويت واحد');
    expect(l10n.count('votes', 2), 'تصويتان');
    // 3 to 10 take the plural
    expect(l10n.count('votes', 3), '3 تصويتات');
    expect(l10n.count('votes', 10), '10 تصويتات');
    // 11 to 99 take the singular accusative, which is the case he caught
    expect(l10n.count('votes', 11), '11 تصويتًا');
    expect(l10n.count('votes', 99), '99 تصويتًا');
    expect(l10n.count('votes', 216), '216 تصويتًا');
    expect(l10n.count('votes', 7689), '7689 تصويتًا');
    // 100 and above take the plain singular
    expect(l10n.count('votes', 100), '100 تصويت');
    expect(l10n.count('votes', 500), '500 تصويت');
    // the category follows the last two digits
    expect(l10n.count('votes', 103), '103 تصويتات');
    expect(l10n.count('votes', 111), '111 تصويتًا');
    expect(l10n.count('votes', 1000), '1000 تصويت');
  });

  test('the star tooltip agrees too', () {
    l10n.setLocale(const Locale('ar'));
    expect(l10n.count('rate_stars', 1), 'قيّم نجمة واحدة');
    expect(l10n.count('rate_stars', 2), 'قيّم نجمتين');
    expect(l10n.count('rate_stars', 5), 'قيّم 5 نجوم');
    expect(l10n.count('rate_stars', 10), 'قيّم 10 نجوم');
    expect(l10n.count('rate_stars', 15), 'قيّم 15 نجمةً');
    expect(l10n.count('rate_stars', 100), 'قيّم 100 نجمة');
  });

  test('every counted noun carries all its forms', () {
    const arabic = ['zero', 'one', 'two', 'few', 'many', 'other'];
    for (final entry in LocalizationService.countedNouns.entries) {
      for (final key in [...arabic, 'en_one', 'en_other']) {
        expect(entry.value[key], isNotNull,
            reason: '${entry.key} is missing the $key form');
      }
    }
  });

  test('pluralCategory maps the CLDR ranges', () {
    expect(LocalizationService.pluralCategory(0), 'zero');
    expect(LocalizationService.pluralCategory(1), 'one');
    expect(LocalizationService.pluralCategory(2), 'two');
    for (var n = 3; n <= 10; n++) {
      expect(LocalizationService.pluralCategory(n), 'few', reason: '$n');
    }
    for (var n = 11; n <= 99; n++) {
      expect(LocalizationService.pluralCategory(n), 'many', reason: '$n');
    }
    expect(LocalizationService.pluralCategory(100), 'other');
    // Hundreds take the plain singular, so 102 is not the dual of 2.
    expect(LocalizationService.pluralCategory(102), 'other');
    expect(LocalizationService.pluralCategory(202), 'other');
  });

  test('the running time is in the reader\'s language', () {
    l10n.setLocale(const Locale('en'));
    expect(l10n.runtimeLabel(150), '2h 30m');
    expect(l10n.runtimeLabel(45), '45m');
    expect(l10n.runtimeLabel(120), '2h');
    l10n.setLocale(const Locale('ar'));
    expect(l10n.runtimeLabel(150), '2 س 30 د');
    expect(l10n.runtimeLabel(45), '45 د');
    expect(l10n.runtimeLabel(120), '2 س');
    // No Latin hour or minute letters on an Arabic page.
    expect(RegExp(r'[a-zA-Z]').hasMatch(l10n.runtimeLabel(150)), isFalse);
  });

  test('no screen hardcodes the English word for votes', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      // The service owns the words; screens are what this scan is about.
      if (entity.path.endsWith('localization_service.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        // count('votes', n) is the helper, not a hardcoded word.
        if (line.contains("count('")) continue;
        if (RegExp(r'''\$\{[^}]*\}\s+votes|["']\s*votes["']''').hasMatch(line)) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'an Arabic screen must not say "votes"');
  });
}
