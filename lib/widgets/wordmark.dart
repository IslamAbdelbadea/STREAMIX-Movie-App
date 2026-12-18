import 'package:flutter/material.dart';

/// The STREAMIX wordmark: the mark and the name, always left to right.
///
/// The name is Latin text, so it does not mirror when the app is in Arabic.
/// Letting the row flip put the dot on the left of the name and read the logo
/// backwards; the layout around the mark still mirrors with the rest of the
/// screen, only the mark itself does not.
class StreamixWordmark extends StatelessWidget {
  const StreamixWordmark({
    super.key,
    this.markSize = 26,
    this.style,
    this.gap = 8,
  });

  final double markSize;
  final TextStyle? style;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ??
        Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Height only: the mark is a horizontal film strip, and pinning both
          // dimensions squashed it into the square the old mark used to be.
          Image.asset('assets/images/logo.png', height: markSize),
          SizedBox(width: gap),
          Text('STREAMIX', textDirection: TextDirection.ltr, style: textStyle),
        ],
      ),
    );
  }
}
