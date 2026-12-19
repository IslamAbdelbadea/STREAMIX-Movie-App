import '../../core/config/api_config.dart';
import '../../core/sensitive_content.dart';
import '../models/media_item.dart';
import '../models/person.dart';
import 'sensitive_gate.dart';
import 'tmdb_client.dart';

/// People: who they are, and everything they appear in or worked on.
class PersonRepository {
  PersonRepository({TmdbClient? client}) : _client = client ?? TmdbClient();

  final TmdbClient _client;

  /// The same sensitive-content rule the rails use: a filmography must not
  /// list what the rest of the app hides.
  late final SensitiveGate contentGate = SensitiveGate(_client);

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
    final credits = PersonCredits.fromJson(json, person: await personFuture);
    if (!SensitiveContentService().isEnabled) return credits;
    return PersonCredits(
      person: credits.person,
      acting: await _visible(credits.acting),
      crew: await _visible(credits.crew),
      self: await _visible(credits.self),
    );
  }

  Future<List<Credit>> _visible(List<Credit> credits) async {
    if (credits.isEmpty) return credits;
    final hidden = await Future.wait(credits.map(
      (credit) => contentGate.isSensitive(credit.id, isTv: credit.type == MediaType.tv),
    ));
    return [
      for (var i = 0; i < credits.length; i++)
        if (!hidden[i]) credits[i],
    ];
  }
}
