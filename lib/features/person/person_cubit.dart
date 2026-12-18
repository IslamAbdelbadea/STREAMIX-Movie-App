import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error_messages.dart';
import '../../data/models/person.dart';
import '../../data/tmdb/person_repository.dart';

class PersonState {
  const PersonState({this.credits, this.isLoading = true, this.error});

  final PersonCredits? credits;
  final bool isLoading;
  final String? error;
}

class PersonCubit extends Cubit<PersonState> {
  PersonCubit(this._repository, this.personId) : super(const PersonState());

  final PersonRepository _repository;
  final int personId;

  Future<void> load() async {
    emit(const PersonState());
    try {
      final credits = await _repository.credits(personId);
      if (isClosed) return;
      emit(PersonState(credits: credits, isLoading: false));
    } catch (error) {
      if (isClosed) return;
      emit(PersonState(isLoading: false, error: describeError(error)));
    }
  }
}
