import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';

/// The person page's facts, its biography, and what it leads with.
void main() {
  final l10n = LocalizationService();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => l10n.setLocale(const Locale('en')));

  test('a birth date reads in the page language', () {
    l10n.setLocale(const Locale('en'));
    expect(l10n.formatDate('1964-09-02'), '2 September 1964');
    expect(l10n.formatDate(null), '');
    l10n.setLocale(const Locale('ar'));
    // Latin digits, the same system as the ratings, years and counts beside it.
    expect(l10n.formatDate('1964-09-02'), '2 سبتمبر 1964');
    expect(RegExp(r'[٠-٩]').hasMatch(l10n.formatDate('1964-09-02')), isFalse);
    expect(l10n.formatDate('1964-09-02').contains('سبتمبر'), isTrue);
    // Something that is not a date is left alone rather than mangled.
    expect(l10n.formatDate('unknown'), 'unknown');
  });

  test('a birthplace on an Arabic page is the country alone', () {
    l10n.setLocale(const Locale('ar'));
    expect(l10n.localizePlace('Beirut, Lebanon'), 'لبنان');
    expect(l10n.localizePlace('London, United Kingdom'), 'المملكة المتحدة');
    expect(l10n.localizePlace('Cairo, Egypt'), 'مصر');
    // No country part: left as TMDb sent it.
    expect(l10n.localizePlace('Beirut'), 'Beirut');
    // A country we do not hold: not half-translated into a mixed string.
    expect(l10n.localizePlace('Springfield, Freedonia'), 'Springfield, Freedonia');
    expect(l10n.localizePlace(null), '');
  });

  test('an English page leaves the birthplace alone', () {
    l10n.setLocale(const Locale('en'));
    expect(l10n.localizePlace('Beirut, Lebanon'), 'Beirut, Lebanon');
  });

  test('an Arabic biography loses its citation markers and Latin titles', () {
    l10n.setLocale(const Locale('ar'));
    const raw =
        'ممثل كندي من أصل صيني. اشتهر بأدواره في أفلام الحركة [1] ومنها فيلم '
        'John Wick: Chapter 2 [6] الذي حقق نجاحاً كبيراً في شباك التذاكر العالمي [10].';
    final clean = l10n.cleanBiography(raw);
    expect(clean.contains('['), isFalse);
    expect(RegExp(r'[A-Za-z]').hasMatch(clean), isFalse);
    expect(clean.contains('ممثل كندي'), isTrue);
    expect(clean.contains('شباك التذاكر'), isTrue);
  });

  test('a biography that is mostly Latin is dropped rather than scrambled', () {
    l10n.setLocale(const Locale('ar'));
    final clean = l10n.cleanBiography(
      'Keanu Charles Reeves is a Canadian actor. He is known for John Wick.',
    );
    expect(clean, isEmpty);
  });

  test('an English biography is left readable', () {
    l10n.setLocale(const Locale('en'));
    expect(
      l10n.cleanBiography('Keanu Reeves is a Canadian actor [1].  He is known for John Wick.'),
      'Keanu Reeves is a Canadian actor . He is known for John Wick.',
    );
  });

  test('the page leads with what the person is known for, not what is next', () {
    Credit credit(String title, {String? year, int votes = 0, double popularity = 0, bool poster = true}) =>
        Credit(
          id: title.hashCode,
          type: MediaType.movie,
          title: title,
          year: year,
          voteCount: votes,
          popularity: popularity,
          posterPath: poster ? '/p.jpg' : null,
        );

    final ordered = PersonCredits.knownForOrder([
      credit('Upcoming 2027', year: '2027', popularity: 900),
      credit('Unreleased no poster', year: '2026', votes: 400, popularity: 800, poster: false),
      credit('The Matrix', year: '1999', votes: 24000, popularity: 40),
      credit('John Wick', year: '2014', votes: 21000, popularity: 60),
    ], thisYear: 2026);

    expect(ordered.first.title, 'John Wick');
    expect(ordered[1].title, 'The Matrix');
    // Anything unreleased comes after everything released.
    expect(ordered.sublist(2).map((c) => c.title), containsAll(['Upcoming 2027', 'Unreleased no poster']));
    expect(ordered.last.title, 'Upcoming 2027');
  });

  test('a released title with votes and no poster still beats an unreleased one', () {
    final ordered = PersonCredits.knownForOrder([
      Credit(id: 1, type: MediaType.movie, title: 'Next year', year: '2027', popularity: 999),
      Credit(id: 2, type: MediaType.movie, title: 'Old favourite', year: '1999', voteCount: 500),
    ], thisYear: 2026);
    expect(ordered.first.title, 'Old favourite');
  });
}
