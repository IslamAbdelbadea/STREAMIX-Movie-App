import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/view_mode.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/widgets/movie_card.dart';
import 'package:streamix/widgets/movie_collection.dart';
import 'package:streamix/widgets/movie_list_tile.dart';
import 'package:streamix/widgets/wordmark.dart';

const _films = [
  Movie(
    id: 603,
    title: 'The Matrix',
    overview: 'A hacker learns the truth about his reality.',
    releaseDate: '1999-03-31',
    voteAverage: 8.2,
    runtime: 136,
  ),
  Movie(
    id: 13,
    title: 'Forrest Gump',
    overview: 'A man with a low IQ achieves great things.',
    releaseDate: '1994-07-06',
    voteAverage: 8.5,
  ),
];

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: child),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ViewModeService().resetForTesting();
  });

  group('the layout choice', () {
    test('starts as a grid and remembers the list', () async {
      final service = ViewModeService();
      await service.init();
      expect(service.view, CollectionView.grid);

      await service.set(CollectionView.list);
      expect(service.view, CollectionView.list);
      expect(service.isList, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('collection_view'), 'list',
          reason: 'the choice has to survive the app closing');

      await service.toggle();
      expect(service.view, CollectionView.grid);
    });

    test('reads the saved choice back', () async {
      SharedPreferences.setMockInitialValues({'collection_view': 'list'});
      final service = ViewModeService()..resetForTesting();
      await service.init();
      expect(service.view, CollectionView.list);
    });
  });

  group('MovieCollection', () {
    testWidgets('grid mode draws poster tiles', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        height: 600,
        child: MovieCollection(movies: _films),
      )));
      await tester.pump();

      expect(find.byType(MovieCard), findsNWidgets(2));
      expect(find.byType(MovieListTile), findsNothing);
    });

    testWidgets('list mode draws one film per row with its overview', (tester) async {
      await ViewModeService().set(CollectionView.list);
      await tester.pumpWidget(_host(const SizedBox(
        height: 600,
        child: MovieCollection(movies: _films),
      )));
      await tester.pump();

      expect(find.byType(MovieListTile), findsNWidgets(2));
      expect(find.byType(MovieCard), findsNothing);
      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.text('A hacker learns the truth about his reality.'), findsOneWidget);
    });

    testWidgets('switching the layout repaints the collection in place', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        height: 600,
        child: MovieCollection(movies: _films),
      )));
      await tester.pump();
      expect(find.byType(MovieCard), findsNWidgets(2));

      await ViewModeService().set(CollectionView.list);
      await tester.pump();

      expect(find.byType(MovieListTile), findsNWidgets(2),
          reason: 'the same screen has to change without being reopened');
    });

    testWidgets('a selected film is marked in both layouts', (tester) async {
      await ViewModeService().set(CollectionView.list);
      await tester.pumpWidget(_host(const SizedBox(
        height: 600,
        child: MovieCollection(movies: _films, selectedIds: {603}),
      )));
      await tester.pump();

      final tile = tester.widget<MovieListTile>(find.byType(MovieListTile).first);
      expect(tile.selected, isTrue);
    });

    testWidgets('the toggle flips the choice and persists it', (tester) async {
      await tester.pumpWidget(_host(const Scaffold(
        body: Center(child: CollectionViewToggle()),
      )));

      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(ViewModeService().view, CollectionView.list);

      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(ViewModeService().view, CollectionView.grid);
    });
  });

  testWidgets('the wordmark keeps reading left to right in Arabic', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: const Scaffold(body: Center(child: StreamixWordmark())),
      ),
    ));

    final mark = tester.getTopLeft(find.byType(Image));
    final name = tester.getTopLeft(find.text('STREAMIX'));

    expect(mark.dx, lessThan(name.dx),
        reason: 'a Latin wordmark does not mirror: the mark stays left of the name');
    expect(tester.widget<Text>(find.text('STREAMIX')).textDirection, TextDirection.ltr);
  });
}
