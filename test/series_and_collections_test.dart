import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/data/models/movie_details.dart';

/// Series seasons and saga parts, straight off the TMDb response shapes.
void main() {
  test('a series carries its seasons, in order, without the specials', () {
    final details = MovieDetails(
      movie: const Movie(id: 1399, title: 'Game of Thrones'),
      seasons: TvSeason.listFrom([
        {'season_number': 2, 'name': 'Season 2', 'episode_count': 10},
        {'season_number': 0, 'name': 'Specials', 'episode_count': 4},
        {'season_number': 1, 'name': 'Season 1', 'episode_count': 10},
      ]),
    );
    expect(details.seasons.map((s) => s.seasonNumber), [1, 2]);
    expect(details.isSeries, isTrue);
  });

  test('a season number of zero is the specials and is not offered', () {
    final details = MovieDetails(
      movie: const Movie(id: 1399, title: 'Game of Thrones'),
      seasons: TvSeason.listFrom([
        {'season_number': 0, 'name': 'Specials', 'episode_count': 4},
      ]),
    );
    expect(details.seasons, isEmpty);
    expect(details.isSeries, isFalse);
  });

  test('a season reads its episodes with name, air date and runtime', () {
    final season = TvSeasonDetails.fromJson({
      'season_number': 1,
      'episodes': [
        {'episode_number': 2, 'name': 'The Kingsroad', 'air_date': '2011-04-24', 'runtime': 56},
        {'episode_number': 1, 'name': 'Winter Is Coming', 'air_date': '2011-04-17', 'runtime': 62},
      ],
    });
    expect(season.seasonNumber, 1);
    expect(season.episodes.map((e) => e.episodeNumber), [1, 2]);
    expect(season.episodes.first.name, 'Winter Is Coming');
    expect(season.episodes.first.airDate, '2011-04-17');
    expect(season.episodes.first.runtime, 62);
    expect(season.episodes.last.runtime, 56);
  });

  test('an episode with no runtime or air date does not invent one', () {
    final episode = TvEpisode.fromJson({'episode_number': 3, 'name': 'Unaired'});
    expect(episode.runtime, isNull);
    expect(episode.airDate, isNull);
    expect(episode.stillPath, isNull);
  });

  test('a season year comes from its air date', () {
    final season = TvSeason.fromJson({'season_number': 3, 'name': 'S3', 'air_date': '2013-03-31'});
    expect(season.year, '2013');
    expect(TvSeason.fromJson({'season_number': 3, 'name': 'S3'}).year, isNull);
  });

  test('a saga comes back in release order and drops empty parts', () {
    final parts = CollectionParts.fromJson({
      'id': 1241,
      'name': 'Harry Potter Collection',
      'parts': [
        {'id': 675, 'title': 'Harry Potter and the Order of the Phoenix', 'release_date': '2007-07-08'},
        {'id': 671, 'title': "Harry Potter and the Philosopher's Stone", 'release_date': '2001-11-16'},
        {'id': 0, 'title': 'Broken entry'},
        {'id': 673, 'title': 'Harry Potter and the Prisoner of Azkaban', 'release_date': '2004-05-31'},
      ],
    });
    expect(parts.id, 1241);
    expect(parts.name, 'Harry Potter Collection');
    expect(parts.movies.map((m) => m.id), [671, 673, 675]);
    expect(parts.movies.first.title, "Harry Potter and the Philosopher's Stone");
  });

  test('a film outside any saga has no collection id', () {
    const details = MovieDetails(movie: Movie(id: 1, title: 'A standalone film'));
    expect(details.collectionId, isNull);
    expect(details.seasons, isEmpty);
    expect(details.isSeries, isFalse);
  });
}
