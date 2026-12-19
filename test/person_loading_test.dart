import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/tmdb/person_repository.dart';
import 'package:streamix/features/person/person_screen.dart';
import 'package:streamix/widgets/delayed_skeleton.dart';
import 'package:streamix/widgets/skeleton.dart';

/// A person repository that never answers, so the page stays in its loading
/// state and the placeholders can be looked at.
class _SlowPerson extends PersonRepository {
  final Completer<PersonCredits> pending = Completer<PersonCredits>();

  @override
  Future<Person> person(int id) => pending.future.then((c) => c.person);

  @override
  Future<PersonCredits> credits(int id) => pending.future;
}

void main() {
  late _SlowPerson person;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    person = _SlowPerson();
    Services.usePerson(person);
    await RatingRepository.instance.load();
    await SearchHistoryRepository.instance.load();
  });

  tearDown(Services.reset);

  Future<void> pumpLoading(WidgetTester tester, {Size size = const Size(430, 932)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: PersonScreen(personId: 6384, personName: 'Keanu Reeves')),
    );
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 220));
  }

  testWidgets('the loading page draws the grid it is about to fill', (tester) async {
    await pumpLoading(tester);

    expect(find.byType(DelayedSkeleton), findsOneWidget);
    final grid = find.byType(GridView);
    expect(grid, findsOneWidget);

    final cells = tester.widgetList<Skeleton>(
      find.descendant(of: grid, matching: find.byType(Skeleton)),
    );
    // Two rows of poster cells, so the lower half of the page is not empty.
    expect(cells.length, greaterThanOrEqualTo(6));

    // A cell is the width of a real grid column, not a full-width bar.
    final cellWidth = tester.getSize(find.descendant(of: grid, matching: find.byType(Skeleton)).first).width;
    final pageWidth = tester.getSize(find.byType(PersonScreen)).width;
    expect(cellWidth, lessThan(pageWidth / 2));

    // The text bars sit on the leading edge, not centred in the page.
    final bars = find.descendant(
      of: find.byType(DelayedSkeleton),
      matching: find.byType(Skeleton),
    );
    final nameBar = tester.getTopLeft(bars.at(1));
    expect(nameBar.dx, lessThan(150));

    expect(tester.takeException(), isNull);
  });

  testWidgets('the placeholders keep their shape at a wide window', (tester) async {
    await pumpLoading(tester, size: const Size(1500, 900));

    final grid = find.byType(GridView);
    expect(grid, findsOneWidget);
    final cells = tester.widgetList<Skeleton>(
      find.descendant(of: grid, matching: find.byType(Skeleton)),
    );
    // A wide window gets more columns, so more cells, not stretched ones.
    expect(cells.length, greaterThan(6));
    expect(tester.takeException(), isNull);
  });
}
