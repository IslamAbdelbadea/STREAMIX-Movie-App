import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/config/qa_artwork.dart';
import 'package:streamix/data/models/movie.dart';

void main() {
  test('the placeholder switch can never reach a release build', () {
    // The define is passed, the build is release: refused.
    expect(QaArtwork.resolve(requested: true, releaseMode: true), isFalse);
    // The define is passed in a QA build: allowed.
    expect(QaArtwork.resolve(requested: true, releaseMode: false), isTrue);
    // No define: off, whatever the build.
    expect(QaArtwork.resolve(requested: false, releaseMode: false), isFalse);
    expect(QaArtwork.resolve(requested: false, releaseMode: true), isFalse);
  });

  test('this build is not a placeholder build', () {
    expect(QaArtwork.enabled, isFalse,
        reason: 'the test build does not pass QA_PLACEHOLDER_ARTWORK');
  });

  test('a normal build passes real URLs straight through', () {
    expect(QaArtwork.poster('https://image.tmdb.org/t/p/w500/x.jpg', 603),
        'https://image.tmdb.org/t/p/w500/x.jpg');
    expect(QaArtwork.poster(null, 603), isNull);
    expect(QaArtwork.backdrop(null, 603), isNull);

    const film = Movie(id: 603, title: 'The Matrix', posterPath: '/x.jpg');
    expect(film.posterUrl(), contains('image.tmdb.org'));
  });

  test('the placeholders ship, and they are not all the same picture', () {
    final posters = QaArtwork.posters;
    final backdrops = QaArtwork.backdrops;

    expect(posters.length, greaterThanOrEqualTo(4),
        reason: 'a grid of one repeated tile is not a layout check');
    expect(backdrops.length, greaterThanOrEqualTo(2));

    for (final path in [...posters, ...backdrops]) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path must ship with the app');
      expect(file.lengthSync(), greaterThan(1000));
    }

    final sizes = posters.map((p) => File(p).lengthSync()).toSet();
    expect(sizes.length, posters.length,
        reason: 'each placeholder is a different picture');

    // Deterministic, and spread across the set.
    expect(QaArtwork.posterFor(603), QaArtwork.posterFor(603));
    expect({for (var id = 0; id < 12; id++) QaArtwork.posterFor(id)}.length,
        posters.length);
  });
}
