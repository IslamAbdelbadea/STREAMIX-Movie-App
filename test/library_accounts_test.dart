import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/data/models/movie.dart';

String film(int id, String title) => jsonEncode({
      'id': id,
      'title': title,
      'poster_path': '/poster$id.jpg',
      'overview': 'About $title.',
      'release_date': '2001-01-01',
      'vote_average': 7.5,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final library = LibraryRepository.instance;

  setUp(() {
    library.reset();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> signIn(String uid) async {
    library.debugUid = uid;
    await library.onAccountChanged();
  }

  Future<void> signOut() async {
    library.debugUid = null;
    await library.onAccountChanged();
  }

  test('a guest library moves into the account on the first sign-in', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'history': ['680'],
      'movie_json_550': film(550, 'Fight Club'),
      'movie_json_680': film(680, 'Pulp Fiction'),
    });
    await library.load();
    expect(library.watchlistCount, 1);

    await signIn('uid-a');

    expect(library.watchlistCount, 1);
    expect(library.watchlist.single.title, 'Fight Club');
    expect(library.historyCount, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('watchlist_uid-a'), ['550']);
    // The guest keys are emptied, so the next account inherits nothing.
    expect(prefs.getStringList('watchlist'), isNull);
  });

  test('a second account on the same phone starts clean', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'movie_json_550': film(550, 'Fight Club'),
    });
    await library.load();
    await signIn('uid-a');
    expect(library.watchlistCount, 1);

    await signOut();
    expect(library.watchlistCount, 0);

    await signIn('uid-b');
    expect(library.watchlistCount, 0);
    expect(library.watchlist, isEmpty);
  });

  test('signing back in shows that account\'s own films', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'movie_json_550': film(550, 'Fight Club'),
    });
    await library.load();
    await signIn('uid-a');
    await signOut();
    await signIn('uid-a');

    expect(library.watchlistCount, 1);
    expect(library.watchlist.single.title, 'Fight Club');
  });

  test('the move happens once per account and never duplicates', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'movie_json_550': film(550, 'Fight Club'),
    });
    await library.load();
    await signIn('uid-a');
    await signIn('uid-a');
    expect(library.watchlistCount, 1);

    // Someone uses guest mode again, then signs back into the same account.
    await signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('watchlist', ['680']);
    await prefs.setString('movie_json_680', film(680, 'Pulp Fiction'));
    await library.load();
    await signIn('uid-a');

    expect(library.watchlistCount, 1);
    expect(library.watchlist.single.title, 'Fight Club');
  });

  test('a guest library that never signed in is untouched', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'movie_json_550': film(550, 'Fight Club'),
    });
    await library.load();

    expect(library.watchlistCount, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('library_guest_migrated_uid-a'), isNull);
  });

  test('one account\'s films are never in another account\'s keys', () async {
    SharedPreferences.setMockInitialValues({
      'watchlist': ['550'],
      'movie_json_550': film(550, 'Fight Club'),
    });
    await library.load();
    await signIn('uid-a');
    await signOut();
    await signIn('uid-b');
    await library.toggleWatchlist(Movie.fromStoredJson({
      'id': 680,
      'title': 'Pulp Fiction',
      'poster_path': '/poster680.jpg',
    }));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('watchlist_uid-a'), ['550']);
    expect(prefs.getStringList('watchlist_uid-b'), ['680']);
    expect(prefs.getStringList('watchlist'), isNull);
  });
}
