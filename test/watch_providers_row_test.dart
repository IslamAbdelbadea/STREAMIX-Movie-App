import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/watch_providers.dart';
import 'package:streamix/widgets/watch_providers_row.dart';

const _providers = WatchProviders(
  region: 'EG',
  link: 'https://www.themoviedb.org/movie/603/watch?locale=EG',
  providers: [
    WatchProvider(id: 8, name: 'Netflix', access: ProviderAccess.flatrate),
    WatchProvider(id: 119, name: 'Amazon Prime Video', access: ProviderAccess.rent),
  ],
);

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('lists each provider with what it costs', (tester) async {
    await tester.pumpWidget(_host(
      const WatchProvidersRow(providers: _providers, tmdbId: 603, title: 'The Matrix'),
    ));
    await tester.pump();

    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Amazon Prime Video'), findsOneWidget);
    expect(find.text('Included'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
  });

  testWidgets('credits JustWatch, which TMDb requires', (tester) async {
    await tester.pumpWidget(_host(
      const WatchProvidersRow(providers: _providers, tmdbId: 603, title: 'The Matrix'),
    ));
    await tester.pump();

    expect(find.text('Availability data by JustWatch'), findsOneWidget);
  });

  testWidgets('shows nothing at all when no provider carries the film', (tester) async {
    await tester.pumpWidget(_host(
      const WatchProvidersRow(
        providers: WatchProviders.empty('EG'),
        tmdbId: 603,
        title: 'The Matrix',
      ),
    ));
    await tester.pump();

    expect(find.text('Where to watch'), findsNothing);
    expect(find.text('Availability data by JustWatch'), findsNothing);
  });
}
