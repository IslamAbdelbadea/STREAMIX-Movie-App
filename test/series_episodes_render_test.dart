import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/series_episodes.dart';
import 'package:streamix/widgets/bidi_text.dart';

/// What an episode row actually says: the name, and the date the way a person
/// writes it rather than the way TMDb sends it.
class _FakeSeasons extends MovieRepository {
  @override
  Future<TvSeasonDetails> season(int tvId, int seasonNumber) async {
    return TvSeasonDetails.fromJson({
      'season_number': seasonNumber,
      'episodes': [
        {
          'episode_number': 1,
          'name': 'Winter Is Coming',
          'air_date': '2011-04-17',
          'runtime': 62,
        },
      ],
    });
  }
}

Future<void> _pump(WidgetTester tester, String language) async {
  SharedPreferences.setMockInitialValues({});
  Services.useMovie(_FakeSeasons());
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));

  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(
      body: SeriesEpisodes(
        tvId: 1399,
        seasons: TvSeason.listFrom([
          {'season_number': 1, 'name': 'Season 1', 'episode_count': 1},
        ]),
      ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an episode date is written, not sent', (tester) async {
    await _pump(tester, 'en');

    expect(find.textContaining('17 April 2011'), findsOneWidget);
    expect(find.textContaining('2011-04-17'), findsNothing,
        reason: 'TMDb\'s own format is not a date a person writes');
  });

  testWidgets('the same date reads in Arabic on an Arabic page', (tester) async {
    await _pump(tester, 'ar');

    expect(find.textContaining('أبريل'), findsOneWidget);
    expect(find.textContaining('2011-04-17'), findsNothing);
  });

  testWidgets('an English episode name is laid out as English', (tester) async {
    await _pump(tester, 'ar');

    final name = find.ancestor(
      of: find.text('Winter Is Coming'),
      matching: find.byType(BidiText),
    );
    expect(name, findsOneWidget,
        reason: 'a Latin name on an Arabic page hangs off the wrong edge '
            'without its own direction');
  });
}
