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

/// The bug this file pins down: TMDb filters every appended block by the
/// request's `language`, so asking for a film in Arabic also asked for Arabic
/// trailers, and there are almost none. The trailer vanished in Arabic and
/// appeared in English. Videos are now fetched on their own, in English.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Uri> requests;

  MovieRepository repositoryFor(Map<String, dynamic> videos) {
    requests = [];
    final client = MockClient((request) async {
      requests.add(request.url);
      final path = request.url.path;
      if (path.endsWith('/videos')) {
        return http.Response(json.encode(videos), 200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response(
        json.encode({
          'id': 11,
          'title': 'Star Wars',
          'overview': '',
          'poster_path': '/p.jpg',
          'backdrop_path': '/b.jpg',
          'credits': {'cast': []},
          'similar': {'results': []},
          'images': {'posters': []},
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

  const videos = {
    'results': [
      {
        'key': 'abcdef12345',
        'name': 'Official Trailer',
        'site': 'YouTube',
        'type': 'Trailer',
        'official': true,
      },
      {'key': 'zzz', 'name': 'Featurette', 'site': 'YouTube', 'type': 'Featurette'},
    ],
  };

  test('in Arabic the film is Arabic and the videos are still English', () async {
    LocalizationService().setLocale(const Locale('ar'));
    final repository = repositoryFor(videos);

    final details = await repository.details(11);

    final detailsRequest = requests.firstWhere((u) => !u.path.endsWith('/videos'));
    final videosRequest = requests.firstWhere((u) => u.path.endsWith('/videos'));

    expect(detailsRequest.queryParameters['language'], 'ar-SA');
    expect(videosRequest.queryParameters['language'], 'en-US',
        reason: 'trailer keys are language independent and English is where they are');
    expect(detailsRequest.queryParameters['append_to_response'], isNot(contains('videos')),
        reason: 'an appended videos block would be filtered by the Arabic language');

    expect(details.trailerCandidates.first.key, 'abcdef12345');
    expect(details.trailerCandidates.first.official, isTrue);
  });

  test('in English the same trailer comes back', () async {
    LocalizationService().setLocale(const Locale('en'));
    final repository = repositoryFor(videos);

    final details = await repository.details(11);

    expect(details.videos.length, 2);
    expect(details.trailerCandidates.first.key, 'abcdef12345');
  });

  test('a film with no videos still loads', () async {
    LocalizationService().setLocale(const Locale('ar'));
    final repository = repositoryFor(const {'results': []});

    final details = await repository.details(11);

    expect(details.videos, isEmpty);
    expect(details.trailer, isNull);
    expect(details.movie.title, 'Star Wars');
  });
}
