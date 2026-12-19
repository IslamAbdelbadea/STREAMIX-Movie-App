import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/widgets/movie_list_tile.dart';

/// A running time is a counted unit, not a label: on an Arabic page it has to
/// be Arabic, and "122 min" was the last place a Latin unit survived.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
  });

  testWidgets('an Arabic row shows the running time in Arabic', (tester) async {
    LocalizationService().setLocale(const Locale('ar'));

    const film = Movie(
      id: 603,
      title: 'The Matrix',
      overview: '',
      posterPath: '/en.jpg',
      runtime: 122,
    );

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: MovieListTile(movie: film)),
    ));
    await tester.pump();

    expect(find.textContaining(' min'), findsNothing,
        reason: 'no Latin unit on an Arabic page');
    expect(find.textContaining('س'), findsOneWidget,
        reason: 'the running time is in Arabic');
  });

  testWidgets('an English row keeps the English form', (tester) async {
    LocalizationService().setLocale(const Locale('en'));

    const film = Movie(
      id: 603,
      title: 'The Matrix',
      overview: '',
      posterPath: '/en.jpg',
      runtime: 122,
    );

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: MovieListTile(movie: film)),
    ));
    await tester.pump();

    expect(find.textContaining('2h 2m'), findsOneWidget);
  });
}
