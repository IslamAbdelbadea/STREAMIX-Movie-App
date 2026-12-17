import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/search/search_cubit.dart';

class _FakeRepository extends MovieRepository {
  final List<String> queries = [];

  @override
  Future<PagedMovies> search(String query, {int page = 1}) async {
    queries.add('$query:$page');
    if (query == 'boom') throw StateError('search failed');
    return PagedMovies(
      movies: [Movie(id: page, title: '$query page $page')],
      page: page,
      totalPages: 2,
      totalResults: 2,
    );
  }
}

void main() {
  test('one keystroke burst produces one request, not one per character', () async {
    final repository = _FakeRepository();
    final cubit = SearchCubit(repository);

    cubit.queryChanged('m');
    cubit.queryChanged('ma');
    cubit.queryChanged('mat');
    cubit.queryChanged('matr');
    cubit.queryChanged('matrix');

    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(repository.queries, ['matrix:1']);
    expect(cubit.state.results.single.title, 'matrix page 1');
  });

  test('clearing the field clears the results', () async {
    final repository = _FakeRepository();
    final cubit = SearchCubit(repository);

    cubit.queryChanged('heat');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    cubit.queryChanged('');

    expect(cubit.state.results, isEmpty);
    expect(cubit.state.hasQuery, isFalse);
  });

  test('loads the next page when scrolled', () async {
    final repository = _FakeRepository();
    final cubit = SearchCubit(repository);

    cubit.queryChanged('alien');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await cubit.loadMore();

    expect(cubit.state.results.length, 2);
    expect(cubit.state.page, 2);
    expect(cubit.state.hasMore, isFalse);
  });

  test('a failed search surfaces a message instead of throwing', () async {
    final repository = _FakeRepository();
    final cubit = SearchCubit(repository);

    cubit.queryChanged('boom');
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(cubit.state.error, isNotNull);
    expect(cubit.state.isSearching, isFalse);
  });
}
