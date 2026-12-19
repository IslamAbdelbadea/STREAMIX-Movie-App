import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/widgets/delayed_skeleton.dart';

/// A placeholder that flashes on every fast load reads as a glitch. It waits a
/// beat, then fades in, so only a load that is actually slow shows one.
void main() {
  testWidgets('nothing is painted during the first beat', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: DelayedSkeleton(child: Text('skeleton')),
    ));
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0,
        reason: 'a fast load must never show a placeholder');

    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
  });

  testWidgets('a slow load gets the placeholder, faded in', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: DelayedSkeleton(child: Text('skeleton')),
    ));
    await tester.pump(const Duration(milliseconds: 260));
    final fading = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(fading.opacity, 1);
    expect(fading.duration, const Duration(milliseconds: 180));

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('skeleton'), findsOneWidget);
  });

  testWidgets('the placeholder keeps the shape it stands in for', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: SizedBox(
          width: 300,
          child: DelayedSkeleton(
            child: Column(children: [
              Padding(
                padding: EdgeInsets.all(4),
                child: SizedBox(height: 40, width: double.infinity),
              ),
              Padding(
                padding: EdgeInsets.all(4),
                child: SizedBox(height: 40, width: double.infinity),
              ),
              Padding(
                padding: EdgeInsets.all(4),
                child: SizedBox(height: 40, width: double.infinity),
              ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 260));
    final size = tester.getSize(find.byType(DelayedSkeleton));
    expect(size.height, greaterThan(100),
        reason: 'the space is reserved while the placeholder is still invisible');
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);
  });
}
