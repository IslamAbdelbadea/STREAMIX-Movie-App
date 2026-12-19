import '../../core/sensitive_content.dart';
import '../../core/services.dart';
import '../../data/models/movie.dart';

/// The stored history entries the content filter lets through, in the order
/// they were kept.
///
/// History is a row of titles like any other, so the filter has to reach it: a
/// title it hides must not appear there even as a poster and a name. An entry
/// that cannot be checked - no usable id, or a check that fails - is dropped
/// rather than shown unfiltered, because showing it is the hole this closes.
Future<List<Movie>> visibleHistory(
  List<Movie> stored, {
  Future<bool> Function(Movie movie)? isHidden,
}) async {
  if (!SensitiveContentService().isEnabled) return stored;
  if (stored.isEmpty) return stored;

  final check = isHidden ?? _hiddenByFilter;
  final hidden = await Future.wait(stored.map((movie) async {
    if (movie.id <= 0) return true;
    try {
      return await check(movie);
    } catch (_) {
      return true;
    }
  }));

  return [
    for (var i = 0; i < stored.length; i++)
      if (!hidden[i]) stored[i],
  ];
}

/// The app's own answer for one film: the adult flag first, then the gate that
/// every other list in the app already goes through.
Future<bool> _hiddenByFilter(Movie movie) async {
  if (movie.adult) return true;
  return Services.movie.isSensitive(movie.id);
}
