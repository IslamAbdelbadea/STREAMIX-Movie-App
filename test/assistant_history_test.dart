import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/features/assistant/assistant_engine.dart';
import 'package:streamix/features/assistant/assistant_history.dart';

const _heat = Movie(
  id: 949,
  title: 'Heat',
  posterPath: '/heat.jpg',
  releaseDate: '1995-12-15',
  voteCount: 4000,
  voteAverage: 8.3,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    LocalizationService().setLocale(const Locale('en'));
    await AssistantHistory.instance.clear();
  });

  test('a conversation comes back the way it went in', () async {
    await AssistantHistory.instance.addAll([
      AssistantHistoryEntry.user('action films from the 90s'),
      AssistantHistoryEntry.reply(AssistantReply.picks([
        AssistantPick(movie: _heat, reason: 'Action · 1990–1999'),
      ], understood: 'Action · 1990–1999')),
    ]);

    // A second visit reads the store from scratch, as the screen does.
    final reloaded = AssistantHistory.instance;
    await reloaded.load();

    expect(reloaded.entries, hasLength(2));
    expect(reloaded.entries.first.asked, 'action films from the 90s');
    final reply = reloaded.entries.last.reply!;
    expect(reply.picks.single.movie.title, 'Heat');
    expect(reply.picks.single.movie.posterPath, '/heat.jpg',
        reason: 'a restored card has to draw the same poster');
    expect(reply.picks.single.reason, 'Action · 1990–1999');
    expect(reply.understood, 'Action · 1990–1999');
  });

  test('a question keeps its tappable answers', () async {
    await AssistantHistory.instance.addAll([
      AssistantHistoryEntry.reply(AssistantReply.question(
        'What are you in the mood for?',
        choices: const [
          AssistantChoice(label: 'Something funny', message: 'something funny'),
          AssistantChoice(label: 'Surprise me', message: 'surprise me'),
        ],
      )),
    ]);

    await AssistantHistory.instance.load();
    final reply = AssistantHistory.instance.entries.single.reply!;

    expect(reply.sentence, 'What are you in the mood for?');
    expect(reply.choices.map((c) => c.label), ['Something funny', 'Surprise me']);
    expect(reply.choices.last.message, 'surprise me');
  });

  test('the store is capped, keeping the newest turns', () async {
    await AssistantHistory.instance.addAll([
      for (var i = 0; i < 60; i++) AssistantHistoryEntry.user('message $i'),
    ]);

    await AssistantHistory.instance.load();
    final entries = AssistantHistory.instance.entries;

    expect(entries, hasLength(40));
    expect(entries.last.asked, 'message 59');
    expect(entries.first.asked, 'message 20');
  });

  test('clearing empties the store, not just the screen', () async {
    await AssistantHistory.instance
        .addAll([AssistantHistoryEntry.user('action films')]);
    await AssistantHistory.instance.clear();
    await AssistantHistory.instance.load();

    expect(AssistantHistory.instance.isEmpty, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('assistant_history'), isNot(contains('action films')));
  });

  test('a stored conversation it cannot read is dropped, not shown broken',
      () async {
    SharedPreferences.setMockInitialValues({
      'assistant_history': json.encode([
        {'asked': 'still fine'},
        {'picks': 'not a list'},
        {'nothing': true},
      ]),
    });

    await AssistantHistory.instance.load();

    expect(AssistantHistory.instance.entries, hasLength(1),
        reason: 'the one readable turn survives');
    expect(AssistantHistory.instance.entries.single.asked, 'still fine');
  });

  test('rubbish in the store does not throw', () async {
    SharedPreferences.setMockInitialValues({'assistant_history': '{not json'});
    await AssistantHistory.instance.load();
    expect(AssistantHistory.instance.isEmpty, isTrue);
  });
}
