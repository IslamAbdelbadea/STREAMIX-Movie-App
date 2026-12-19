import 'dart:async';

import 'package:flutter/material.dart';

import '../data/local/arabic_poster_store.dart';

import '../core/config/qa_artwork.dart';
import '../core/localization/localization_service.dart';
import '../core/services.dart';
import '../data/models/movie.dart';
import 'poster_image.dart';

/// Shows a film's poster, in Arabic when the app is in Arabic and TMDb has an
/// Arabic poster for that film.
///
/// The lookup is lazy and per card: one request the first time a card becomes
/// visible, cached afterwards for the rest of the session, so a row of twenty
/// films costs nothing until its cards are actually on screen. When TMDb has no
/// Arabic poster the default one stays, rather than the card going blank.
class LocalizedPoster extends StatefulWidget {
  const LocalizedPoster({
    super.key,
    required this.movie,
    this.borderRadius = 14,
    this.aspectRatio,
  });

  final Movie movie;
  final double borderRadius;
  final double? aspectRatio;

  /// Clears the session cache. Tests use it; the app never needs to.
  @visibleForTesting
  static void clearCache() => ArabicPosters.clear();

  /// Learns the Arabic posters for the cards a row is about to draw, without
  /// holding the render up. Rows above the fold call this; a row further down
  /// lets its cards ask for themselves when they are built.
  static void prewarm(Iterable<int> movieIds, {int cap = ArabicPosters.prewarmCap}) =>
      ArabicPosters.prewarm(movieIds, cap: cap);

  @override
  State<LocalizedPoster> createState() => _LocalizedPosterState();
}

class _LocalizedPosterState extends State<LocalizedPoster> {
  String? _arabicPath;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    if (LocalizationService().isArabic) _lookUp();
  }

  Future<void> _lookUp() async {
    if (_asked) return;
    _asked = true;
    final path = await ArabicPosters.pathFor(widget.movie.id);
    if (!mounted || path == null) return;
    setState(() => _arabicPath = path);
  }

  @override
  Widget build(BuildContext context) {
    final path = _arabicPath;
    final url = QaArtwork.poster(
      path == null ? widget.movie.posterUrl() : 'https://image.tmdb.org/t/p/w342$path',
      widget.movie.id,
    );
    return PosterImage(
      url: url,
      borderRadius: widget.borderRadius,
      aspectRatio: widget.aspectRatio,
    );
  }
}

/// One request per film, ever. The answer is kept on the phone, so a film
/// learned once never costs a request again, and only a few are in flight at a
/// time so a fast scroll does not open thirty sockets at once.
class ArabicPosters {
  static const int prewarmCap = 12;

  /// A ceiling on how many lookups one app session will ever issue, so a
  /// pathological case cannot run away with the person's data. Normal use never
  /// comes near it: a cold home load is about 112, and the ceiling only bites
  /// after several hundred distinct films have been seen in one session.
  static const int sessionBudget = 600;

  static int _issued = 0;

  /// How many lookups this session has issued. Tests read it.
  @visibleForTesting
  static int get issued => _issued;

  @visibleForTesting
  static void resetBudget() => _issued = 0;

  static final Map<int, String?> _cache = {};
  static final Map<int, Future<String?>> _inFlight = {};
  static int _active = 0;
  static const int _maxConcurrent = 3;
  static final List<Completer<void>> _waiting = [];

  static void clear() {
    _cache.clear();
    _inFlight.clear();
    _issued = 0;
  }

  /// Starts the lookups for a row's first [cap] cards and returns at once. A
  /// card the phone already knows is skipped, so this is a no-op on a second
  /// visit, and a lookup that fails is not retried.
  static void prewarm(Iterable<int> ids, {int cap = prewarmCap}) {
    var started = 0;
    for (final id in ids) {
      if (started >= cap) return;
      if (ArabicPosterStore.instance.knows(id)) continue;
      if (_inFlight.containsKey(id)) continue;
      started++;
      unawaited(pathFor(id));
    }
  }

  static Future<String?> pathFor(int id) {
    final store = ArabicPosterStore.instance;
    if (store.knows(id)) return Future.value(store.pathFor(id));
    if (_cache.containsKey(id)) return Future.value(_cache[id]);
    final existing = _inFlight[id];
    if (existing != null) return existing;
    if (_issued >= sessionBudget) return Future.value(null);
    _issued++;

    final completer = Completer<String?>();
    _inFlight[id] = completer.future;
    unawaited(_run(id, completer));
    return completer.future;
  }

  static Future<void> _run(int id, Completer<String?> completer) async {
    await _slot();
    try {
      final path = await Services.movie.arabicPosterPath(id);
      _cache[id] = path;
      // Kept on the phone: TMDb's answer never changes, including "none".
      unawaited(ArabicPosterStore.instance.remember(id, path));
      completer.complete(path);
    } catch (_) {
      // A failed lookup just leaves the default poster; it is not an error the
      // person needs to see.
      _cache[id] = null;
      completer.complete(null);
    } finally {
      _release();
    }
  }

  static Future<void> _slot() {
    if (_active < _maxConcurrent) {
      _active++;
      return Future.value();
    }
    final completer = Completer<void>();
    _waiting.add(completer);
    return completer.future;
  }

  static void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
      return;
    }
    _active--;
  }
}
