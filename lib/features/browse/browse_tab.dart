import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_assets.dart';
import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import '../../data/tmdb/movie_repository.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_views.dart';
import 'browse_cubit.dart';

class BrowseTab extends StatefulWidget {
  const BrowseTab({super.key, this.initialGenreId = 28, this.title});

  final int initialGenreId;
  final String? title;

  @override
  State<BrowseTab> createState() => _BrowseTabState();
}

class _BrowseTabState extends State<BrowseTab> {
  late final BrowseCubit _cubit;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _cubit = BrowseCubit(MovieRepository(), initialGenreId: widget.initialGenreId)..loadInitial();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    // Ask for the next page before the person reaches the bottom.
    if (_scrollController.position.extentAfter < 500) {
      _cubit.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = BlocBuilder<BrowseCubit, BrowseState>(
      bloc: _cubit,
      builder: (context, state) {
        return Column(
          children: [
            if (widget.title == null) _buildGenreBar(state),
            Expanded(child: _buildGrid(state)),
          ],
        );
      },
    );

    if (widget.title == null) return Scaffold(body: SafeArea(child: body));

    return Scaffold(
      appBar: AppBar(title: Text(widget.title!)),
      body: body,
    );
  }

  Widget _buildGenreBar(BrowseState state) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: Genres.browse.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final genre = Genres.browse[index];
          final selected = genre.id == state.genreId;
          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: Text(
              LocalizationService().t(genre.label),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            selectedColor: Theme.of(context).colorScheme.primary,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onSelected: (_) => _cubit.selectGenre(genre.id),
          );
        },
      ),
    );
  }

  Widget _buildGrid(BrowseState state) {
    if (state.isLoading && state.movies.isEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: _gridDelegate,
        itemCount: 8,
        itemBuilder: (_, __) => const Skeleton(borderRadius: 14),
      );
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
      child: GridView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        gridDelegate: _gridDelegate,
        itemCount: state.movies.length + (state.isLoadingMore ? 2 : 0),
        itemBuilder: (context, index) {
          if (index >= state.movies.length) return const Skeleton(borderRadius: 14);
          return MovieCard(movie: state.movies[index], width: double.infinity);
        },
      ),
    );
  }

  static const SliverGridDelegateWithMaxCrossAxisExtent _gridDelegate =
      SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 150,
    childAspectRatio: 0.53,
    crossAxisSpacing: 12,
    mainAxisSpacing: 16,
  );
}
