import 'package:flutter/material.dart';

/// One place for both themes. Screens read colours from the theme, never from
/// constants, so light and dark stay in step.
class AppTheme {
  AppTheme._();

  static const Color brand = Color(0xFFFFBB3B);
  static const Color brandDeep = Color(0xFFC98A00);

  static const Color _darkSurface = Color(0xFF0E0F0E);
  static const Color _darkContainer = Color(0xFF1B1D1B);
  static const Color _darkHigh = Color(0xFF242724);

  static const Color _lightSurface = Color(0xFFFBFBF9);
  static const Color _lightContainer = Color(0xFFFFFFFF);
  static const Color _lightHigh = Color(0xFFEFEFEA);

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        surface: _darkSurface,
        container: _darkContainer,
        high: _darkHigh,
        onSurface: const Color(0xFFF4F4F2),
        onSurfaceVariant: const Color(0xFFA9ACA8),
        outline: const Color(0xFF333733),
        primary: brand,
        onPrimary: const Color(0xFF1A1400),
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        surface: _lightSurface,
        container: _lightContainer,
        high: _lightHigh,
        onSurface: const Color(0xFF16180F),
        onSurfaceVariant: const Color(0xFF5A5E55),
        outline: const Color(0xFFD5D8CF),
        primary: brandDeep,
        onPrimary: const Color(0xFFFFFFFF),
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color surface,
    required Color container,
    required Color high,
    required Color onSurface,
    required Color onSurfaceVariant,
    required Color outline,
    required Color primary,
    required Color onPrimary,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      error: const Color(0xFFD64545),
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: high,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outline,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: onSurface,
      onInverseSurface: surface,
      inversePrimary: brand,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      cardColor: container,
      dividerColor: outline,
      splashFactory: InkSparkle.splashFactory,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: onSurface),
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: base.textTheme.apply(bodyColor: onSurface, displayColor: onSurface),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: container,
        indicatorColor: primary.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? primary : onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : onSurfaceVariant,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: high,
        selectedColor: primary,
        side: BorderSide.none,
        labelStyle: TextStyle(color: onSurface, fontSize: 13, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(color: onPrimary, fontSize: 13, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: high,
        hintStyle: TextStyle(color: onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: outline),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary),
      ),
      iconTheme: IconThemeData(color: onSurface),
      listTileTheme: ListTileThemeData(iconColor: onSurfaceVariant),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: onSurface,
        contentTextStyle: TextStyle(color: surface),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      dividerTheme: DividerThemeData(color: outline, thickness: 1),
    );
  }
}
