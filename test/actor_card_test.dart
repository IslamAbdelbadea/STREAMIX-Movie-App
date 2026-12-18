import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/widgets/actor_card.dart';

/// "Robert Downey Jr." wraps to two lines where "Chris Evans" fits on one.
/// The character name underneath has to start at the same height on both
/// cards, and neither may be clipped by the row.
Future<void> _rolesLineUp(WidgetTester tester, String language, Size size) async {
  await LocalizationService().init();
  LocalizationService().setLocale(Locale(language));
  addTearDown(() => LocalizationService().setLocale(const Locale('en')));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  const members = [
    CastMember(id: 1, name: 'Robert Downey Jr.', character: 'Victor von Doom'),
    CastMember(id: 2, name: 'Chris Evans', character: 'Steve Rogers'),
  ];

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          height: 176,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final m in members) ...[
                ActorCard(member: m),
                const SizedBox(width: 12),
              ],
            ],
          ),
        ),
      ),
    ),
  ));
  await tester.pump();

  expect(tester.takeException(), isNull,
      reason: 'the row must not overflow in $language at ${size.width} wide');

  final wrappedRole = tester.getTopLeft(find.text('Victor von Doom')).dy;
  final shortRole = tester.getTopLeft(find.text('Steve Rogers')).dy;
  expect(wrappedRole, moreOrLessEquals(shortRole, epsilon: 0.5),
      reason: 'a two-line name must not push the character name out of line');

  // And the whole card still fits the row it is drawn in.
  final roleBottom = tester.getBottomLeft(find.text('Victor von Doom')).dy;
  expect(roleBottom, lessThanOrEqualTo(tester.getBottomLeft(find.byType(ActorCard).first).dy + 0.5));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a two-line name keeps the character name in line, English',
      (tester) async => _rolesLineUp(tester, 'en', const Size(390, 844)));

  testWidgets('a two-line name keeps the character name in line, Arabic',
      (tester) async => _rolesLineUp(tester, 'ar', const Size(390, 844)));

  testWidgets('a two-line name keeps the character name in line, large text',
      (tester) async => _rolesLineUp(tester, 'en', const Size(430, 932)));
}
