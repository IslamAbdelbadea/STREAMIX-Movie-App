import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/config/api_config.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/data/tmdb/movie_repository.dart';
import 'package:streamix/data/tmdb/tmdb_client.dart';

/// The bug this file pins down: the provider lookup always asked TMDb's film
/// endpoint, so a series page asked about a series id on the film namespace.
/// TMDb answered nothing useful and the page said it could not check where to
/// watch. Series now ask the series endpoint.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Uri> requests;

  MovieRepository repository() {
    requests = [];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(
        json.encode({
          'id': 1399,
          'results': {
            'EG': {
              'link': 'https://www.themoviedb.org/tv/1399/watch?locale=EG',
              'flatrate': [
                {'provider_id': 8, 'provider_name': 'Netflix', 'display_priority': 1},
              ],
            },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    return MovieRepository(client: TmdbClient(httpClient: client));
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TmdbClient.clearCache();
    await LocalizationService().init();
    ApiConfig.setRuntimeKey('test-key');
  });

  tearDown(() async {
    await TmdbClient.clearCache();
    LocalizationService().setLocale(const Locale('en'));
  });

  test('a series asks the series endpoint for providers', () async {
    final providers = await repository().watchProviders(1399, isTv: true);
    expect(requests.single.path, '/3/tv/1399/watch/providers');
    expect(providers.isEmpty, isFalse);
    expect(providers.providers.single.name, 'Netflix');
  });

  test('a film still asks the film endpoint for providers', () async {
    await repository().watchProviders(671);
    expect(requests.single.path, '/3/movie/671/watch/providers');
  });
}
