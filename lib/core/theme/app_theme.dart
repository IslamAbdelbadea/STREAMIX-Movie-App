import 'package:flutter/material.dart';

import '../localization/localization_service.dart';

/// Spacing scale. Screens use these steps instead of ad-hoc numbers, which is
/// what keeps the rhythm the same from screen to screen.
abstract class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

abstract class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

/// One colour family, blue, used sparingly.
///
/// Dark is deep navy with a bright sky blue on top of it. Light is cool paper
/// with a solid blue for anything that has to carry white text, because a pale
/// blue cannot hold a white label. No warm tones anywhere.
abstract class AppPalette {
  /// Bright sky blue: the accent on navy, and the fill under dark text.
  static const Color accent = Color(0xFF8FC2F5);

  /// Solid blue: the accent on light, dark enough for white text on it.
  static const Color accentDeep = Color(0xFF2C6BA8);

  // Dark: deep navy, one step up for cards, one more for fields.
  static const Color darkSurface = Color(0xFF0A1220);
  static const Color darkContainer = Color(0xFF121C2E);
  static const Color darkHigh = Color(0xFF1A2740);
  static const Color darkOutline = Color(0xFF27354F);
  static const Color darkOnSurface = Color(0xFFEDF2FA);
  static const Color darkOnVariant = Color(0xFF9FAEC6);

  // Light: cool paper rather than pure white, so artwork carries the colour.
  static const Color lightSurface = Color(0xFFF5F8FD);
  static const Color lightContainer = Color(0xFFFFFFFF);
  static const Color lightHigh = Color(0xFFE7EEF9);
  static const Color lightOutline = Color(0xFFCFDBEA);
  static const Color lightOnSurface = Color(0xFF0C1B2E);
  static const Color lightOnVariant = Color(0xFF4C5F79);

  static const Color danger = Color(0xFFC94A4A);
}

/// Type scale.
///
/// Arabic is not Latin with a different font: it needs more line height, a
/// touch more size, and lighter weights, because heavy Arabic at small sizes
/// turns into a block. Both scales come from here so they stay in step.
abstract class AppType {
  static TextTheme textTheme({
    required bool arabic,
    required Color onSurface,
    required Color onVariant,
  }) {
    TextStyle s(
      double size, {
      FontWeight weight = FontWeight.w400,
      double? height,
      double letterSpacing = 0,
      Color? color,
    }) =>
        TextStyle(
          fontSize: arabic ? size + 0.5 : size,
          fontWeight: arabic ? _lighter(weight) : weight,
          height: arabic ? (height ?? 1.5) + 0.15 : height,
          letterSpacing: arabic ? 0 : letterSpacing,
          color: color ?? onSurface,
        );

    return TextTheme(
      displayLarge: s(34, weight: FontWeight.w800, height: 1.15, letterSpacing: -0.5),
      displayMedium: s(28, weight: FontWeight.w700, height: 1.18, letterSpacing: -0.3),
      headlineMedium: s(23, weight: FontWeight.w700, height: 1.2),
      headlineSmall: s(20, weight: FontWeight.w700, height: 1.25),
      titleLarge: s(19, weight: FontWeight.w700, height: 1.3),
      titleMedium: s(16, weight: FontWeight.w600, height: 1.35),
      titleSmall: s(14, weight: FontWeight.w600, height: 1.35),
      bodyLarge: s(15, height: 1.5),
      bodyMedium: s(14, height: 1.45),
      bodySmall: s(12.5, height: 1.4, color: onVariant),
      labelLarge: s(13.5, weight: FontWeight.w600, height: 1.3),
      labelMedium: s(12, weight: FontWeight.w600, height: 1.3),
      labelSmall: s(11, weight: FontWeight.w500, height: 1.3, letterSpacing: 0.3, color: onVariant),
    );
  }

  /// Arabic reads heavier than Latin at the same weight, so drop one step.
  static FontWeight _lighter(FontWeight weight) {
    final index = FontWeight.values.indexOf(weight) - 1;
    return FontWeight.values[index.clamp(0, FontWeight.values.length - 1)];
  }
}

/// Both themes in one place. Screens read colours from the theme, never from
/// constants, so light and dark stay in step.
class AppTheme {
  AppTheme._();

  static const Color brand = AppPalette.accent;
  static const Color brandDeep = AppPalette.accentDeep;

  static ThemeData dark({bool arabic = false}) => _build(
        brightness: Brightness.dark,
        arabic: arabic,
        surface: AppPalette.darkSurface,
        container: AppPalette.darkContainer,
        high: AppPalette.darkHigh,
        outline: AppPalette.darkOutline,
        onSurface: AppPalette.darkOnSurface,
        onSurfaceVariant: AppPalette.darkOnVariant,
        primary: AppPalette.accent,
        onPrimary: const Color(0xFF071321),
      );

  static ThemeData light({bool arabic = false}) => _build(
        brightness: Brightness.light,
        arabic: arabic,
        surface: AppPalette.lightSurface,
        container: AppPalette.lightContainer,
        high: AppPalette.lightHigh,
        outline: AppPalette.lightOutline,
        onSurface: AppPalette.lightOnSurface,
        onSurfaceVariant: AppPalette.lightOnVariant,
        primary: AppPalette.accentDeep,
        onPrimary: Colors.white,
      );

  static ThemeData _build({
    required Brightness brightness,
    required bool arabic,
    required Color surface,
    required Color container,
    required Color high,
    required Color outline,
    required Color onSurface,
    required Color onSurfaceVariant,
    required Color primary,
    required Color onPrimary,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      error: AppPalette.danger,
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

    final type = AppType.textTheme(
      arabic: arabic,
      onSurface: onSurface,
      onVariant: onSurfaceVariant,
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
      textTheme: type,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: onSurface),
        titleTextStyle: type.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: container,
        indicatorColor: primary.withValues(alpha: 0.14),
        surfaceTintColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => (type.labelSmall ?? const TextStyle()).copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? primary : onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? primary : onSurfaceVariant,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: high,
        selectedColor: primary,
        side: BorderSide.none,
        labelStyle: type.labelLarge,
        secondaryLabelStyle: (type.labelLarge ?? const TextStyle()).copyWith(color: onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: high,
        hintStyle: (type.bodyMedium ?? const TextStyle()).copyWith(color: onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: primary, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 50),
          textStyle: (type.labelLarge ?? const TextStyle()).copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: outline),
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: (type.labelLarge ?? const TextStyle()).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      iconTheme: IconThemeData(color: onSurface, size: 22),
      listTileTheme: ListTileThemeData(
        iconColor: onSurfaceVariant,
        titleTextStyle: type.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: onSurface),
        subtitleTextStyle: type.bodySmall,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onPrimary : onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : high,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: onSurface,
        contentTextStyle: type.bodyMedium?.copyWith(color: surface),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: container,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        titleTextStyle: type.titleMedium,
        contentTextStyle: type.bodyMedium?.copyWith(color: onSurfaceVariant),
      ),
    );
  }
}

/// The icon set. Rounded, one family, used everywhere instead of mixing
/// outlined and filled styles screen by screen.
abstract class AppIcons {
  static const IconData home = Icons.home_rounded;
  static const IconData search = Icons.search_rounded;
  static const IconData browse = Icons.explore_rounded;
  static const IconData profile = Icons.person_rounded;
  static const IconData play = Icons.play_arrow_rounded;
  static const IconData star = Icons.star_rounded;
  static const IconData starOutline = Icons.star_outline_rounded;
  static const IconData clock = Icons.schedule_rounded;
  static const IconData heart = Icons.favorite_rounded;
  static const IconData heartOutline = Icons.favorite_outline_rounded;
  static const IconData bookmark = Icons.bookmark_rounded;
  static const IconData bookmarkOutline = Icons.bookmark_outline_rounded;
  static const IconData chevronRight = Icons.chevron_right_rounded;
  static const IconData close = Icons.close_rounded;
  static const IconData settings = Icons.tune_rounded;
  static const IconData shield = Icons.shield_outlined;
  static const IconData info = Icons.info_outline_rounded;
  static const IconData logout = Icons.logout_rounded;
  static const IconData login = Icons.login_rounded;
  static const IconData edit = Icons.edit_outlined;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData theatre = Icons.theater_comedy_outlined;
  static const IconData history = Icons.history_rounded;
  static const IconData language = Icons.language_rounded;
  static const IconData theme = Icons.dark_mode_outlined;
  static const IconData cache = Icons.cleaning_services_outlined;
  static const IconData grid = Icons.grid_view_rounded;
  static const IconData list = Icons.view_list_rounded;
  static const IconData empty = Icons.movie_filter_outlined;
}

/// Reads the current locale once, so both themes know whether to use the
/// Arabic type scale.
bool get isArabicLocale {
  try {
    return LocalizationService().isArabic;
  } catch (_) {
    return false;
  }
}
