import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/data/providers/provider_links_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a film with a confirmed Netflix id opens its title page', () async {
    final store = ProviderLinksStore.instance;
    await store.ensureLoaded();

    final known = store.netflixIdFor(603);
    expect(known, isNotNull, reason: 'The Matrix is in the shipped table');

    final uri = await store.resolve(
      providerName: 'Netflix',
      tmdbId: 603,
      title: 'The Matrix',
    );
    expect(uri.toString(), 'https://www.netflix.com/title/$known');
  });

  test('a film with no confirmed id falls back to the provider search', () async {
    final store = ProviderLinksStore.instance;
    await store.ensureLoaded();

    // An id that is deliberately not in the table.
    final uri = await store.resolve(
      providerName: 'Netflix',
      tmdbId: 1,
      title: 'The Matrix',
    );
    expect(uri.toString(), contains('netflix.com'));
    expect(uri.toString(), isNot(contains('/title/')));
    expect(uri.toString(), contains(Uri.encodeQueryComponent('The Matrix')));
  });

  test('a provider with no title route is never given a made-up id', () async {
    final store = ProviderLinksStore.instance;
    await store.ensureLoaded();

    final uri = await store.resolve(
      providerName: 'OSN+',
      tmdbId: 603,
      title: 'The Matrix',
    );
    expect(uri, isNotNull);
    expect(uri.toString(), isNot(contains('/title/6000')));
  });

  test('the shipped table only holds ids it could confirm', () async {
    final store = ProviderLinksStore.instance;
    await store.ensureLoaded();

    // Spot checks against ids resolved through Wikidata at build time.
    expect(store.netflixIdFor(603), '20557937');
    expect(store.netflixIdFor(27205), isNotNull);
  });
}
