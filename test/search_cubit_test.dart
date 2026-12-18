import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/search/search_cubit.dart';

class _FakeSearch extends SearchRepository {
  _FakeSearch({this.totalPages = 2});

  final int totalPages;
  final List<String> calls = [];

  PagedMedia _page(String query, int page) => PagedMedia(
        items: [
          MediaItem(type: MediaType.movie, id: page, title: '$query page $page'),
        ],
        page: page,
        totalPages: totalPages,
      );

  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async {
    calls.add('movies:$query:$page');
    return _page(query, page);
  }

  @override
  Future<PagedMedia> series(String query, {int page = 1}) async {
    calls.add('series:$query:$page');
    return _page(query, page);
  }

  @override
  Future<PagedMedia> animation({
    required bool animeOnly,
    required bool excludeAnime,
    String query = '',
    int page = 1,
  }) async {
    calls.add('animation:$query:$page');
    return _page(query, page);
  }

  @override
  Future<PagedMedia> trendingSeries({int page = 1}) async {
    calls.add('trending:$page');
    return _page('trending', page);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SearchHistoryRepository history;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    history = SearchHistoryRepository.instance;
    await history.clear();
  });

  test('one keystroke burst produces one request', () async {
    final repository = _FakeSearch();
    final cubit = SearchCubit(repository, history);

    cubit.queryChanged('m');
    cubit.queryChanged('ma');
    cubit.queryChanged('mat');
    cubit.queryChanged('matrix');
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(repository.calls, ['movies:matrix:1']);
    expect(cubit.state.items.single.title, 'matrix page 1');
  });

  test('typing alone does not write to history; submitting does', () async {
    final repository = _FakeSearch();
    final cubit = SearchCubit(repository, history);

    cubit.queryChanged('alien');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(history.entries, isEmpty);

    cubit.submit('alien');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(history.entries.single.query, 'alien');
  });

  test('history can lose one row without losing the rest', () async {
    await history.add('dune');
    await history.add('heat');
    await history.add('alien');

    await history.remove('heat');

    expect(history.entries.map((e) => e.query), ['alien', 'dune']);
  });

  test('clear all empties the history', () async {
    await history.add('dune');
    await history.add('heat');
    await history.clear();
    expect(history.isEmpty, isTrue);
  });

  test('switching tab refetches for that tab', () async {
    final repository = _FakeSearch();
    final cubit = SearchCubit(repository, history);

    cubit.queryChanged('dune');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    cubit.setTab(SearchTabKind.series);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(repository.calls.last, 'series:dune:1');
    expect(cubit.state.tab, SearchTabKind.series);
  });

  test('an empty field on a filtered tab browses the filter instead', () async {
    final repository = _FakeSearch();
    final cubit = SearchCubit(repository, history);

    cubit.setTab(SearchTabKind.anime);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(cubit.state.isBrowsingFilter, isTrue);
    expect(repository.calls.last, 'animation::1');
  });

  test('paging appends and stops when the source is exhausted', () async {
    final repository = _FakeSearch(totalPages: 1);
    final cubit = SearchCubit(repository, history);

    cubit.queryChanged('heat');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await cubit.loadMore();

    expect(cubit.state.items.length, 1);
    expect(cubit.state.hasMore, isFalse);
  });
}
