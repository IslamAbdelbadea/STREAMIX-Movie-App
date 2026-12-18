import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/widgets/movie_card.dart';
import 'package:streamix/widgets/rating_label.dart';
import 'package:streamix/data/models/movie.dart';

const _film = Movie(id: 1, title: 'Heat', releaseDate: '1995-12-15', voteAverage: 8.3);

Future<void> _pump(WidgetTester tester, Widget child, {required bool dark}) async {
  await tester.pumpWidget(MaterialApp(
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  ));
}

Color _starColour(WidgetTester tester) =>
    tester.widget<Icon>(find.byIcon(Icons.star_rounded).first).color!;

void main() {
  for (final dark in [true, false]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the star is the accent blue and the number is secondary text',
        (tester) async {
      await _pump(tester, const RatingLabel(label: '8.3'), dark: dark);

      final scheme = Theme.of(tester.element(find.byType(RatingLabel))).colorScheme;
      expect(_starColour(tester), scheme.primary,
          reason: 'the star belongs to the accent family, not to a warm leftover');
      expect(_starColour(tester).b, greaterThan(_starColour(tester).r),
          reason: 'the accent is blue, so its blue channel is the largest');

      final score = tester.widget<Text>(find.text('8.3'));
      expect(score.style!.color, scheme.onSurfaceVariant,
          reason: 'the score is information, so it takes secondary text, not the accent');
    });

    testWidgets('$name: over artwork the rating sits in a dark pill', (tester) async {
      await _pump(tester, const RatingLabel(label: '8.3', onArtwork: true), dark: dark);

      final container = tester.widget<Container>(find.byType(Container).first);
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, RatingLabel.onArtworkScrim,
          reason: 'a theme colour cannot promise contrast against a photograph');

      final score = tester.widget<Text>(find.text('8.3'));
      expect(score.style!.color, RatingLabel.onArtworkText);
      expect(_starColour(tester), AppTheme.brand);
    });

    testWidgets('$name: the card shows the rating the same way', (tester) async {
      await _pump(tester, const SizedBox(width: 132, child: MovieCard(movie: _film)), dark: dark);

      expect(find.byType(RatingLabel), findsOneWidget);
      expect(_starColour(tester).b, greaterThan(_starColour(tester).r));
    });
  }
}
