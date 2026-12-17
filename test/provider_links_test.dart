import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/providers/provider_links.dart';

void main() {
  late ProviderLinks links;

  setUpAll(() {
    links = ProviderLinks.parse(File('assets/providers_eg.json').readAsStringSync());
  });

  test('every Egypt provider in the table parses', () {
    for (final id in ['netflix', 'shahid', 'watchit', 'osnplus', 'primevideo', 'appletv']) {
      expect(links[id], isNotNull, reason: '$id must be in the table');
    }
  });

  test('matches the names TMDb actually returns', () {
    expect(links.byTmdbName('Netflix')?.id, 'netflix');
    expect(links.byTmdbName('  netflix ')?.id, 'netflix');
    expect(links.byTmdbName('Prime Video')?.id, 'primevideo');
    expect(links.byTmdbName('Apple TV')?.id, 'appletv');
    expect(links.byTmdbName('Shahid VIP')?.id, 'shahid');
    expect(links.byTmdbName('A service nobody has'), isNull);
  });

  test('uses the search link until a native id is known', () {
    final uri = links.resolve(providerId: 'netflix', title: 'The Matrix');
    expect(uri, isNotNull);
    expect(uri!.host, contains('netflix'));
    expect(Uri.decodeQueryComponent(uri.query.replaceAll('+', ' ')), contains('The Matrix'));
  });

  test('switches to the title link once a native id is cached', () {
    final uri = links.resolve(
      providerId: 'netflix',
      title: 'The Matrix',
      nativeId: '80192098',
    );
    expect(uri.toString(), contains('80192098'));
  });

  test('an Arabic title is percent-encoded, never concatenated raw', () {
    final uri = links.resolve(providerId: 'primevideo', title: 'الماتريكس');
    expect(uri, isNotNull);
    expect(uri.toString(), isNot(contains('الماتريكس')));
  });

  test('a provider with no search route falls back to its home page', () {
    final uri = links.resolve(providerId: 'osnplus', title: 'The Matrix');
    expect(uri, isNotNull);
    expect(uri!.toString(), isNot(contains('{query}')));
  });

  test('an unknown provider resolves to nothing rather than a guess', () {
    expect(links.resolve(providerId: 'nope', title: 'The Matrix'), isNull);
  });
}
