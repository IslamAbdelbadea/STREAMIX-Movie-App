import '../../core/config/api_config.dart';
import '../models/person.dart';
import 'tmdb_client.dart';

/// People: who they are, and everything they appear in or worked on.
class PersonRepository {
  PersonRepository({TmdbClient? client}) : _client = client ?? TmdbClient();

  final TmdbClient _client;

  Future<Person> person(int id) async {
    final json = await _client.get('/person/$id', ttl: ApiConfig.detailCacheTtl);
    return Person.fromJson(json);
  }

  /// One call for films and series together, which is what the page needs.
  Future<PersonCredits> credits(int id) async {
    final personFuture = person(id);
    final json = await _client.get(
      '/person/$id/combined_credits',
      ttl: ApiConfig.detailCacheTtl,
    );
    return PersonCredits.fromJson(json, person: await personFuture);
  }
}
