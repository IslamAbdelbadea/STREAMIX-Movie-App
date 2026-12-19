import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../core/responsive.dart';
import '../../widgets/back_arrow.dart';
import '../../widgets/movie_collection.dart';
import '../../widgets/status_views.dart';
import '../../widgets/tmdb_credit.dart';
import '../details/movie_details_screen.dart';
import '../shell/home_shell.dart';
import 'plays_cubit.dart';

class PlaysScreen extends StatefulWidget {
  const PlaysScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PlaysScreen()),
      );

  @override
  State<PlaysScreen> createState() => _PlaysScreenState();
}

class _PlaysScreenState extends State<PlaysScreen> {
  late final PlaysCubit _cubit;
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cubit = PlaysCubit(Services.movie)..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.t('plays')),
        leading: const AppBackButton(fallbackRoute: MainScreen.routeName),
      ),
      body: SafeArea(
        child: AppContent(
          child: BlocBuilder<PlaysCubit, PlaysState>(
          bloc: _cubit,
          builder: (context, state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _cubit.search,
                    style: TextStyle(color: scheme.onSurface, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: t.t('search_plays'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _controller,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) return const SizedBox.shrink();
                          return IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _controller.clear();
                              _cubit.search('');
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: Text(
                    t.t('plays_note'),
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11, height: 1.4),
                  ),
                ),
                Expanded(child: _body(state, t)),
              ],
            );
          },
          ),
        ),
      ),
    );
  }

  Widget _body(PlaysState state, LocalizationService t) {
    if (state.isLoading || state.isSearching) {
      return const MovieCollection(movies: [], skeletonCount: 8);
    }

    if (state.error != null && state.visible.isEmpty) {
      return ErrorView(
        message: state.error!,
        onRetry: () => state.hasQuery ? _cubit.search(state.query) : _cubit.load(),
        retryLabel: t.t('retry'),
      );
    }

    if (state.visible.isEmpty) {
      return EmptyView(message: t.t('no_results'), icon: Icons.theater_comedy_outlined);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!state.hasQuery)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Text(
              t.t('known_plays'),
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        Expanded(
          child: MovieCollection(
            movies: state.visible,
            onTapMovie: (movie) => MovieDetailsScreen.open(context, movie),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: TmdbCredit(),
        ),
      ],
    );
  }
}
