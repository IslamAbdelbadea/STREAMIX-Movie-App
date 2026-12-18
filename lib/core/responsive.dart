import 'package:flutter/widgets.dart';

/// Screen sizes, named the way Material names them, so a layout decision reads
/// as a decision instead of a magic number.
enum WindowSize {
  /// Phones, and a phone in landscape at the small end.
  compact,

  /// Small tablets and split-screen windows.
  medium,

  /// Tablets in landscape and desktop windows.
  expanded,
}

abstract class AppBreakpoints {
  static const double medium = 600;
  static const double expanded = 1024;

  static WindowSize of(double width) {
    if (width >= expanded) return WindowSize.expanded;
    if (width >= medium) return WindowSize.medium;
    return WindowSize.compact;
  }
}

extension WindowSizeX on WindowSize {
  bool get isCompact => this == WindowSize.compact;
  bool get isMedium => this == WindowSize.medium;
  bool get isExpanded => this == WindowSize.expanded;

  /// A desktop window is not a wider phone: text stops growing past a
  /// comfortable measure and the page is centred in the window.
  double get contentMaxWidth => switch (this) {
        WindowSize.compact => double.infinity,
        WindowSize.medium => 900,
        WindowSize.expanded => 1240,
      };

  /// Side padding grows with the window instead of staying at phone margins.
  double get gutter => switch (this) {
        WindowSize.compact => 16,
        WindowSize.medium => 24,
        WindowSize.expanded => 32,
      };

  /// Poster cards get bigger where there is room, rather than the grid simply
  /// fitting more small cards.
  double get rowCardWidth => switch (this) {
        WindowSize.compact => 132,
        WindowSize.medium => 156,
        WindowSize.expanded => 184,
      };

  double get heroHeight => switch (this) {
        WindowSize.compact => 400,
        WindowSize.medium => 420,
        WindowSize.expanded => 460,
      };

  /// A rail replaces the bottom bar as soon as there is room for one.
  bool get usesNavigationRail => this != WindowSize.compact;
}

/// Reads the window size from the current constraints.
class Window extends StatelessWidget {
  const Window({super.key, required this.builder});

  final Widget Function(BuildContext context, WindowSize size) builder;

  static WindowSize of(BuildContext context) =>
      AppBreakpoints.of(MediaQuery.sizeOf(context).width);

  @override
  Widget build(BuildContext context) => builder(context, Window.of(context));
}

/// Centres a page and caps its width, so a desktop window gets a page rather
/// than a stretched phone column.
class AppContent extends StatelessWidget {
  const AppContent({super.key, required this.child, this.maxWidth});

  final Widget child;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final size = Window.of(context);
    final width = maxWidth ?? size.contentMaxWidth;
    if (width == double.infinity) return child;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    );
  }
}
