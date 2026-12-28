import 'package:material_ui/material_ui.dart';

/// Design tokens dedicated to the three-slide onboarding experience.
///
/// Kept separate from [AppTheme] so onboarding can keep the moss, terracotta,
/// and editorial typography treatment while the rest of the app continues to
/// use its original theme.
class OnboardingTheme {
  static const String displayFontFamily = 'SourceSerif4';
  static const String fontFamily = 'Karla';
  static const String bodyFontFamily = 'Karla';
  static const String monoFontFamily = 'JetBrainsMono';

  // Brand & action colors.
  static const Color primary = Color(0xFF012D1D);
  static const Color darkSurfaceGlow = Color(0xFF0A402B);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFCFFBE2);
  static const Color accent = Color(0xFFC2512D);
  static const Color onAccent = Color(0xFFFFFFFF);
  static const Color accentContainer = Color(0xFFFDE8E1);
  static const Color onAccentContainer = Color(0xFF6E2510);

  // Stationery neutrals.
  static const Color warmBand = Color(0xFFF5F1E6);
  static const Color surface = Color(0xFFF9FAF6);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color onSurfaceVariant = Color(0xFF414844);
  static const Color outlineVariant = Color(0xFFC1C8C2);

  // Supporting tones.
  static const Color secondaryContainer = Color(0xFFD5E7DB);
  static const Color onSecondaryContainer = Color(0xFF101E17);
  static const Color liveSuccess = Color(0xFF1F6E43);
  static const Color liveSuccessContainer = Color(0xFFD6F2E1);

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
  static const double pageMarginModern = 20;

  // Motion.
  static const Duration surfaceEnter = Duration(milliseconds: 240);
  static const Curve enterCurve = Cubic(0.2, 0, 0, 1);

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

  static TextStyle bodyLarge({Color? color}) => _style(
    family: bodyFontFamily,
    size: 16,
    weight: FontWeight.w400,
    lineHeight: 24,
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
}
