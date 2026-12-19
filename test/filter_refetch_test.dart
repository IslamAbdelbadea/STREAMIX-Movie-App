import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/sensitive_content.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/local/search_history_repository.dart';
import 'package:streamix/data/models/keyword.dart';
import 'package:streamix/data/models/media_item.dart';
import 'package:streamix/data/models/person.dart';
import 'package:streamix/data/tmdb/search_repository.dart';
import 'package:streamix/features/search/search_tab.dart';

/// Counts every search the screen asks for, so a refetch is visible as a
/// second call for the same words.
class _CountingSearch extends SearchRepository {
  final List<String> calls = [];

  @override
  Future<PagedMedia> movies(String query, {int page = 1}) async {
    calls.add(query);
    return PagedMedia(
      items: [MediaItem(id: 603, type: MediaType.movie, title: 'The Matrix', overview: '')],
      page: page,
      totalPages: 1,
    );
  }

  @override
  Future<List<Keyword>> keywords(String query, {int limit = 8}) async => const [];

  @override
  Future<PagedPeople> people(String query, {int page = 1}) async => const PagedPeople.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    Services.reset();
    SensitiveContentService().resetForTesting();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SensitiveContentService().resetForTesting();
    await SensitiveContentService().init();
    await LocalizationService().init();
    await SearchHistoryRepository.instance.load();
    await SearchHistoryRepository.instance.clear();
  });

  testWidgets('flipping the filter re-runs the query that is on screen',
      (tester) async {
    final repository = _CountingSearch();
    Services.useSearch(repository);

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const Scaffold(body: SearchTab()),
    ));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'matrix');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(repository.calls, ['matrix']);
    expect(find.text('The Matrix'), findsOneWidget);

    // The person turns the filter on in Settings. The grid is already drawn, so
    // the screen has to fetch the same query again rather than wait for a retype.
    await SensitiveContentService().setEnabled(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repository.calls, ['matrix', 'matrix'],
        reason: 'the visible query is searched again with the new setting');

    // And again when it goes back off.
    await SensitiveContentService().setEnabled(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repository.calls, ['matrix', 'matrix', 'matrix']);
  });
}
