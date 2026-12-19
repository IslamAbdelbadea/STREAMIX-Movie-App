import 'package:flutter/material.dart';

/// What a message is telling the person. The kind decides the colour, so no
/// screen has to name one: a green that reads on dark paper is a different
/// colour from a green that reads on light paper, and the screen is the wrong
/// place to know that.
enum SnackKind { success, info, warning, error }

/// The two colours a bar needs: the surface and the words on it.
class SnackColors {
  const SnackColors(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// The colours for [kind] in the theme currently in force.
SnackColors snackColors(BuildContext context, SnackKind kind) =>
    snackColorsFor(Theme.of(context), kind);

/// The same, for a caller that already holds the theme rather than a context.
SnackColors snackColorsFor(ThemeData theme, SnackKind kind) {
  final scheme = theme.colorScheme;
  final dark = theme.brightness == Brightness.dark;

  switch (kind) {
    case SnackKind.error:
      return SnackColors(scheme.error, scheme.onError);
    case SnackKind.success:
      // The stock material green is unreadable on a light surface, and a pale
      // green on a dark one glows. These two are the palette's own.
      return dark
          ? const SnackColors(Color(0xFF1E4634), Color(0xFFA8E6C4))
          : const SnackColors(Color(0xFFDCF2E4), Color(0xFF14532D));
    case SnackKind.warning:
      return dark
          ? const SnackColors(Color(0xFF4A3413), Color(0xFFF3D49A))
          : const SnackColors(Color(0xFFFBEEDA), Color(0xFF6B4200));
    case SnackKind.info:
      return SnackColors(scheme.surfaceContainerHighest, scheme.onSurface);
  }
}

/// One message, in the theme's colours.
///
/// The words are whatever the caller localised; the direction comes from the
/// app's own, so an Arabic message is laid out Arabic without the screen
/// saying so.
void showAppSnack(
  BuildContext context,
  String message, {
  SnackKind kind = SnackKind.info,
  Duration? duration,
  SnackBarAction? action,
}) {
  if (!context.mounted) return;
  final colors = snackColors(context, kind);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message, style: TextStyle(color: colors.foreground)),
      backgroundColor: colors.background,
      duration: duration ?? Duration(seconds: kind == SnackKind.error ? 4 : 2),
      action: action,
    ),
  );
}
