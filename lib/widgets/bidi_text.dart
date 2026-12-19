import 'package:flutter/material.dart';

/// Whether a string carries Arabic letters.
bool hasArabicLetters(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text);

/// A [Text] that keeps a Latin-only paragraph reading left to right on an
/// Arabic page.
///
/// An Arabic page sets an RTL paragraph direction, and a Latin sentence inside
/// it takes its punctuation with it: an English overview drew its full stop at
/// the visual start - ".A hacker learns the world he knows is a simulation".
/// A paragraph with no Arabic letters in it gets LTR direction, so it reads the
/// way it was written; a paragraph with Arabic keeps the page's direction.
///
/// Direction alone is not enough. An RTL page aligns to the start, which is the
/// right edge, so a Latin sentence kept its direction but hung off the right
/// with a ragged left edge, which reads as a broken line on an Arabic page. A
/// Latin paragraph is therefore aligned left as well, unless the caller asks
/// for something else.
class BidiText extends StatelessWidget {
  const BidiText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.semanticsLabel,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final String? semanticsLabel;

  /// The direction this paragraph should be drawn in, or null to inherit.
  static TextDirection? directionFor(String data, TextDirection? inherited) {
    if (inherited != TextDirection.rtl) return null;
    if (data.isEmpty) return null;
    return hasArabicLetters(data) ? null : TextDirection.ltr;
  }

  @override
  Widget build(BuildContext context) {
    final direction = directionFor(data, Directionality.maybeOf(context));
    final text = Text(
      data,
      style: style,
      textAlign: textAlign ??
          (direction == TextDirection.ltr ? TextAlign.left : null),
      maxLines: maxLines,
      overflow: overflow,
      semanticsLabel: semanticsLabel,
      textDirection: direction,
    );
    // A Column sizes this paragraph to its own width, so on an RTL page the
    // whole paragraph sits against the right edge no matter what it is aligned
    // to inside its own box. A Latin paragraph takes the full width instead, so
    // it really starts at the left edge.
    if (direction == TextDirection.ltr) {
      return SizedBox(width: double.infinity, child: text);
    }
    return text;
  }
}
