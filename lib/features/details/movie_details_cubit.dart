import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/movie_details.dart';
import '../../data/tmdb/movie_repository.dart';

class DetailsState {
  const DetailsState({this.details, this.isLoading = true, this.error});

  final MovieDetails? details;
  final bool isLoading;
  final String? error;
}

class MovieDetailsCubit extends Cubit<DetailsState> {
  MovieDetailsCubit(this._repository, this.movieId) : super(const DetailsState());

  final MovieRepository _repository;
  final int movieId;

  Future<void> load() async {
    emit(const DetailsState());
    try {
      final details = await _repository.details(movieId);
      emit(DetailsState(details: details, isLoading: false));
    } catch (error) {
      emit(DetailsState(isLoading: false, error: describeError(error)));
    }
  }
}
