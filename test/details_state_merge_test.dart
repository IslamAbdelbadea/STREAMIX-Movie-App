import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/services.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/data/ratings/rating_repository.dart';
import 'package:streamix/data/recommender/streamix_model.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/features/details/movie_details_cubit.dart';
import 'package:streamix/features/details/movie_details_screen.dart';
import 'package:streamix/widgets/watch_providers_row.dart';

const _film = Movie(id: 603, title: 'The Matrix', overview: '', voteAverage: 8.2, voteCount: 10);

class _Flaky extends MovieRepository {
  _Flaky({this.providers = const []});

  bool fail = true;
  final List<WatchProvider> providers;

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);

  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async {
    if (fail) throw Exception('network is down');
    return WatchProviders(region: 'EG', providers: providers);
  }

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async => const [];
}

class _Fake extends MovieRepository {
  _Fake({this.modelGate});

  /// Held open in the test so the on-device model row answers after the
  /// providers, which is the order that used to wipe "Where to watch".
  final Completer<void>? modelGate;

  @override
  Future<MovieDetails> details(int movieId, {bool isTv = false}) async =>
      const MovieDetails(movie: _film, cast: [], videos: [], similar: []);

  @override
  Future<WatchProviders> watchProviders(int movieId, {String region = 'EG', bool isTv = false}) async {
    return const WatchProviders(
      region: 'EG',
      providers: [WatchProvider(id: 8, name: 'Netflix')],
    );
  }

  @override
  Future<List<Movie>> byIds(List<int> tmdbIds) async {
    if (modelGate != null) await modelGate!.future;
    return const [
      Movie(id: 27205, title: 'Inception'),
      Movie(id: 157336, title: 'Interstellar'),
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await RatingRepository.instance.load();
    await LocalizationService().init();
    await StreamixModel.ensureLoaded();
  });

  tearDown(Services.reset);

  test('the model row does not wipe the providers when it lands last', () async {
    final gate = Completer<void>();
    Services.useMovie(_Fake(modelGate: gate));
    final cubit = MovieDetailsCubit(Services.movie, _film.id);

    final load = cubit.load();
    // Wait for the provider answer while the model row is still in flight: it
    // lands last, which is the order that used to clear them.
    for (var i = 0; i < 100 && cubit.state.providers == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(cubit.state.providers, isNotNull, reason: 'providers arrived first');
    gate.complete();
    await load;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final state = cubit.state;
    expect(state.similarFromModel, isNotNull, reason: 'the model row arrived');
    expect(state.providers, isNotNull, reason: 'the provider row survived it');
    expect(state.providers!.providers.single.name, 'Netflix');
    await cubit.close();
  });

  test('where to watch reports loading, then failed, empty, then ready', () async {
    final providers = <WatchProvider>[];
    final repository = _Flaky(providers: providers);
    Services.useMovie(repository);
    final cubit = MovieDetailsCubit(repository, _film.id);

    expect(cubit.state.providersStatus, ProvidersStatus.loading);
    await cubit.load();
    expect(cubit.state.providersStatus, ProvidersStatus.failed,
        reason: 'a failed lookup says so instead of showing nothing');

    repository.fail = false;
    await cubit.reloadProviders();
    expect(cubit.state.providersStatus, ProvidersStatus.empty,
        reason: 'TMDb answering with no providers is empty, not an error');

    providers.add(const WatchProvider(id: 8, name: 'Netflix'));
    await cubit.reloadProviders();
    expect(cubit.state.providersStatus, ProvidersStatus.ready);
    expect(cubit.state.providers!.providers.single.name, 'Netflix');

    await cubit.close();
  });

  testWidgets('the where-to-watch row is on the film page', (tester) async {
    Services.useMovie(_Fake());
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const MovieDetailsScreen(movie: _film),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(WatchProvidersRow), findsOneWidget,
        reason: 'Where to watch must be built for a film the model knows');
    expect(find.textContaining('Netflix'), findsWidgets);
  });
}
