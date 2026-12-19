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
    return Text(
      data,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      semanticsLabel: semanticsLabel,
      textDirection: directionFor(data, Directionality.maybeOf(context)),
    );
  }
}
