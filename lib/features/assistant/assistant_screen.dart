import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../data/models/movie.dart';
import '../../widgets/back_arrow.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/skeleton.dart';
import '../details/movie_details_screen.dart';
import '../shell/home_shell.dart';
import 'assistant_engine.dart';
import 'assistant_history.dart';

/// The assistant, as a conversation: what you typed, what it found, and the
/// films themselves as cards you can open.
///
/// It looks like the rest of Streamix on purpose - the same cards, the same
/// spacing, the same two languages - because a chat box bolted onto the side
/// of an app reads as a different product.
class AssistantScreen extends StatefulWidget {
  static const String routeName = 'assistant';

  const AssistantScreen({super.key, this.engine});

  /// Injected in tests; the app uses the one over its own TMDb client.
  final AssistantEngine? engine;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

/// One turn in the conversation. Either something the person said, or what
/// came back.
class _Turn {
  _Turn.fromUser(this.text) : reply = null, thinking = false;
  _Turn.fromAssistant(this.reply) : text = null, thinking = false;
  _Turn.thinking()
      : text = null,
        reply = null,
        thinking = true;

  final String? text;
  final AssistantReply? reply;
  final bool thinking;
}

class _AssistantScreenState extends State<AssistantScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_Turn> _turns = [];
  final AssistantHistory _history = AssistantHistory.instance;
  late final AssistantEngine _engine =
      widget.engine ?? AssistantEngine(Services.movie);

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  /// The conversation from last time, before anything new is typed. An empty
  /// store leaves the greeting where it is.
  Future<void> _restore() async {
    await _history.load();
    if (!mounted || _history.isEmpty) return;
    setState(() {
      for (final entry in _history.entries) {
        final asked = entry.asked;
        _turns.add(asked != null
            ? _Turn.fromUser(asked)
            : _Turn.fromAssistant(entry.reply!));
      }
    });
    _toBottom();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final message = text.trim();
    if (message.isEmpty || _busy) return;

    // Whether the assistant just asked something. The engine uses it to ask a
    // different question the second time rather than the same one again.
    final askedBefore = _turns.isNotEmpty &&
        (_turns.last.reply?.choices.isNotEmpty ?? false);

    setState(() {
      _busy = true;
      _turns.add(_Turn.fromUser(message));
      _turns.add(_Turn.thinking());
      _input.clear();
    });
    _toBottom();

    final reply = await _engine.answer(message, askedBefore: askedBefore);
    if (!mounted) return;
    setState(() {
      _turns.removeLast();
      _turns.add(_Turn.fromAssistant(reply));
      _busy = false;
    });
    _toBottom();
    unawaited(_history.addAll([
      AssistantHistoryEntry.user(message),
      AssistantHistoryEntry.reply(reply),
    ]));
  }

  /// "More like these", asked about a film already on screen.
  Future<void> _moreLike(Movie movie) async {
    if (_busy) return;
    final t = LocalizationService();
    final asked = t.t('assistant_more_like_asked').replaceFirst('%s', movie.title);

    setState(() {
      _busy = true;
      _turns.add(_Turn.fromUser(asked));
      _turns.add(_Turn.thinking());
    });
    _toBottom();

    final reply = await _engine.similarTo(movie);
    if (!mounted) return;
    setState(() {
      _turns.removeLast();
      _turns.add(_Turn.fromAssistant(reply));
      _busy = false;
    });
    _toBottom();
    unawaited(_history.addAll([
      AssistantHistoryEntry.user(asked),
      AssistantHistoryEntry.reply(reply),
    ]));
  }

  Future<void> _clearConversation() async {
    final t = LocalizationService();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(t.t('clear_history_confirmation')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.t('clear_history')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _history.clear();
    if (!mounted) return;
    setState(_turns.clear);
  }

  void _toBottom() {
    // After the frame that added the turn, so the list has its new height.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: MainScreen.routeName),
        title: Text(t.t('assistant_title')),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: t.t('clear_history'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearConversation,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: _turns.isEmpty
                  ? _Greeting(onExample: _send)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      itemCount: _turns.length,
                      itemBuilder: (context, index) => _TurnView(
                        turn: _turns[index],
                        onChoice: _send,
                        onMoreLike: _moreLike,
                        onOpenFilm: (movie) => MovieDetailsScreen.open(context, movie),
                      ),
                    ),
            ),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                border: Border(top: BorderSide(color: scheme.outline)),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: t.t('assistant_hint'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: scheme.outline),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // The glyph is named explicitly in the theme's own on-colour:
                  // the filled button's default icon colour is not guaranteed
                  // to be readable against the accent in both themes.
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: IconButton.filled(
                      onPressed: _busy ? null : () => _send(_input.text),
                      tooltip: t.t('assistant_send'),
                      style: IconButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        disabledBackgroundColor:
                            scheme.surfaceContainerHighest,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the screen says before anyone has typed anything: what this can do,
/// and one line they can copy by tapping it.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.onExample});

  final void Function(String) onExample;

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_outlined, size: 44, color: scheme.primary),
          const SizedBox(height: 16),
          BidiText(
            t.t('assistant_can_do'),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
          ),
          const SizedBox(height: 22),
          // The examples are the same block as the sentence, not a link
          // floating below it: three things you can tap, close enough to read
          // as one offer rather than as two islands of text.
          Text(
            t.t('assistant_try'),
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final example in [
                t.t('assistant_example_90s'),
                t.t('assistant_choice_action_message'),
                t.t('assistant_example_like'),
              ])
                ActionChip(
                  label: Text(example),
                  onPressed: () => onExample(example),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView({
    required this.turn,
    required this.onChoice,
    required this.onMoreLike,
    required this.onOpenFilm,
  });

  final _Turn turn;
  final void Function(String) onChoice;
  final void Function(Movie) onMoreLike;
  final void Function(Movie) onOpenFilm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = LocalizationService();

    if (turn.thinking) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Text(t.t('assistant_thinking'),
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
            const SizedBox(width: 10),
            const SizedBox(width: 60, child: Skeleton(height: 12)),
          ],
        ),
      );
    }

    if (turn.text != null) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          margin: const EdgeInsets.only(top: 12, bottom: 4, left: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: BidiText(
            turn.text!,
            style: TextStyle(color: scheme.onPrimaryContainer, height: 1.4),
          ),
        ),
      );
    }

    final reply = turn.reply!;
    if (reply.hasPicks) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reply.understood != null && reply.understood!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8),
              child: BidiText(
                reply.understood!,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          SizedBox(
            height: 260,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: reply.picks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final pick = reply.picks[index];
                return MovieCard(
                  movie: pick.movie,
                  width: 124,
                  onTap: () => onOpenFilm(pick.movie),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: BidiText(
              reply.picks.first.reason,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ),
          // The obvious next question, one tap away, anchored on the first
          // film of the answer that is already on screen.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionChip(
              avatar: Icon(Icons.auto_awesome_outlined,
                  size: 16, color: scheme.primary),
              label: Text(t.t('assistant_more_like')),
              onPressed: () => onMoreLike(reply.picks.first.movie),
            ),
          ),
        ],
      );
    }

    // A sentence: either a question with something to tap, or the honest
    // answer when there is nothing to find.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: BidiText(reply.sentence ?? ''),
        ),
        if (reply.choices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in reply.choices)
                  ActionChip(
                    label: Text(choice.label),
                    onPressed: () => onChoice(choice.message),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
