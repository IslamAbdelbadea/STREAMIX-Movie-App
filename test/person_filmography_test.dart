import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/features/person/person_screen.dart';

/// The order and the filter on a filmography, and what a crew credit is called.
void main() {
  final l10n = LocalizationService();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => l10n.setLocale(const Locale('en')));

  Credit credit(
    String title, {
    String? year,
    MediaType type = MediaType.movie,
    double rating = 0,
    int votes = 0,
    double popularity = 0,
    String character = '',
    String job = '',
    List<int> genreIds = const [],
  }) =>
      Credit(
        id: title.hashCode,
        type: type,
        title: title,
        character: character,
        job: job,
        year: year,
        voteAverage: rating,
        voteCount: votes,
        popularity: popularity,
        genreIds: genreIds,
      );

  test('newest first, and a credit with no date goes to the end', () {
    final list = PersonCredits.arrange([
      credit('Old', year: '1999'),
      credit('Undated'),
      credit('New', year: '2024'),
      credit('Middle', year: '2010'),
    ]);

    expect(list.map((c) => c.title), ['New', 'Middle', 'Old', 'Undated'],
        reason: 'a credit with no date is last, not dropped');
  });

  test('top rated puts an unrated credit last, not first', () {
    final list = PersonCredits.arrange([
      credit('Unrated'),
      credit('Good', rating: 7.4, votes: 900),
      credit('Best', rating: 8.6, votes: 4000),
      credit('Thin', rating: 9.9, votes: 3),
    ], sort: CreditSort.topRated);

    expect(list.map((c) => c.title), ['Best', 'Good', 'Thin', 'Unrated'],
        reason: '9.9 from three voters is not a top rating; the two without a '
            'usable score follow, and none of them is dropped');
  });

  test('most popular first', () {
    final list = PersonCredits.arrange([
      credit('Quiet', popularity: 1),
      credit('Loud', popularity: 90),
      credit('Between', popularity: 40),
    ], sort: CreditSort.popular);

    expect(list.map((c) => c.title), ['Loud', 'Between', 'Quiet']);
  });

  test('a self appearance is its own group, not the tail of the acting list', () {
    final credits = PersonCredits.fromJson({
      'cast': [
        {'id': 1, 'media_type': 'tv', 'name': 'A talk show', 'character': 'Self - Guest',
          'first_air_date': '2026-01-01', 'vote_count': 50},
        {'id': 2, 'media_type': 'movie', 'title': 'A real role', 'character': 'Neo',
          'release_date': '1999-03-31', 'vote_count': 900},
      ],
    }, person: const Person(id: 5, name: 'Someone'));

    expect(credits.acting.map((c) => c.title), ['A real role'],
        reason: 'a guest spot is not a role and does not sit in the acting group');
    expect(credits.self.map((c) => c.title), ['A talk show']);

    // Nothing forces them anywhere: the chosen order applies inside the group.
    final selves = PersonCredits.arrange([
      credit('Old appearance', year: '1990', character: 'Self'),
      credit('New appearance', year: '2024', character: 'Self'),
    ], sort: CreditSort.newest);
    expect(selves.map((c) => c.title), ['New appearance', 'Old appearance']);
  });

  test('a self appearance is labelled in the page language', () {
    l10n.setLocale(const Locale('ar'));
    expect(credit('x', character: 'Self - Guest').characterLabel(l10n), 'بنفسه');
    expect(credit('x', character: 'Neo').characterLabel(l10n), 'Neo');
  });

  test('television programmes are separate from scripted series', () {
    final all = [
      credit('A series', type: MediaType.tv, genreIds: const [18, 10765]),
      credit('A talk show', type: MediaType.tv, genreIds: const [10767]),
      credit('Reality', type: MediaType.tv, genreIds: const [10764]),
      credit('The news', type: MediaType.tv, genreIds: const [10763]),
      credit('An animated series', type: MediaType.tv, genreIds: const [16]),
    ];

    expect(PersonCredits.arrange(all, filter: CreditFilter.series).map((c) => c.title),
        ['A series', 'An animated series']);
    expect(PersonCredits.arrange(all, filter: CreditFilter.tvProgrammes).map((c) => c.title),
        ['A talk show', 'Reality', 'The news']);
    expect(PersonCredits.arrange(all, filter: CreditFilter.animation).map((c) => c.title),
        ['An animated series']);
  });

  test('the filter narrows by media type, and animation by its genre', () {
    final all = [
      credit('A film', year: '2020'),
      credit('A series', year: '2021', type: MediaType.tv),
      credit('An animation', year: '2022', genreIds: const [16, 12]),
    ];

    expect(PersonCredits.arrange(all, filter: CreditFilter.movies).map((c) => c.title),
        ['An animation', 'A film'],
        reason: 'an animated film is still a film, newest first');
    expect(PersonCredits.arrange(all, filter: CreditFilter.series).map((c) => c.title),
        ['A series']);
    expect(PersonCredits.arrange(all, filter: CreditFilter.animation).map((c) => c.title),
        ['An animation']);
    expect(PersonCredits.arrange(all, filter: CreditFilter.all).length, 3);
  });

  test('a crew credit says what the job was, in the page language', () {
    l10n.setLocale(const Locale('en'));
    expect(creditJobLabel(l10n, 'Director'), 'Director');
    expect(creditJobLabel(l10n, 'Director of Photography'), 'Cinematographer');

    l10n.setLocale(const Locale('ar'));
    expect(creditJobLabel(l10n, 'Director'), 'مخرج');
    expect(creditJobLabel(l10n, 'Screenplay'), 'كاتب');
    expect(creditJobLabel(l10n, 'Producer'), 'منتج');
    expect(creditJobLabel(l10n, 'Editor'), 'مونتير');
    expect(creditJobLabel(l10n, 'Director of Photography'), 'مدير تصوير');
    // A job the table does not hold is left as TMDb sent it, not guessed at.
    expect(creditJobLabel(l10n, 'Gaffer'), 'Gaffer');
  });

  test('the two groups are named plainly', () {
    l10n.setLocale(const Locale('ar'));
    expect(l10n.t('acting'), 'تمثيل');
    expect(l10n.t('crew'), 'خلف الكاميرا');
    expect(l10n.t('filter_all'), 'الكل');
    expect(l10n.t('animation'), 'أنيميشن');
  });
}
