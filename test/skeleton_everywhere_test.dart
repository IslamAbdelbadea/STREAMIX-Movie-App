import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/core/view_mode.dart';
import 'package:streamix/widgets/movie_collection.dart';
import 'package:streamix/widgets/poster_grid.dart';
import 'package:streamix/widgets/skeleton.dart';

/// The standing rule: a screen that waits on data shows the shape of what is
/// coming, and only when the wait is long enough to be worth showing. The two
/// widgets every list of films is drawn through are the ones that decide it,
/// so the rule holds on browse, search, plays, the library and a person's
/// films without each screen repeating it.
Future<void> _pump(WidgetTester tester, Widget child, {CollectionView? view}) async {
  SharedPreferences.setMockInitialValues({});
  await LocalizationService().init();
  ViewModeService().resetForTesting();
  if (view != null) await ViewModeService().set(view);

  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: child),
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a grid that loads fast shows no placeholder at all', (tester) async {
    await _pump(
      tester,
      const PosterGrid(movies: [], skeletonCount: 8),
      view: CollectionView.grid,
    );
    await tester.pump(const Duration(milliseconds: 100));

    final fade = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(fade.opacity, 0,
        reason: 'a flash of placeholders reads as broken layout, not as loading');
  });

  testWidgets('a grid that loads slowly fades the placeholders in', (tester) async {
    await _pump(
      tester,
      const PosterGrid(movies: [], skeletonCount: 8),
      view: CollectionView.grid,
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
    expect(find.byType(Skeleton), findsNWidgets(8));
  });

  testWidgets('a list row waits the same beat, in the shape of the row',
      (tester) async {
    await _pump(
      tester,
      const MovieCollection(movies: [], skeletonCount: 3),
      view: CollectionView.list,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);

    await tester.pump(const Duration(milliseconds: 200));
    // Three rows, each with a poster box and its lines: the poster and two
    // bars at least, so the row is not a blank slab.
    expect(find.byType(Skeleton), findsAtLeastNWidgets(9));
  });

  testWidgets('a list that already has films shows no placeholder', (tester) async {
    await _pump(
      tester,
      const MovieCollection(movies: [], skeletonCount: 0),
      view: CollectionView.list,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AnimatedOpacity), findsNothing);
  });
}
