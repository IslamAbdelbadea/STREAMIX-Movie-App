import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/browse/browse_cubit.dart';
import 'package:streamix/features/home/home_cubit.dart';
import 'package:streamix/features/plays/plays_cubit.dart';
import 'package:streamix/features/search/search_cubit.dart';

/// A request that has not come back yet. Opening the gate is the moment the
/// network answers, which is exactly when a closed cubit used to blow up.
class _Gate {
  final Completer<void> _completer = Completer<void>();

  void open() {
    if (!_completer.isCompleted) _completer.complete();
  }

  Future<T> wait<T>(T value) async {
    await _completer.future;
    return value;
  }
}

const _empty = PagedMovies(movies: <Movie>[], page: 1, totalPages: 1, totalResults: 0);

class _SlowMovies extends MovieRepository {
  _SlowMovies(this.gate);

  final _Gate gate;

  @override
  Future<PagedMovies> trending({int page = 1}) => gate.wait(_empty);
  @override
  Future<PagedMovies> topRated({int page = 1}) => gate.wait(_empty);
  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) => gate.wait(_empty);
  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) => gate.wait(<Movie>[]);
}

class _SlowSearch extends SearchRepository {
  _SlowSearch(this.gate);

  final _Gate gate;

  @override
  Future<PagedMedia> movies(String query, {int page = 1}) =>
      gate.wait(const PagedMedia.empty());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the home feed does not emit after the cubit is closed', () async {
    final gate = _Gate();
    final cubit = HomeCubit(_SlowMovies(gate));
    final seen = <HomeState>[];
    final subscription = cubit.stream.listen(seen.add);

    final load = cubit.load();
    await cubit.close();
    final before = seen.length;

    gate.open();
    await load; // an emit after close would surface here as a StateError
    await Future<void>.delayed(Duration.zero);

    expect(seen.length, before, reason: 'nothing may be emitted after close');
    await subscription.cancel();
  });

  test('browse does not emit after the cubit is closed', () async {
    final gate = _Gate();
    final cubit = BrowseCubit(_SlowMovies(gate));
    final seen = <BrowseState>[];
    final subscription = cubit.stream.listen(seen.add);

    final load = cubit.loadInitial();
    await cubit.close();
    final before = seen.length;

    gate.open();
    await load;
    await Future<void>.delayed(Duration.zero);

    expect(seen.length, before);
    await subscription.cancel();
  });

  test('plays does not emit after the cubit is closed', () async {
    final gate = _Gate();
    final cubit = PlaysCubit(_SlowMovies(gate));
    final seen = <PlaysState>[];
    final subscription = cubit.stream.listen(seen.add);

    final load = cubit.load();
    await cubit.close();
    final before = seen.length;

    gate.open();
    await load;
    await Future<void>.delayed(Duration.zero);

    expect(seen.length, before);
    await subscription.cancel();
  });

  test('search does not emit after the cubit is closed', () async {
    SharedPreferences.setMockInitialValues({});
    await SearchHistoryRepository.instance.load();

    final gate = _Gate();
    final cubit = SearchCubit(_SlowSearch(gate), SearchHistoryRepository.instance);
    final seen = <SearchState>[];
    final subscription = cubit.stream.listen(seen.add);

    cubit.submit('matrix');
    await cubit.close();
    final before = seen.length;

    gate.open();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(seen.length, before);
    await subscription.cancel();
  });
}
