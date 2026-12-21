import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/movie.dart';
import 'assistant_engine.dart';

/// One turn of the assistant conversation, in the shape it is stored.
///
/// A conversation that disappears when you leave the screen is not a
/// conversation. The last few turns are kept on the device, so opening the
/// assistant again shows what was already said and the films in an older
/// answer still open when tapped.
class AssistantHistoryEntry {
  AssistantHistoryEntry.user(String text)
      : asked = text,
        reply = null;

  AssistantHistoryEntry.reply(AssistantReply this.reply) : asked = null;

  /// What the person said. Null on a turn that is an answer.
  final String? asked;

  /// What came back. Null on a turn that is something the person said.
  final AssistantReply? reply;

  Map<String, dynamic> toJson() {
    final answer = reply;
    if (answer == null) return {'asked': asked};
    return {
      'picks': [
        for (final pick in answer.picks)
          {'movie': pick.movie.toJson(), 'reason': pick.reason},
      ],
      'sentence': answer.sentence,
      'understood': answer.understood,
      'choices': [
        for (final choice in answer.choices)
          {'label': choice.label, 'message': choice.message},
      ],
    };
  }

  /// Null when the row cannot be read back: a stored conversation from an
  /// older build is dropped rather than shown half-empty.
  static AssistantHistoryEntry? fromJson(Map<String, dynamic> json) {
    final asked = json['asked'] as String?;
    if (asked != null && asked.trim().isNotEmpty) {
      return AssistantHistoryEntry.user(asked);
    }

    final picks = <AssistantPick>[];
    for (final raw in (json['picks'] as List<dynamic>? ?? const <dynamic>[])) {
      if (raw is! Map) continue;
      final movie = raw['movie'];
      if (movie is! Map) continue;
      picks.add(AssistantPick(
        movie: Movie.fromJson(Map<String, dynamic>.from(movie)),
        reason: '${raw['reason'] ?? ''}',
      ));
    }

    final choices = <AssistantChoice>[];
    for (final raw in (json['choices'] as List<dynamic>? ?? const <dynamic>[])) {
      if (raw is! Map) continue;
      choices.add(AssistantChoice(
        label: '${raw['label'] ?? ''}',
        message: '${raw['message'] ?? ''}',
      ));
    }

    final understood = json['understood'] as String?;
    final sentence = json['sentence'] as String?;

    if (picks.isNotEmpty) {
      return AssistantHistoryEntry.reply(
        AssistantReply.picks(picks, understood: understood),
      );
    }
    if (sentence == null || sentence.trim().isEmpty) return null;
    if (choices.isNotEmpty) {
      return AssistantHistoryEntry.reply(
        AssistantReply.question(sentence, choices: choices),
      );
    }
    return AssistantHistoryEntry.reply(AssistantReply.sentence(sentence));
  }
}

/// The assistant conversation, kept on the device between visits.
///
/// The same storage the search history uses, and the same rule: it lives on
/// the phone, it is capped, and clearing it is one tap. Nothing here is sent
/// anywhere.
class AssistantHistory {
  AssistantHistory._();

  static final AssistantHistory instance = AssistantHistory._();

  static const String _prefsKey = 'assistant_history';

  /// Long enough to scroll back through, short enough that the stored value
  /// stays a few kilobytes. A conversation older than this is not what anyone
  /// opens the assistant for.
  static const int _maxEntries = 40;

  final List<AssistantHistoryEntry> _entries = [];

  List<AssistantHistoryEntry> get entries => List.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    _entries.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is! Map) continue;
          final entry = AssistantHistoryEntry.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (entry != null) _entries.add(entry);
        }
      } catch (error) {
        debugPrint('Assistant history could not be read: $error');
      }
    }
  }

  Future<void> addAll(Iterable<AssistantHistoryEntry> entries) async {
    if (entries.isEmpty) return;
    _entries.addAll(entries);
    if (_entries.length > _maxEntries) {
      _entries.removeRange(0, _entries.length - _maxEntries);
    }
    await _persist();
  }

  Future<void> clear() async {
    if (_entries.isEmpty) return;
    _entries.clear();
    await _persist();
  }

  /// The store is read fresh every time rather than held: it is a few
  /// kilobytes on the device, and a cached handle that outlives the data is how
  /// a conversation appears to come back after it was cleared.
  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      json.encode([for (final entry in _entries) entry.toJson()]),
    );
  }
}
