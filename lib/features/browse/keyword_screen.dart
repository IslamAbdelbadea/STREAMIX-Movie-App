import 'package:flutter/material.dart';

import '../../core/localization/localization_service.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../core/services.dart';
import '../../data/models/keyword.dart';
import '../../data/models/movie.dart';
import '../../widgets/back_arrow.dart';
import '../../widgets/delayed_skeleton.dart';
import '../../widgets/movie_collection.dart';
import '../../widgets/status_views.dart';
import '../details/movie_details_screen.dart';
import '../shell/home_shell.dart';

/// Everything carrying one TMDb keyword, most popular first.
///
/// The same screen serves a chip on a title's page and a keyword suggested in
/// search, so tapping either lands on one list with one behaviour. Paging and
/// the content filter come from the repository, exactly as any other list.
class KeywordScreen extends StatefulWidget {
  const KeywordScreen({super.key, required this.keyword, this.isTv = false});

  final Keyword keyword;

  /// Series only, when the keyword was reached from a series. A keyword is not
  /// itself a film or a series, so the screen opens on films and can be asked
  /// for series instead.
  final bool isTv;

  static Future<void> open(BuildContext context, Keyword keyword, {bool isTv = false}) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => KeywordScreen(keyword: keyword, isTv: isTv)),
    );
  }

  @override
  State<KeywordScreen> createState() => _KeywordScreenState();
}

class _KeywordScreenState extends State<KeywordScreen> with SensitiveContentAware<KeywordScreen> {
  final ScrollController _scroll = ScrollController();
  final List<Movie> _movies = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  /// True when TMDb had titles for this keyword and the content filter hid all
  /// of them. The empty state then names the filter instead of saying nothing
  /// was found, because "nothing found" would be a lie.
  bool _hiddenByFilter = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 400) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final paged = await Services.movie.byKeyword(
        widget.keyword.id,
        page: _page + 1,
        isTv: widget.isTv,
      );
      if (!mounted) return;
      setState(() {
        _page = paged.page;
        _hasMore = paged.hasMore;
        final known = _movies.map((movie) => movie.id).toSet();
        _movies.addAll(paged.movies.where((movie) => known.add(movie.id)));
        if (_movies.isEmpty &&
            paged.totalResults > 0 &&
            SensitiveContentService().isEnabled) {
          _hiddenByFilter = true;
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  /// Start this keyword's grid again from page one: a title the old setting let
  /// through may now be hidden, and one it hid may now belong here.
  @override
  void onSensitiveContentChanged() {
    if (!mounted) return;
    setState(() {
      _movies.clear();
      _page = 0;
      _hasMore = true;
      _hiddenByFilter = false;
      _error = null;
    });
    _load();
  }

  void _retry() {
    setState(() {
      _error = null;
      _hasMore = true;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();

    return Scaffold(
      appBar: AppBar(
        title: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(widget.keyword.name, overflow: TextOverflow.ellipsis),
        ),
        leading: const AppBackButton(fallbackRoute: MainScreen.routeName),
      ),
      body: AppContent(
        maxWidth: 1100,
        child: Builder(
          builder: (context) {
            if (_movies.isEmpty && _error != null) {
              return ErrorView(
                message: _error!,
                onRetry: _retry,
                retryLabel: t.t('retry'),
              );
            }
            if (_movies.isEmpty) {
              if (_loading) {
                return const DelayedSkeleton(
                  child: MovieCollection(movies: [], skeletonCount: 8),
                );
              }
              if (_hiddenByFilter) {
                return EmptyView(
                  message: '${t.t('hidden_by_filter')}\n${t.t('hidden_by_filter_note')}',
                  icon: Icons.visibility_off_outlined,
                );
              }
              return EmptyView(
                message: t.t('no_results'),
                icon: Icons.movie_filter_outlined,
              );
            }
            return Column(
              children: [
                Expanded(
                  child: MovieCollection(
                    movies: _movies,
                    controller: _scroll,
                    onTapMovie: (movie) => MovieDetailsScreen.open(
                      context,
                      movie,
                      isTv: widget.isTv,
                    ),
                    skeletonCount: _loading ? 2 : 0,
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: TextButton(
                      onPressed: _retry,
                      child: Text(t.t('retry')),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
