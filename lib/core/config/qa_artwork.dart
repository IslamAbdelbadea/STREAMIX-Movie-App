import 'package:flutter/foundation.dart';

/// QA-only artwork.
///
/// TMDb's image host refuses to serve a web build whose origin it does not
/// know, so a captured screenshot of a web build has no pictures in it and the
/// layout cannot be judged. Building with
/// `--dart-define=QA_PLACEHOLDER_ARTWORK=true` swaps every piece of artwork for
/// a bundled placeholder, so a capture shows the real layout.
///
/// It cannot reach a release build: [enabled] is false in a release build even
/// if the define is passed, because the check is a compile-time constant that
/// the compiler folds away.
class QaArtwork {
  QaArtwork._();

  static const bool _requested = bool.fromEnvironment('QA_PLACEHOLDER_ARTWORK');

  /// Pure, so the release guard can be tested without building in release.
  @visibleForTesting
  static bool resolve({required bool requested, required bool releaseMode}) =>
      requested && !releaseMode;

  static bool get enabled => resolve(requested: _requested, releaseMode: kReleaseMode);

  static const List<String> posters = [
    'assets/images/placeholder/poster_1.png',
    'assets/images/placeholder/poster_2.png',
    'assets/images/placeholder/poster_3.png',
    'assets/images/placeholder/poster_4.png',
    'assets/images/placeholder/poster_5.png',
    'assets/images/placeholder/poster_6.png',
  ];

  static const List<String> backdrops = [
    'assets/images/placeholder/backdrop_1.png',
    'assets/images/placeholder/backdrop_2.png',
    'assets/images/placeholder/backdrop_3.png',
    'assets/images/placeholder/backdrop_4.png',
  ];

  /// Deterministic per id, so the same film keeps the same tone between builds
  /// and a grid does not look like one tile repeated.
  static String posterFor(int id) => posters[id.abs() % posters.length];

  static String backdropFor(int id) => backdrops[id.abs() % backdrops.length];

  /// The URL a widget should use. A real URL in a normal build; a placeholder
  /// in a QA build, even when the film has no artwork of its own.
  static String? poster(String? real, int id) => enabled ? posterFor(id) : real;

  static String? backdrop(String? real, int id) => enabled ? backdropFor(id) : real;
}
