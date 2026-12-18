import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/widgets/trailer_player.dart';

const _trailer = MovieVideo(key: 'aaa', name: 'Official trailer', site: 'YouTube', type: 'Trailer', official: true);
const _teaser = MovieVideo(key: 'bbb', name: 'Teaser', site: 'YouTube', type: 'Teaser');
const _other = MovieVideo(key: 'ccc', name: 'Featurette', site: 'YouTube', type: 'Featurette');

class _FakeHandle implements TrailerHandle {
  _FakeHandle(this.video);

  final MovieVideo video;
  final StreamController<TrailerEvent> _events =
      StreamController<TrailerEvent>.broadcast();
  bool disposed = false;

  @override
  Stream<TrailerEvent> get events => _events.stream;

  void fail() => _events.add(TrailerEvent.error);

  @override
  Widget view(BuildContext context) => const SizedBox.expand();

  @override
  void dispose() {
    disposed = true;
    _events.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
  });

  test('the embed carries the origin YouTube will accept', () {
    final vars = trailerPlayerParams.toMap();

    // Error 152: the page claiming to be youtube.com. The 5.x package default.
    expect(vars['origin'], isNot('https://www.youtube.com'));
    // Error 153: no origin at all.
    expect(vars['origin'], isNotNull);
    expect(vars['origin'], 'https://www.youtube-nocookie.com');
    expect(vars['widget_referrer'], vars['origin']);
    expect(vars['enablejsapi'], 1);
    expect(vars['playsinline'], 1);
    expect(vars['rel'], 0, reason: 'rel=0 keeps unrelated videos off the end');
    expect(vars['mute'], 1);
  });

  test('candidates go official trailers, trailers, teasers, then the rest', () {
    const details = MovieDetails(
      movie: Movie(id: 1, title: 'A film'),
      videos: [
        _other,
        _teaser,
        MovieVideo(key: 'zzz', name: 'Re-upload trailer', site: 'YouTube', type: 'Trailer'),
        _trailer,
        MovieVideo(key: 'vvv', name: 'Vimeo clip', site: 'Vimeo', type: 'Trailer'),
      ],
    );

    expect(details.trailerCandidates.map((v) => v.key).toList(), ['aaa', 'zzz', 'bbb', 'ccc']);
  });

  testWidgets('a video that will not play is followed by the next one', (tester) async {
    final created = <_FakeHandle>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: TrailerPlayer(
          videos: const [_trailer, _teaser],
          handleFactory: (video) {
            final handle = _FakeHandle(video);
            created.add(handle);
            return handle;
          },
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    expect(created.length, 1);
    expect(created.first.video.key, 'aaa');

    // YouTube says this one cannot be embedded.
    created.first.fail();
    await tester.pump();
    await tester.pump();

    expect(created.length, 2, reason: 'the next candidate is tried automatically');
    expect(created[1].video.key, 'bbb');
    expect(created.first.disposed, isTrue, reason: 'the dead player is torn down');
    expect(find.text(LocalizationService().t('trailer_unavailable')), findsNothing);
  });

  testWidgets('when every video fails the poster comes back with one way out',
      (tester) async {
    final created = <_FakeHandle>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        body: TrailerPlayer(
          videos: const [_trailer, _teaser],
          handleFactory: (video) {
            final handle = _FakeHandle(video);
            created.add(handle);
            return handle;
          },
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();

    created.last.fail();
    await tester.pump();
    await tester.pump();
    created.last.fail();
    await tester.pump();
    await tester.pump();

    expect(created.length, 2, reason: 'two videos, two attempts, then it stops');
    expect(find.text(LocalizationService().t('trailer_unavailable')), findsOneWidget);
    expect(find.text(LocalizationService().t('watch_on_youtube')), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing,
        reason: 'no dead play button left behind');
  });
}
