import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';

/// A request for Arabic comes back with the original title when TMDb has no
/// Arabic translation, which is how a Malayalam title appeared on an Arabic
/// page. The display rule is Arabic, then English, never a third language.
void main() {
  test('an Arabic translation wins', () {
    final title = MovieRepository.pickLocalizedTitle([
      {'iso_639_1': 'en', 'data': {'title': 'The One'}},
      {'iso_639_1': 'ar', 'data': {'title': 'الواحد'}},
    ]);
    expect(title, 'الواحد');
  });

  test('with no Arabic, English is the fallback, not the original', () {
    final title = MovieRepository.pickLocalizedTitle([
      {'iso_639_1': 'ml', 'data': {'title': 'ഒന്ന്'}},
      {'iso_639_1': 'en', 'data': {'title': 'The One'}},
    ]);
    expect(title, 'The One');
  });

  test('with neither, the caller keeps what it has', () {
    final title = MovieRepository.pickLocalizedTitle([
      {'iso_639_1': 'ml', 'data': {'title': 'ഒന്ന്'}},
    ]);
    expect(title, isNull);
  });

  test('a series translation comes from name, not title', () {
    final title = MovieRepository.pickLocalizedTitle([
      {'iso_639_1': 'ar', 'data': {'name': 'صراع العروش'}},
    ]);
    expect(title, 'صراع العروش');
  });
}
