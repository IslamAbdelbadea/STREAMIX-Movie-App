import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/sensitive_content.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/features/profile/visible_history.dart';

Movie _film(int id, String title) => Movie(id: id, title: title);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SensitiveContentService().resetForTesting();
    await SensitiveContentService().init();
  });

  tearDown(() => SensitiveContentService().resetForTesting());

  test('with the filter off every stored entry is shown', () async {
    final stored = [_film(1, 'One'), _film(2, 'Two')];

    expect(await visibleHistory(stored, isHidden: (_) async => true), stored);
  });

  test('with the filter on a hidden title leaves history entirely', () async {
    await SensitiveContentService().setEnabled(true);
    final stored = [_film(1, 'Kept'), _film(2, 'Hidden'), _film(3, 'Kept too')];

    final visible = await visibleHistory(
      stored,
      isHidden: (movie) async => movie.id == 2,
    );

    expect(visible.map((movie) => movie.title), ['Kept', 'Kept too'],
        reason: 'the order of the rest is unchanged');
  });

  test('an entry with no usable id is dropped rather than shown unchecked', () async {
    await SensitiveContentService().setEnabled(true);
    final stored = [_film(-1, 'No id'), _film(4, 'Fine')];

    final visible = await visibleHistory(stored, isHidden: (_) async => false);

    expect(visible.map((movie) => movie.title), ['Fine']);
  });

  test('a check that fails drops the entry instead of showing it unfiltered', () async {
    await SensitiveContentService().setEnabled(true);
    final stored = [_film(7, 'Unknown'), _film(8, 'Checked')];

    final visible = await visibleHistory(
      stored,
      isHidden: (movie) async {
        if (movie.id == 7) throw StateError('no answer');
        return false;
      },
    );

    expect(visible.map((movie) => movie.title), ['Checked']);
  });

  test('an empty history stays empty', () async {
    await SensitiveContentService().setEnabled(true);

    expect(await visibleHistory(const [], isHidden: (_) async => true), isEmpty);
  });
}
