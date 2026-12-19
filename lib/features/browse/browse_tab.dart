import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_assets.dart';
import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../widgets/movie_collection.dart';
import '../../widgets/status_views.dart';
import 'browse_cubit.dart';

class BrowseTab extends StatefulWidget {
  const BrowseTab(
      {super.key, this.source = const BrowseSource.genre(28), this.title});

  final BrowseSource source;
  final String? title;

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> with SensitiveContentAware<BrowseTab> {
  late final BrowseCubit _cubit;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _cubit = BrowseCubit(Services.movie, source: widget.source)..loadInitial();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    // Ask for the next page before the person reaches the bottom.
    if (_scrollController.position.extentAfter < 500) {
      _cubit.loadMore();
    }
  }

  /// Reload the first page of this list: the filter decides what belongs in it.
  @override
  void onSensitiveContentChanged() => _cubit.refresh();

  @override
  void dispose() {
    _scrollController.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = AppContent(
      centered: false,
      child: BlocBuilder<BrowseCubit, BrowseState>(
        bloc: _cubit,
        builder: (context, state) {
          return Column(
            children: [
              if (widget.source.kind == BrowseKind.genre) _buildGenreBar(state),
              Expanded(child: _buildGrid(state)),
            ],
          );
        },
      ),
    );

    if (widget.title == null) return Scaffold(body: SafeArea(child: body));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title!),
        actions: const [CollectionViewToggle(), SizedBox(width: 4)],
      ),
      body: body,
    );
  }

  Widget _buildGenreBar(BrowseState state) {
    // The layout switch sits at the end of the genre row: this tab is the main
    // place posters are browsed, so the choice belongs on it, not only on the
    // see-all screens.
    return Row(
      children: [
        Expanded(child: _genreChips(state)),
        const CollectionViewToggle(),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _genreChips(BrowseState state) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: Genres.browse.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final genre = Genres.browse[index];
          final selected = genre.id == state.source.genreId;
          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: Text(
              LocalizationService().t(genre.label),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            selectedColor: Theme.of(context).colorScheme.primary,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
            side: BorderSide.none,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onSelected: (_) => _cubit.selectGenre(genre.id),
          );
        },
      ),
    );
  }

  Widget _buildGrid(BrowseState state) {
    if (state.isLoading && state.movies.isEmpty) {
      return const MovieCollection(movies: [], skeletonCount: 8);
    }

    if (state.error != null && state.movies.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: _cubit.refresh,
        retryLabel: LocalizationService().t('retry'),
      );
    }

    if (state.movies.isEmpty) {
      return EmptyView(message: LocalizationService().t('no_results'));
    }

    return RefreshIndicator(
      color: AppAssets.primary,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      onRefresh: _cubit.refresh,
      child: MovieCollection(
        movies: state.movies,
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        skeletonCount: state.isLoadingMore ? 2 : 0,
      ),
    );
  }
}
