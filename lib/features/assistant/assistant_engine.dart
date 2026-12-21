import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import '../../data/models/movie.dart';
import '../../data/tmdb/movie_repository.dart';
import 'assistant_intent.dart';

/// One film the assistant offers, and why it offered it.
class AssistantPick {
  const AssistantPick({required this.movie, required this.reason});

  final Movie movie;
  final String reason;
}

/// One thing a person can tap instead of typing it.
class AssistantChoice {
  const AssistantChoice({required this.label, required this.message});

  final String label;

  /// What gets sent when it is tapped: a real sentence, so the same parser
  /// handles it and there is no second code path to keep in step.
  final String message;
}

/// What the assistant says back.
///
/// Either films, or one sentence about what it can do. There is no third kind:
/// it never invents a title, and it never answers a question it cannot answer
/// as though it had.
class AssistantReply {
  const AssistantReply.picks(this.picks, {this.understood})
      : sentence = null,
        choices = const <AssistantChoice>[];

  const AssistantReply.sentence(this.sentence)
      : picks = const <AssistantPick>[],
        understood = null,
        choices = const <AssistantChoice>[];

  /// A question back, with something concrete to tap. "Tell me more" is not a
  /// question a person can answer usefully.
  const AssistantReply.question(this.sentence, {required this.choices})
      : picks = const <AssistantPick>[],
        understood = null;

  final List<AssistantPick> picks;
  final String? sentence;
  final List<AssistantChoice> choices;

  /// The parsed request, so the screen can show what it thought was asked.
  final String? understood;

  bool get hasPicks => picks.isNotEmpty;
}

/// The in-app assistant: a parser over TMDb, not a language model.
///
/// It answers what the app's own data can answer - genre, year, how long you
/// have, something like a film you name, or a surprise - and says so plainly
/// when a sentence asks for anything else. Every reply is a real film from
/// TMDb, through the same content gate as the rest of the app, so the sensitive
/// filter applies here exactly as it does on every other screen.
class AssistantEngine {
  AssistantEngine(this._repository);

  final MovieRepository _repository;

  static const int maxPicks = 6;

  /// [askedBefore] is true when the previous thing the assistant said was a
  /// question. Asking the same question twice is what makes an assistant feel
  /// broken, so a second message it cannot use gets a different question with
  /// different answers to tap.
  Future<AssistantReply> answer(String text, {bool askedBefore = false}) async {
    final intent = parseAssistantIntent(text);
    final t = LocalizationService();

    if (intent.likeTitle != null) {
      return _like(intent.likeTitle!);
    }

    if (intent.isEmpty) {
      // Not a failure, and not a guess: a request with nothing usable in it
      // gets one short question with concrete answers to tap, so the next
      // message is one the assistant can actually act on.
      return AssistantReply.question(
        askedBefore ? t.t('assistant_ask_again') : t.t('assistant_ask'),
        choices: askedBefore
            ? [
                AssistantChoice(
                  label: t.t('assistant_choice_nineties'),
                  message: t.t('assistant_choice_nineties_message'),
                ),
                AssistantChoice(
                  label: t.t('assistant_choice_2010s'),
                  message: t.t('assistant_choice_2010s_message'),
                ),
                AssistantChoice(
                  label: t.t('assistant_choice_surprise'),
                  message: t.t('assistant_choice_surprise_message'),
                ),
              ]
            : [
                AssistantChoice(
                  label: t.t('assistant_choice_comedy'),
                  message: t.t('assistant_choice_comedy_message'),
                ),
                AssistantChoice(
                  label: t.t('assistant_choice_action'),
                  message: t.t('assistant_choice_action_message'),
                ),
                AssistantChoice(
                  label: t.t('assistant_choice_surprise'),
                  message: t.t('assistant_choice_surprise_message'),
                ),
              ],
      );
    }

    return _discover(intent);
  }

  Future<AssistantReply> _like(String title) async {
    final t = LocalizationService();
    final found = await _repository.search(title);
    if (found.movies.isEmpty) {
      return AssistantReply.sentence(
        t.t('assistant_no_such_film').replaceFirst('%s', title),
      );
    }
    return similarTo(found.movies.first);
  }

  /// More films like [anchor], for a film already in hand.
  ///
  /// "More like these" is asked about a card on screen, so there is no reason
  /// to search the title again and risk landing on a different film: this goes
  /// straight to the same similar list the typed request uses.
  Future<AssistantReply> similarTo(Movie anchor) async {
    final t = LocalizationService();
    final similar = await _repository.similar(anchor.id);
    final visible = await _repository.filterSensitive(similar.movies);
    if (visible.isEmpty) {
      return AssistantReply.sentence(
        t.t('assistant_nothing_like').replaceFirst('%s', anchor.title),
      );
    }

    final reason = t
        .t('assistant_because_like')
        .replaceFirst('%s', anchor.title);
    return AssistantReply.picks([
      for (final movie in visible.take(maxPicks))
        AssistantPick(movie: movie, reason: reason),
    ], understood: anchor.title);
  }

  Future<AssistantReply> _discover(AssistantIntent intent) async {
    final t = LocalizationService();
    final byRating = intent.genres.isNotEmpty ||
        intent.yearFrom != null ||
        intent.maxRuntime != null;

    final page = await _repository.discover(
      genreId: intent.genres.isEmpty ? null : intent.genres.first,
      // "Best" rather than "popular" when the person narrowed the field: a
      // genre filter with the popularity sort returns whatever is new.
      sortBy: byRating ? 'vote_average.desc' : 'popularity.desc',
      minVotes: 200,
      yearFrom: intent.yearFrom,
      yearTo: intent.yearTo,
      maxRuntime: intent.maxRuntime,
    );

    final visible = await _repository.filterSensitive(page.movies);
    final reason = describeIntent(intent);

    if (visible.isEmpty) {
      return AssistantReply.sentence(t.t('assistant_nothing_found'));
    }

    return AssistantReply.picks([
      for (final movie in visible.take(maxPicks))
        AssistantPick(movie: movie, reason: reason),
    ], understood: reason);
  }

  /// The request in words, so the person can see what was understood:
  /// "Action · the nineties · under two hours".
  static String describeIntent(AssistantIntent intent) {
    final t = LocalizationService();
    final parts = <String>[];

    for (final id in intent.genres) {
      final label = Genres.byId[id];
      if (label != null) parts.add(t.t(label));
    }

    if (intent.yearFrom != null && intent.yearTo != null) {
      parts.add(intent.yearFrom == intent.yearTo
          ? '${intent.yearFrom}'
          : '${intent.yearFrom}–${intent.yearTo}');
    } else if (intent.yearFrom != null) {
      parts.add('${t.t('assistant_after')} ${intent.yearFrom}');
    } else if (intent.yearTo != null) {
      parts.add('${t.t('assistant_before')} ${intent.yearTo}');
    }

    if (intent.maxRuntime != null) {
      parts.add('${t.t('assistant_under')} ${t.runtimeLabel(intent.maxRuntime!)}');
    }

    return parts.join(' · ');
  }
}
