import 'package:flutter/material.dart';

import '../core/localization/localization_service.dart';
import '../core/navigation.dart';

/// One back arrow for every screen.
///
/// The glyph, the tooltip and the rule for what happens when there is nothing
/// behind the screen all live here, so a screen never paints an arrow that
/// goes nowhere. The hit box is the icon button's own 48pt square, centred on
/// the painted glyph in both directions.
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    required this.fallbackRoute,
    this.color,
  });

  /// Where to go when this screen is the first one on the stack: a reload or a
  /// shared link can open any screen with no history under it.
  final String fallbackRoute;

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: LocalizationService().t('back'),
      icon: Icon(
        Icons.arrow_back,
        color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onPressed: () => goBack(context, fallbackRoute: fallbackRoute),
    );
  }
}
