import 'package:material_ui/material_ui.dart';

/// Dekat.in Material 3 theme built from the neighborhood street-radar design
/// system: deep moss ink, terracotta accents, warm stationery bands, editorial
/// serif headings, and Karla for crisp UI copy.
class AppTheme {
  static const String displayFontFamily = 'SourceSerif4';
  static const String fontFamily = 'Karla';
  static const String bodyFontFamily = 'Karla';
  static const String monoFontFamily = 'JetBrainsMono';

  // Brand & action colors.
  static const Color primary = Color(0xFF012D1D);
  static const Color primaryContainer = Color(0xFF1B4332);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFCFFBE2);
  static const Color primaryLight = Color(0xFFD5E7DB);
  static const Color accent = Color(0xFFC2512D);
  static const Color onAccent = Color(0xFFFFFFFF);
  static const Color accentContainer = Color(0xFFFDE8E1);
  static const Color onAccentContainer = Color(0xFF6E2510);

  // Stationery neutrals.
  static const Color warmBand = Color(0xFFF5F1E6);
  static const Color onWarmBand = Color(0xFF1A1C1A);
  static const Color surface = Color(0xFFF9FAF6);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF3F4F1);
  static const Color surfaceContainer = Color(0xFFEEEEEB);
  static const Color surfaceContainerHigh = Color(0xFFE8E8E5);
  static const Color surfaceContainerHighest = Color(0xFFE2E3E0);
  static const Color onSurface = Color(0xFF1A1C1A);
  static const Color onSurfaceVariant = Color(0xFF414844);
  static const Color outline = Color(0xFF717973);
  static const Color outlineVariant = Color(0xFFC1C8C2);
  static const Color cardBorder = outlineVariant;
  static const Color textPrimary = onSurface;
  static const Color textSecondary = onSurfaceVariant;

  // Supporting tones & status colors.
  static const Color secondary = Color(0xFF526259);
  static const Color secondaryContainer = Color(0xFFD5E7DB);
  static const Color onSecondaryContainer = Color(0xFF101E17);
  static const Color success = Color(0xFF1F6E43);
  static const Color successContainer = Color(0xFFD6F2E1);
  static const Color onSuccessContainer = Color(0xFF0B3B21);
  static const Color warning = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);
  static const Color error = Color(0xFFBA1A1A);
  static const Color danger = error;
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // Radii.
  static const double radiusSm = 8;
  static const double radiusDefault = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 20;
  static const double radiusXl = 24;
  static const double radiusFull = 9999;

  // Spacing rhythm.
  static const double gutterXs = 4;
  static const double gutterSm = 8;
  static const double gutterMd = 12;
  static const double gutterLg = 16;
  static const double gutterXl = 24;
  static const double section = 32;
  static const double pageMargin = 16;
  static const double navClearance = 88;

  // Motion.
  static const Duration stateChange = Duration(milliseconds: 100);
  static const Duration surfaceEnter = Duration(milliseconds: 240);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve enterCurve = Cubic(0.2, 0, 0, 1);
  static const Curve exitCurve = Cubic(0.3, 0, 1, 1);

  // ---------------------------------------------------------------------------
  // Typography scale
  // ---------------------------------------------------------------------------

  static TextStyle _style({
    required String family,
    required double size,
    required FontWeight weight,
    required double lineHeight,
    double letterSpacing = 0,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      height: lineHeight / size,
      letterSpacing: letterSpacing,
      color: color,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  static TextStyle displayLarge({Color? color}) => _style(
    family: displayFontFamily,
    size: 40,
    weight: FontWeight.w700,
    lineHeight: 46,
    letterSpacing: -0.5,
    color: color,
  );

  static TextStyle displayLargeMobile({Color? color}) => _style(
    family: displayFontFamily,
    size: 30,
    weight: FontWeight.w700,
    lineHeight: 36,
    letterSpacing: -0.3,
    color: color,
  );

  static TextStyle headlineLarge({Color? color}) => _style(
    family: displayFontFamily,
    size: 34,
    weight: FontWeight.w700,
    lineHeight: 40,
    letterSpacing: -0.3,
    color: color,
  );

  static TextStyle headlineLargeMobile({Color? color}) => _style(
    family: displayFontFamily,
    size: 24,
    weight: FontWeight.w700,
    lineHeight: 30,
    letterSpacing: -0.2,
    color: color,
  );

  static TextStyle headlineMedium({Color? color}) => _style(
    family: displayFontFamily,
    size: 20,
    weight: FontWeight.w600,
    lineHeight: 26,
    letterSpacing: -0.1,
    color: color,
  );

  static TextStyle titleLarge({Color? color}) => _style(
    family: bodyFontFamily,
    size: 18,
    weight: FontWeight.w700,
    lineHeight: 24,
    color: color,
  );

  static TextStyle titleMedium({Color? color}) => _style(
    family: bodyFontFamily,
    size: 16,
    weight: FontWeight.w700,
    lineHeight: 22,
    color: color,
  );

  static TextStyle bodyLarge({Color? color}) => _style(
    family: bodyFontFamily,
    size: 16,
    weight: FontWeight.w400,
    lineHeight: 24,
    color: color,
  );

  static TextStyle bodyMedium({Color? color}) => _style(
    family: bodyFontFamily,
    size: 14,
    weight: FontWeight.w400,
    lineHeight: 20,
    color: color,
  );

  static TextStyle bodySmall({Color? color}) => _style(
    family: bodyFontFamily,
    size: 12,
    weight: FontWeight.w400,
    lineHeight: 17,
    letterSpacing: 0.1,
    color: color,
  );

  static TextStyle labelLarge({Color? color}) => _style(
    family: bodyFontFamily,
    size: 14,
    weight: FontWeight.w700,
    lineHeight: 18,
    letterSpacing: 0.2,
    color: color,
  );

  static TextStyle labelMedium({Color? color}) => _style(
    family: bodyFontFamily,
    size: 12,
    weight: FontWeight.w700,
    lineHeight: 16,
    letterSpacing: 0.4,
    color: color,
  );

  static TextStyle labelSmall({Color? color}) => _style(
    family: bodyFontFamily,
    size: 12,
    weight: FontWeight.w700,
    lineHeight: 14,
    letterSpacing: 0.5,
    color: color,
  );

  static TextStyle monoSmall({Color? color}) => _style(
    family: monoFontFamily,
    size: 12,
    weight: FontWeight.w500,
    lineHeight: 16,
    color: color,
  );

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(seedColor: primary).copyWith(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: secondary,
      onSecondary: onPrimary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onSecondaryContainer,
      tertiary: const Color(0xFF401B1B),
      onTertiary: onPrimary,
      tertiaryContainer: const Color(0xFF5A302F),
      onTertiaryContainer: const Color(0xFFFFDAD8),
      error: error,
      onError: onPrimary,
      errorContainer: errorContainer,
      onErrorContainer: onErrorContainer,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outlineVariant,
      surfaceContainerLowest: surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh,
      surfaceContainerHighest: surfaceContainerHighest,
      inverseSurface: const Color(0xFF2F312F),
      onInverseSurface: const Color(0xFFF0F1EE),
      inversePrimary: const Color(0xFFA5D0B9),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      textTheme: TextTheme(
        displayLarge: displayLarge(),
        displayMedium: displayLargeMobile(),
        displaySmall: headlineLarge(),
        headlineLarge: headlineLarge(),
        headlineMedium: headlineLargeMobile(),
        headlineSmall: headlineMedium(),
        titleLarge: titleLarge(),
        titleMedium: titleMedium(),
        titleSmall: labelLarge(),
        bodyLarge: bodyLarge(),
        bodyMedium: bodyMedium(),
        bodySmall: bodySmall(),
        labelLarge: labelLarge(),
        labelMedium: labelMedium(),
        labelSmall: labelSmall(),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceContainerLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: cardBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusDefault),
          borderSide: const BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusDefault),
          borderSide: const BorderSide(color: cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusDefault),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: const StadiumBorder(),
          textStyle: labelLarge(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: const StadiumBorder(),
          side: const BorderSide(color: cardBorder),
          textStyle: labelLarge(),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceContainerLowest,
        indicatorColor: primaryLight,
        surfaceTintColor: surfaceContainerLowest,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: bodyFontFamily,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? primary : textSecondary,
          );
        }),
      ),
    );
  }
}
