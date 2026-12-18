import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/paged_movies.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';
import 'package:streamix/features/browse/browse_cubit.dart';

class _FakeRepository extends MovieRepository {
  _FakeRepository({this.failOnPage});

  final int? failOnPage;
  final List<int> requestedPages = [];

  @override
  Future<PagedMovies> byGenre(int genreId, {int page = 1}) async {
    requestedPages.add(page);
    if (page == failOnPage) {
      throw const TmdbException('Network is down.', isNetworkIssue: true);
    }
    final movies = [
      Movie(id: page * 100, title: 'Page $page A'),
      Movie(id: page * 100 + 1, title: 'Page $page B'),
    ];
    return PagedMovies(movies: movies, page: page, totalPages: 3, totalResults: 6);
  }
}

void main() {
  test('loads the first page and then appends the next one', () async {
    final repository = _FakeRepository();
    final cubit = BrowseCubit(repository);

    await cubit.loadInitial();
    expect(cubit.state.movies.length, 2);
    expect(cubit.state.page, 1);
    expect(cubit.state.hasMore, isTrue);

    await cubit.loadMore();
    expect(cubit.state.movies.length, 4);
    expect(cubit.state.page, 2);
    expect(cubit.state.hasMore, isTrue);
  });

  test('never appends the same movie twice', () async {
    final repository = _FakeRepository();
    final cubit = BrowseCubit(repository);

    await cubit.loadInitial();
    await cubit.loadMore();
    final ids = cubit.state.movies.map((m) => m.id).toList();

    expect(ids.toSet().length, ids.length);
  });

  test('a failed extra page keeps the list that is already on screen', () async {
    final repository = _FakeRepository(failOnPage: 2);
    final cubit = BrowseCubit(repository);

    await cubit.loadInitial();
    await cubit.loadMore();

    expect(cubit.state.movies.length, 2, reason: 'the first page must survive');
    expect(cubit.state.error, isNull, reason: 'no error should replace the grid');
    expect(cubit.state.isLoadingMore, isFalse);
    expect(cubit.state.hasMore, isFalse, reason: 'stop retrying a broken page');
  });

  test('a failed first page reports an error the UI can show', () async {
    final repository = _FakeRepository(failOnPage: 1);
    final cubit = BrowseCubit(repository);

    await cubit.loadInitial();

    expect(cubit.state.movies, isEmpty);
    expect(cubit.state.error, 'Network is down.');
  });

  test('switching genre starts a fresh page 1', () async {
    final repository = _FakeRepository();
    final cubit = BrowseCubit(repository);

    await cubit.loadInitial();
    await cubit.loadMore();
    await cubit.selectGenre(35);

    expect(repository.requestedPages.last, 1);
    expect(cubit.state.source.genreId, 35);
    expect(cubit.state.page, 1);
  });
}
