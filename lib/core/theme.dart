import 'package:flutter/material.dart';
import 'app_dimensions.dart';
import 'oklab_color.dart';

/// Unified Telegram-inspired cool-graphite neutral ramp & semantic tokens.
class AppPalette {
  AppPalette._();

  // Neutral Foundations - Light (cool slate hierarchy, borderless by default)
  static const Color backgroundLight = Color(0xFFF2F4F8);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color raisedLight = Color(0xFFE9EDF3);
  static const Color borderLight = Color(0x1412161F); // ~8% hairline (for focus/dividers)
  static const Color textPrimaryLight = Color(0xFF12161F);
  static const Color textSecondaryLight = Color(0xFF525B6B);
  static const Color textMutedLight = Color(0xFF7C8596);
  static const Color inputFillLight = Color(0xFFE9EDF3);

  // Neutral Foundations - Dark (cool slate hierarchy, borderless by default)
  static const Color backgroundDark = Color(0xFF0C0D10);
  static const Color surfaceDark = Color(0xFF13151A);
  static const Color cardDark = Color(0xFF181A20);
  static const Color raisedDark = Color(0xFF21242D);
  static const Color borderDark = Color(0x17F1F3F7); // ~9% hairline (for focus/dividers)
  static const Color textPrimaryDark = Color(0xFFF1F3F7);
  static const Color textSecondaryDark = Color(0xFF9BA2B0);
  static const Color textMutedDark = Color(0xFF6E7585);
  static const Color inputFillDark = Color(0xFF15171D);

  // Toned Semantic Colors
  static const Color positiveLight = Color(0xFF16A34A);
  static const Color positiveDark = Color(0xFF4CC38A);
  static const Color negativeLight = Color(0xFFDC2626);
  static const Color negativeDark = Color(0xFFE5484D);
  static const Color warningLight = Color(0xFFD97706);
  static const Color warningDark = Color(0xFFF59E0B);

  // Default Brand Colors
  static const Color primary = Color(0xFFE60023);
  static const Color primaryLight = Color(0xFFFF4D6D);
  static const Color primaryDark = Color(0xFFB3001B);

  static Color background(bool isDark) =>
      isDark ? backgroundDark : backgroundLight;
  static Color surface(bool isDark) => isDark ? surfaceDark : surfaceLight;
  static Color card(bool isDark) => isDark ? cardDark : cardLight;
  static Color raised(bool isDark) => isDark ? raisedDark : raisedLight;
  static Color border(bool isDark) => isDark ? borderDark : borderLight;
  static Color textPrimary(bool isDark) =>
      isDark ? textPrimaryDark : textPrimaryLight;
  static Color textSecondary(bool isDark) =>
      isDark ? textSecondaryDark : textSecondaryLight;
  static Color textMuted(bool isDark) =>
      isDark ? textMutedDark : textMutedLight;
  static Color inputFill(bool isDark) =>
      isDark ? inputFillDark : inputFillLight;
  static Color positive(bool isDark) => isDark ? positiveDark : positiveLight;
  static Color negative(bool isDark) => isDark ? negativeDark : negativeLight;
  static Color warning(bool isDark) => isDark ? warningDark : warningLight;
}

/// Centralized motion tokens (single ease-out curve across the entire app).
class AppMotion {
  AppMotion._();

  static const Curve curve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 200);
  static const Duration entrance = Duration(milliseconds: 300);
  static const double pressScale = 0.97;
}

/// A curated theme preset with primary and secondary colors for OKLAB gradients.
class ThemePreset {
  final String id;
  final String name;
  final Color primary;
  final Color secondary;
  final Color? tertiary;

  const ThemePreset({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
    this.tertiary,
  });

  /// Constructs a 45-degree OKLAB-interpolated linear gradient from top-left to bottom-right
  LinearGradient get gradient45 => OklabGradient.linear(
    begin: const Alignment(-0.7, -0.7),
    end: const Alignment(0.7, 0.7),
    colors: [primary, secondary, ?tertiary],
  );

  static const ThemePreset crimsonBerry = ThemePreset(
    id: 'crimson_berry',
    name: 'Crimson Berry',
    primary: Color(0xFFE60023),
    secondary: Color(0xFFFF4D6D),
  );

  static const ThemePreset neonPurple = ThemePreset(
    id: 'neon_purple',
    name: 'Neon Purple',
    primary: Color(0xFF7B2CBF),
    secondary: Color(0xFFC77DFF),
  );

  static const ThemePreset oceanAzure = ThemePreset(
    id: 'ocean_azure',
    name: 'Ocean Azure',
    primary: Color(0xFF0052D4),
    secondary: Color(0xFF4364F7),
    tertiary: Color(0xFF6FB1FC),
  );

  static const ThemePreset emeraldForest = ThemePreset(
    id: 'emerald_forest',
    name: 'Emerald Forest',
    primary: Color(0xFF0575E6),
    secondary: Color(0xFF00F260),
  );

  static const ThemePreset sunsetAmber = ThemePreset(
    id: 'sunset_amber',
    name: 'Sunset Amber',
    primary: Color(0xFFFF416C),
    secondary: Color(0xFFFF4B2B),
  );

  static const ThemePreset custom = ThemePreset(
    id: 'custom',
    name: 'Custom',
    primary: Color(0xFF6366F1),
    secondary: Color(0xFFA855F7),
  );

  static const List<ThemePreset> presets = [
    crimsonBerry,
    neonPurple,
    oceanAzure,
    emeraldForest,
    sunsetAmber,
    custom,
  ];

  static ThemePreset fromId(String id) {
    return presets.firstWhere((p) => p.id == id, orElse: () => crimsonBerry);
  }
}

/// Dynamic ThemeData generator for light and dark modes
class AppTheme {
  AppTheme._();

  static const Color primary = AppPalette.primary;

  static LinearGradient get45DegreeGradient(Color start, Color end) {
    return OklabGradient.linear(
      begin: const Alignment(-0.7, -0.7),
      end: const Alignment(0.7, 0.7),
      colors: [start, end],
    );
  }

  static ThemeData createTheme({
    required Brightness brightness,
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    final isDark = brightness == Brightness.dark;
    final bgColor = AppPalette.background(isDark);
    final cardColor = AppPalette.card(isDark);
    final surfaceColor = AppPalette.surface(isDark);
    final textPrimary = AppPalette.textPrimary(isDark);
    final textMuted = AppPalette.textMuted(isDark);
    final inputFill = AppPalette.inputFill(isDark);
    final borderColor = AppPalette.border(isDark);
    final negative = AppPalette.negative(isDark);
    final onPrimary = readableOnColor(primaryColor);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: bgColor,
      dividerColor: borderColor,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primaryColor,
        onPrimary: onPrimary,
        secondary: secondaryColor,
        onSecondary: readableOnColor(secondaryColor),
        error: negative,
        onError: Colors.white,
        surface: surfaceColor,
        onSurface: textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.0,
        ),
        iconTheme: IconThemeData(
          color: textPrimary,
          size: AppDimensions.iconLarge,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(0, AppDimensions.buttonHeight),
          padding: AppDimensions.buttonPadding,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.0,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding: AppDimensions.inputPadding,
        border: OutlineInputBorder(
          borderRadius: AppDimensions.inputBorderRadius,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppDimensions.inputBorderRadius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppDimensions.inputBorderRadius,
          borderSide: BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppDimensions.inputBorderRadius,
          borderSide: BorderSide(color: negative, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppDimensions.inputBorderRadius,
          borderSide: BorderSide(color: negative, width: 1.5),
        ),
        hintStyle: TextStyle(color: textMuted, fontSize: 14),
        labelStyle: TextStyle(
          color: AppPalette.textSecondary(isDark),
          fontSize: 14,
        ),
      ),
    );
  }

  static ThemeData get lightTheme => createTheme(
    brightness: Brightness.light,
    primaryColor: AppPalette.primary,
    secondaryColor: AppPalette.primaryLight,
  );

  static ThemeData get darkTheme => createTheme(
    brightness: Brightness.dark,
    primaryColor: AppPalette.primary,
    secondaryColor: AppPalette.primaryLight,
  );
}
