import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/search/search_cubit.dart';
import 'package:streamix/features/search/search_tab.dart';

class _FakeSearch extends SearchRepository {
  final List<String> queries = [];

  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async {
    queries.add(query);
    return PagedMedia(
      items: [
        MediaItem(id: 603, type: MediaType.movie, title: 'The Matrix', overview: ''),
      ],
      page: page,
      totalPages: 1,
    );
  }

  @override
  Future<PagedMedia> trendingSeries({int page = 1}) async {
    queries.add('');
    return PagedMedia(
      items: [
        MediaItem(id: 1399, type: MediaType.tv, title: 'A series', overview: ''),
      ],
      page: page,
      totalPages: 1,
    );
  }

  @override
  Future<PagedPeople> people(String query, {int page = 1}) async {
    queries.add(query);
    return const PagedPeople.empty();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Services.reset);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    await SearchHistoryRepository.instance.load();
    await SearchHistoryRepository.instance.clear();
  });

  test('only a submitted search is recorded, and only once', () async {
    final repository = _FakeSearch();
    final history = SearchHistoryRepository.instance;
    final cubit = SearchCubit(repository, history);
    addTearDown(cubit.close);

    // Typing searches, but it is not a search the person asked for.
    cubit.queryChanged('mat');
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(history.entries, isEmpty, reason: 'typing alone records nothing');

    // Neither is switching tab while the field holds that text.
    cubit.setTab(SearchTabKind.series);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(history.entries, isEmpty, reason: 'a tab switch is not a search');

    cubit.submit('matrix');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(history.entries.map((e) => e.query).toList(), ['matrix']);

    // Submitting it again keeps one entry rather than two.
    cubit.submit('matrix');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(history.entries.map((e) => e.query).toList(), ['matrix']);

    await cubit.close();
  });

  testWidgets('an empty field shows the history and no results',
      (tester) async {
    Services.useSearch(_FakeSearch());
    await SearchHistoryRepository.instance.add('inception');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const Scaffold(body: SearchTab()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(LocalizationService().t('recent_searches')), findsOneWidget);
    expect(find.text('inception'), findsOneWidget);
    expect(find.text('A series'), findsNothing,
        reason: 'nothing is browsed until something is typed');

    // Typing brings the results in and the history goes.
    await tester.enterText(find.byType(TextField), 'matrix');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('The Matrix'), findsOneWidget);
    expect(find.text(LocalizationService().t('recent_searches')), findsNothing);
  });
}
