import 'package:material_ui/material_ui.dart';

/// Design system for the post-login customer and vendor workspaces.
///
/// Built in a monochrome architectural + electric-lime radar language:
/// alabaster surfaces, hairline borders, solid obsidian charcoal actions,
/// glowing lime map signals, Plus Jakarta Sans UI typography, and JetBrains
/// Mono telemetry values.
///
/// Pre-login screens (splash, onboarding, login, register) keep their own
/// dedicated themes untouched.
class WorkspaceTheme {
  static const String displayFontFamily = 'PlusJakartaSans';
  static const String fontFamily = 'PlusJakartaSans';
  static const String bodyFontFamily = 'PlusJakartaSans';
  static const String monoFontFamily = 'JetBrainsMono';

  // Brand & action colors.
  static const Color primary = Color(0xFF171917);
  static const Color primaryContainer = Color(0xFF262926);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFD5E6C3);
  static const Color primaryLight = Color(0xFFE9EBE7);

  // Signature electric-lime radar signal.
  static const Color lime = Color(0xFFB5E849);
  static const Color limeInk = Color(0xFF3B6607);
  static const Color limeSoft = Color(0xFFEBF7D0);

  static const Color accent = lime;
  static const Color onAccent = Color(0xFF141714);
  static const Color accentContainer = limeSoft;
  static const Color onAccentContainer = Color(0xFF284805);

  // Architectural neutrals.
  static const Color warmBand = Color(0xFFEFEFED);
  static const Color warmBandStrong = Color(0xFFE4E6E2);
  static const Color surface = Color(0xFFF5F6F4);
  static const Color surfaceLow = Color(0xFFECEEEB);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFE1E3DF);
  static const Color outlineVariant = Color(0xFFE1E3DF);
  static const Color textPrimary = Color(0xFF141614);
  static const Color textSecondary = Color(0xFF555955);
  static const Color textMuted = Color(0xFF838882);

  // Supporting tones.
  static const Color secondaryContainer = Color(0xFFE8EAE6);
  static const Color onSecondaryContainer = Color(0xFF171917);
  static const Color success = limeInk;
  static const Color successContainer = limeSoft;
  static const Color onSuccessContainer = Color(0xFF244204);
  static const Color warning = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);
  static const Color danger = Color(0xFFBA1A1A);
  static const Color dangerContainer = Color(0xFFFFDAD6);
  static const Color onDangerContainer = Color(0xFF93000A);

  // Radii.
  static const double radiusSm = 8;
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

  static TextStyle displayLargeMobile({Color? color}) => _style(
    family: displayFontFamily,
    size: 30,
    weight: FontWeight.w700,
    lineHeight: 36,
    letterSpacing: -0.3,
    color: color,
  );

  static TextStyle headlineMobile({Color? color}) => _style(
    family: displayFontFamily,
    size: 24,
    weight: FontWeight.w700,
    lineHeight: 30,
    letterSpacing: -0.2,
    color: color,
  );

  static TextStyle headlineMd({Color? color}) => _style(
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

  static TextStyle monoLarge({Color? color}) => _style(
    family: monoFontFamily,
    size: 28,
    weight: FontWeight.w500,
    lineHeight: 32,
    color: color,
  );

  static ThemeData light() {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: primaryContainer,
          onPrimaryContainer: onPrimaryContainer,
          secondary: const Color(0xFF526259),
          onSecondary: onAccent,
          secondaryContainer: secondaryContainer,
          onSecondaryContainer: onSecondaryContainer,
          tertiary: const Color(0xFF401B1B),
          onTertiary: onAccent,
          tertiaryContainer: const Color(0xFF5A302F),
          onTertiaryContainer: const Color(0xFFFFDAD8),
          error: danger,
          onError: Colors.white,
          errorContainer: dangerContainer,
          onErrorContainer: onDangerContainer,
          surface: surface,
          onSurface: textPrimary,
          surfaceDim: const Color(0xFFDADAD7),
          surfaceBright: surface,
          surfaceContainerLowest: surfaceContainerLowest,
          surfaceContainerLow: surfaceLow,
          surfaceContainer: const Color(0xFFEEEEEB),
          surfaceContainerHigh: const Color(0xFFE8E8E5),
          surfaceContainerHighest: const Color(0xFFE2E3E0),
          onSurfaceVariant: textSecondary,
          outline: textMuted,
          outlineVariant: outlineVariant,
          inverseSurface: const Color(0xFF2F312F),
          onInverseSurface: const Color(0xFFF0F1EE),
          inversePrimary: const Color(0xFFA5D0B9),
        );

    final baseTextTheme = ThemeData.light().textTheme.apply(
      fontFamily: bodyFontFamily,
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: bodyFontFamily,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      splashFactory: InkSparkle.splashFactory,
      textTheme: baseTextTheme.copyWith(
        headlineLarge: headlineMobile(color: textPrimary),
        headlineMedium: headlineMd(color: textPrimary),
        headlineSmall: headlineMd(color: textPrimary),
        titleLarge: titleLarge(color: textPrimary),
        titleMedium: titleMedium(color: textPrimary),
        bodyLarge: bodyLarge(color: textPrimary),
        bodyMedium: bodyMedium(color: textPrimary),
        bodySmall: bodySmall(color: textSecondary),
        labelLarge: labelLarge(color: textPrimary),
        labelMedium: labelMedium(color: textSecondary),
        labelSmall: labelSmall(color: textSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        titleSpacing: pageMargin,
        titleTextStyle: headlineMd(color: textPrimary),
        iconTheme: const IconThemeData(color: textPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        color: surfaceContainerLowest,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: outlineVariant),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: gutterLg,
          vertical: 15,
        ),
        hintStyle: bodyMedium(color: textMuted),
        labelStyle: bodyMedium(color: textSecondary),
        floatingLabelStyle: labelMedium(color: primary),
        helperStyle: bodySmall(color: textSecondary),
        errorStyle: bodySmall(color: danger),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: danger, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: primary,
          foregroundColor: onPrimary,
          disabledBackgroundColor: outlineVariant.withValues(alpha: 0.6),
          disabledForegroundColor: textMuted,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: labelLarge(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: primary,
          backgroundColor: surfaceContainerLowest,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: outlineVariant),
          shape: const StadiumBorder(),
          textStyle: labelLarge(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm),
          ),
          textStyle: labelLarge(),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 2,
        highlightElevation: 4,
        shape: const StadiumBorder(),
        extendedTextStyle: labelLarge(),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXl),
        ),
        titleTextStyle: headlineMd(color: textPrimary),
        contentTextStyle: bodyMedium(color: textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: primary,
        contentTextStyle: bodyMedium(color: onPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        insetPadding: const EdgeInsets.all(pageMargin),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: secondaryContainer,
        circularTrackColor: secondaryContainer,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onPrimary
              : surfaceContainerLowest,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? primary : outlineVariant,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusXl)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceContainerLowest,
        indicatorColor: primary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return labelSmall(color: selected ? primary : textMuted);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? onPrimary : textMuted,
            size: 22,
          );
        }),
      ),
    );
  }
}
