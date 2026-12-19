import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/config/api_config.dart';
import '../../core/error_messages.dart';
import '../../core/genres.dart';
import '../../core/localization/localization_service.dart';
import '../../data/models/movie.dart';
import '../../data/plays/play_catalog.dart';
import '../../data/tmdb/movie_repository.dart';

class GenreRow {
  const GenreRow({required this.genreId, required this.title, required this.movies});

  final int genreId;
  final String title;
  final List<Movie> movies;
}

class HomeFeed {
  const HomeFeed({
    required this.trending,
    required this.topRated,
    required this.rows,
    this.plays = const [],
  });

  final List<Movie> trending;
  final List<Movie> topRated;
  final List<GenreRow> rows;

  /// Theatre plays, which TMDb only holds as films. Empty is normal.
  final List<Movie> plays;

  bool get isEmpty => trending.isEmpty && topRated.isEmpty && rows.every((r) => r.movies.isEmpty);
}

abstract class HomeState {
  const HomeState();
}

class HomeLoading extends HomeState {
  const HomeLoading();
}

class HomeReady extends HomeState {
  const HomeReady(this.feed, {this.isRefreshing = false});

  final HomeFeed feed;
  final bool isRefreshing;

  HomeReady refreshing(bool value) => HomeReady(feed, isRefreshing: value);
}

class HomeFailure extends HomeState {
  const HomeFailure(this.message);

  final String message;
}

/// Loads the whole home feed once, in parallel, from the cached repository.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._repository) : super(const HomeLoading());

  final MovieRepository _repository;

  Future<void> load({bool refresh = false}) async {
    final current = state;
    if (current is HomeReady) {
      emit(current.refreshing(true));
    } else {
      emit(const HomeLoading());
    }

    try {
      final genreIds = ApiConfig.homeGenreIds;

      // Every request starts now; they resolve in parallel.
      final trendingFuture = _repository.trending();
      final topRatedFuture = _repository.topRated();
      final genreFutures = [for (final id in genreIds) _repository.byGenre(id)];
      // Plays are a bonus row: if TMDb is slow to answer for them, the home
      // feed still paints without them.
      final playsFuture = _repository
          .byIds(PlayCatalog.ids)
          .timeout(const Duration(seconds: 4))
          .catchError((_) => <Movie>[]);

      final trending = (await trendingFuture).movies;
      final topRated = (await topRatedFuture).movies;
      final genrePages = await Future.wait(genreFutures);
      final plays = await playsFuture;
      // The screen can be gone by now; emitting after close throws.
      if (isClosed) return;

      final rows = <GenreRow>[];
      for (var i = 0; i < genreIds.length; i++) {
        final movies = genrePages[i].movies;
        if (movies.isEmpty) continue;
        rows.add(GenreRow(
          genreId: genreIds[i],
          title: Genres.localizedName(genreIds[i], arabic: LocalizationService().isArabic),
          movies: movies,
        ));
      }

      emit(HomeReady(HomeFeed(
        plays: await _repository.filterSensitive(plays),
        trending: trending.take(8).toList(),
        topRated: topRated.take(12).toList(),
        rows: rows,
      )));
    } catch (error) {
      if (isClosed) return;
      if (current is HomeReady && !refresh) {
        emit(current.refreshing(false));
      } else if (current is HomeReady) {
        // Keep what we already showed rather than replacing it with an error.
        emit(current.refreshing(false));
      } else {
        emit(HomeFailure(describeError(error)));
      }
    }
  }
}
