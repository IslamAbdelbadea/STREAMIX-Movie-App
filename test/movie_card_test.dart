import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/data/models/movie.dart';
import 'package:streamix/widgets/movie_card.dart';
import 'package:streamix/widgets/poster_grid.dart';

const _short = Movie(id: 1, title: 'Heat', releaseDate: '1995-12-15', voteAverage: 8.3);
const _longArabic = Movie(
  id: 3,
  title: 'مغامرات غير عادية لعنوان عربي طويل جدًا لن يتسع له السطر الواحد مهما كان العرض',
  releaseDate: '2019-05-05',
  voteAverage: 6.4,
);

const _long = Movie(
  id: 2,
  title: 'The Extraordinary Adventures of a Very Long Title That Will Not Fit',
  releaseDate: '2001-01-01',
  voteAverage: 7.1,
);

Widget _host(Widget child, {double width = 132}) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

void main() {
  testWidgets('a long title takes two lines and is ellipsised', (tester) async {
    await tester.pumpWidget(_host(const MovieCard(movie: _long)));

    final text = tester.widget<Text>(find.text(_long.title));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);

    final paragraph = tester
        .allRenderObjects
        .whereType<RenderParagraph>()
        .firstWhere((p) => p.text.toPlainText() == _long.title);
    expect(paragraph.didExceedMaxLines, isTrue,
        reason: 'the long title must be cut with an ellipsis, not clipped silently');
  });

  testWidgets('a long title and a short title make the card the same height', (tester) async {
    await tester.pumpWidget(_host(const MovieCard(movie: _short)));
    final shortHeight = tester.getSize(find.byType(MovieCard)).height;

    await tester.pumpWidget(_host(const MovieCard(movie: _long)));
    final longHeight = tester.getSize(find.byType(MovieCard)).height;

    expect(longHeight, shortHeight,
        reason: 'the text block is a fixed height, so nothing jumps between cards');
    expect(shortHeight, closeTo(MovieCard.heightForWidth(
      tester.element(find.byType(MovieCard)), 132), 0.5));
  });

  testWidgets('two lines of a long Arabic and a long English title both fit', (tester) async {
    for (final locale in [const Locale('en'), const Locale('ar')]) {
      for (final movie in [_long, _longArabic]) {
        await tester.pumpWidget(MaterialApp(
          locale: locale,
          home: Scaffold(
            body: Center(child: SizedBox(width: 132, child: MovieCard(movie: movie))),
          ),
        ));

        final context = tester.element(find.byType(MovieCard));
        final style = MovieCard.titleStyle(context);
        final scaler = MediaQuery.textScalerOf(context);
        final twoLines = scaler.scale(style.fontSize ?? 12) * (style.height ?? 1) * 2;

        final rendered = tester.getSize(find.text(movie.title));
        expect(rendered.height, greaterThanOrEqualTo(twoLines - 0.5),
            reason: 'two lines must fit for ${locale.languageCode}: '
                'box ${rendered.height} vs two lines $twoLines');
        expect(rendered.height, lessThanOrEqualTo(MovieCard.titleBoxHeight(context) + 0.5),
            reason: 'the box must not be taller than two lines');

        final paragraph = tester.allRenderObjects
            .whereType<RenderParagraph>()
            .firstWhere((p) => p.text.toPlainText() == movie.title);
        expect(paragraph.didExceedMaxLines, isTrue,
            reason: 'the long title is cut with an ellipsis rather than overflowing');
      }
    }
  });

  testWidgets('a screen reader gets the whole title, not the clipped lines', (tester) async {
    await tester.pumpWidget(_host(const MovieCard(movie: _longArabic)));
    final text = tester.widget<Text>(find.text(_longArabic.title));
    expect(text.semanticsLabel, _longArabic.title);
  });

  testWidgets('a grid of long titles lays out without overflowing', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PosterGrid(movies: const [_short, _long, _long, _short]),
      ),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final cards = tester.widgetList<MovieCard>(find.byType(MovieCard));
    expect(cards.length, 4);
  });

  testWidgets('a narrow phone still fits the poster and both title lines', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PosterGrid(movies: const [_long, _short]),
      ),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(_long.title));
    expect(text.maxLines, 2);
  });
}
