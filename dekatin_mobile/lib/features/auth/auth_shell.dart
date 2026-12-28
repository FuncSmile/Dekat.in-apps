import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Palette tokens dedicated to the modern botanical auth flow (Login & Register).
class AuthPalette {
  static const Color skyTop = Color(0xFFE4F3EA);
  static const Color skyBottom = Color(0xFFCDE5D6);
  static const Color cloud = Color(0xFFB5D8C2);
  static const Color primaryInk = Color(0xFF012D1D);
  static const Color mutedInk = Color(0xFF55635B);
  static const Color ctaGreen = Color(0xFF8EC972);
  static const Color iconGreen = Color(0xFF47894B);
  static const Color fieldBorder = Color(0xFFC3CEC6);
  static const Color fieldFill = Color(0xFFFDFEFD);
  static const Color divider = Color(0xFFD5DFD8);
  static const Color sheetBg = Color(0xFFFFFFFF);
  static const Color danger = Color(0xFFBA1A1A);

  static const String displayFont = 'SourceSerif4';
  static const String bodyFont = 'Karla';
}

/// Shared layout shell for Login and Register screens featuring a soft
/// mint-sage illustrated sky hero with a tilted smartphone-stall illustration
/// tucked cleanly behind an overlapping rounded white form sheet.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.heroTitle,
    required this.sheetTitle,
    this.sheetSubtitle,
    this.showBackButton = false,
    this.onBack,
    required this.child,
  });

  final String heroTitle;
  final String sheetTitle;
  final String? sheetSubtitle;
  final bool showBackButton;
  final VoidCallback? onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AuthPalette.sheetBg,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AuthPalette.sheetBg,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AuthPalette.skyTop,
                AuthPalette.skyBottom,
                AuthPalette.sheetBg,
              ],
              stops: [0.0, 0.28, 0.28],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stageWidth = math.min(constraints.maxWidth, 520.0);
              final compact =
                  constraints.maxHeight < 680 || constraints.maxWidth < 360;
              final heroHeight = compact ? 152.0 : 212.0;
              final overlap = compact ? 24.0 : 28.0;
              final minSheetHeight = math.max(
                0.0,
                constraints.maxHeight - (heroHeight - overlap),
              );

              final sheetWidget = Container(
                width: double.infinity,
                constraints: BoxConstraints(minHeight: minSheetHeight),
                decoration: const BoxDecoration(
                  color: AuthPalette.sheetBg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x16012D1D),
                      blurRadius: 24,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      compact ? 20 : 28,
                      24,
                      compact ? 20 : 28,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          sheetTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AuthPalette.bodyFont,
                            fontSize: compact ? 18 : 19,
                            fontWeight: FontWeight.w700,
                            color: AuthPalette.primaryInk,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (sheetSubtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            sheetSubtitle!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: AuthPalette.bodyFont,
                              fontSize: 13.5,
                              color: AuthPalette.mutedInk,
                              height: 1.3,
                            ),
                          ),
                        ],
                        SizedBox(height: compact ? 14 : 24),
                        child,
                      ],
                    ),
                  ),
                ),
              );

              return Center(
                child: SizedBox(
                  width: stageWidth,
                  height: constraints.maxHeight,
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const ClampingScrollPhysics(),
                    child: Stack(
                      children: [
                        // Illustrated mint-sage sky hero sitting behind the sheet.
                        SizedBox(
                          width: stageWidth,
                          height: heroHeight,
                          child: ClipRect(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        AuthPalette.skyTop,
                                        AuthPalette.skyBottom,
                                      ],
                                    ),
                                  ),
                                ),
                                const CustomPaint(painter: _AuthSkyPainter()),
                                // Tilted smartphone market-stall illustration tucked behind sheet.
                                Positioned(
                                  right: compact ? 8 : 18,
                                  bottom: compact ? -28 : -32,
                                  child: Transform.rotate(
                                    angle: -0.12,
                                    child: SizedBox(
                                      width: compact ? 118 : 140,
                                      height: compact ? 148 : 176,
                                      child: const CustomPaint(
                                        painter: _AuthPhoneStallPainter(),
                                      ),
                                    ),
                                  ),
                                ),
                                SafeArea(
                                  bottom: false,
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      24,
                                      compact ? 10 : 16,
                                      compact ? 132 : 148,
                                      overlap + (compact ? 6 : 12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment: showBackButton
                                          ? MainAxisAlignment.spaceBetween
                                          : MainAxisAlignment.end,
                                      children: [
                                        if (showBackButton)
                                          _AuthBackButton(onTap: onBack),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.bottomLeft,
                                            child: Text(
                                              heroTitle,
                                              style: TextStyle(
                                                fontFamily:
                                                    AuthPalette.displayFont,
                                                fontSize: compact ? 26 : 32,
                                                fontWeight: FontWeight.w700,
                                                height: 1.12,
                                                letterSpacing: -0.4,
                                                color: AuthPalette.primaryInk,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Overlapping rounded white sheet.
                        Padding(
                          padding: EdgeInsets.only(top: heroHeight - overlap),
                          child: reduceMotion
                              ? sheetWidget
                              : TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0.0, end: 1.0),
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, t, child) => Opacity(
                                    opacity: 0.2 + 0.8 * t,
                                    child: Transform.translate(
                                      offset: Offset(0, 14 * (1 - t)),
                                      child: child,
                                    ),
                                  ),
                                  child: sheetWidget,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AuthBackButton extends StatelessWidget {
  const _AuthBackButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kembali',
      child: Material(
        color: Colors.white.withValues(alpha: 0.86),
        shape: const CircleBorder(
          side: BorderSide(color: AuthPalette.fieldBorder, width: 0.8),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 19,
              color: AuthPalette.primaryInk,
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined reference-style form field with colored leading icon and vertical divider.
class AuthInputField extends StatelessWidget {
  const AuthInputField({
    super.key,
    required this.controller,
    required this.labelText,
    required this.hintText,
    required this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String labelText;
  final String hintText;
  final IconData prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final Widget? suffixIcon;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    const borderRadius = BorderRadius.all(Radius.circular(12));

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted,
      style: const TextStyle(
        fontFamily: AuthPalette.bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AuthPalette.primaryInk,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: AuthPalette.fieldFill,
        labelText: labelText,
        hintText: hintText,
        hintStyle: TextStyle(
          fontFamily: AuthPalette.bodyFont,
          fontSize: 14.5,
          color: AuthPalette.mutedInk.withValues(alpha: 0.72),
        ),
        labelStyle: const TextStyle(
          fontFamily: AuthPalette.bodyFont,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AuthPalette.mutedInk,
        ),
        floatingLabelStyle: const TextStyle(
          fontFamily: AuthPalette.bodyFont,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AuthPalette.primaryInk,
        ),
        errorStyle: const TextStyle(
          fontFamily: AuthPalette.bodyFont,
          fontSize: 12,
          color: AuthPalette.danger,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 56, minHeight: 24),
        prefixIcon: SizedBox(
          width: 56,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(prefixIcon, size: 20, color: AuthPalette.iconGreen),
              const SizedBox(width: 12),
              Container(width: 1, height: 22, color: AuthPalette.divider),
            ],
          ),
        ),
        suffixIcon: suffixIcon,
        border: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: AuthPalette.fieldBorder, width: 1.2),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: AuthPalette.fieldBorder, width: 1.2),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: AuthPalette.primaryInk, width: 1.6),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: AuthPalette.danger, width: 1.2),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: AuthPalette.danger, width: 1.6),
        ),
      ),
    );
  }
}

/// Soft rounded error banner used on Login and Register sheets.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AuthPalette.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuthPalette.danger.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AuthPalette.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: AuthPalette.bodyFont,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AuthPalette.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fresh leaf-green full-width primary CTA matching the reference design.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.isBusy,
    required this.onPressed,
  });

  final String label;
  final bool isBusy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isBusy ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: AuthPalette.ctaGreen,
        foregroundColor: AuthPalette.primaryInk,
        disabledBackgroundColor: AuthPalette.ctaGreen.withValues(alpha: 0.55),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: AuthPalette.bodyFont,
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
      child: isBusy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AuthPalette.primaryInk,
              ),
            )
          : Text(label),
    );
  }
}

class _AuthSkyPainter extends CustomPainter {
  const _AuthSkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final cloudPaint = Paint()..color = AuthPalette.cloud.withValues(alpha: 0.45);
    final softArc = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // Gentle organic hill curve near lower sky.
    final hill = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.25, h * 0.58, w * 0.55, h * 0.72)
      ..quadraticBezierTo(w * 0.80, h * 0.84, w, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill, cloudPaint);

    // Stylized floating clouds.
    _drawCloud(canvas, Offset(w * 0.26, h * 0.52), 26, cloudPaint);
    _drawCloud(canvas, Offset(w * 0.60, h * 0.24), 22, cloudPaint);
    _drawCloud(canvas, Offset(w * 0.12, h * 0.76), 18, cloudPaint);

    // Subtle decorative radar arc radiating from top-right.
    final origin = Offset(w * 0.82, h * 0.22);
    canvas.drawCircle(origin, 48, softArc);
    canvas.drawCircle(origin, 80, softArc);
  }

  void _drawCloud(Canvas canvas, Offset center, double r, Paint paint) {
    final baseRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center.translate(0, r * 0.2),
        width: r * 2.5,
        height: r * 0.65,
      ),
      Radius.circular(r * 0.35),
    );
    canvas.drawRRect(baseRect, paint);
    canvas.drawCircle(center.translate(-r * 0.35, -r * 0.08), r * 0.42, paint);
    canvas.drawCircle(center.translate(r * 0.12, -r * 0.18), r * 0.52, paint);
    canvas.drawCircle(center.translate(r * 0.62, -r * 0.02), r * 0.34, paint);
  }

  @override
  bool shouldRepaint(covariant _AuthSkyPainter oldDelegate) => false;
}

class _AuthPhoneStallPainter extends CustomPainter {
  const _AuthPhoneStallPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Soft ambient shadow behind phone.
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, 4, w - 8, h - 8),
      const Radius.circular(22),
    );
    canvas.save();
    canvas.translate(-2, 6);
    canvas.drawRRect(
      outerRect,
      Paint()
        ..color = AuthPalette.primaryInk.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();

    // Dark-moss phone frame.
    canvas.drawRRect(outerRect, Paint()..color = const Color(0xFF12241C));

    // Warm cream phone screen.
    final screenRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(9, 9, w - 18, h - 18),
      const Radius.circular(17),
    );
    canvas.drawRRect(screenRect, Paint()..color = const Color(0xFFF5F1E6));

    // Top speaker notch.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w / 2, 17), width: w * 0.32, height: 4.5),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF12241C),
    );

    // Subtle radar arcs on screen above the stall awning.
    final radarCenter = Offset(w / 2, h * 0.38);
    final wavePaint = Paint()
      ..color = const Color(0xFF58A44B).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawArc(
      Rect.fromCircle(center: radarCenter, radius: w * 0.22),
      math.pi * 1.15,
      math.pi * 0.7,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: radarCenter, radius: w * 0.31),
      math.pi * 1.15,
      math.pi * 0.7,
      false,
      wavePaint,
    );

    // Wooden stand poles.
    final woodPaint = Paint()..color = const Color(0xFF7D4F2D);
    final stallLeft = w * 0.21;
    final stallRight = w * 0.79;
    final awningBottom = h * 0.56;
    final counterTop = h * 0.74;
    canvas.drawRect(
      Rect.fromLTWH(stallLeft + 5, awningBottom - 2, 5.5, counterTop - awningBottom + 24),
      woodPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(stallRight - 10.5, awningBottom - 2, 5.5, counterTop - awningBottom + 24),
      woodPaint,
    );

    // Warm counter plank & small parcel box accent.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(stallLeft - 2, counterTop, stallRight - stallLeft + 4, 8),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF9C6639),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.54, counterTop - 16, w * 0.16, 16),
        const Radius.circular(2.5),
      ),
      Paint()..color = const Color(0xFFE7C8A0),
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.54, counterTop - 10, w * 0.16, 2),
      Paint()..color = const Color(0xFFC2512D).withValues(alpha: 0.7),
    );

    // Scalloped green-and-cream striped market stall awning.
    const stripes = 5;
    final awningTop = h * 0.36;
    final topInset = w * 0.08;
    final totalTopW = (stallRight - stallLeft) - topInset * 2;
    final totalBotW = stallRight - stallLeft + 8;
    final botLeft = stallLeft - 4;
    final greenAwning = Paint()..color = const Color(0xFF58A44B);
    final creamAwning = Paint()..color = const Color(0xFFFAFBF8);
    const scallopShadowColor = Color(0xFF3E7D34);

    for (var i = 0; i < stripes; i++) {
      final t0 = i / stripes;
      final t1 = (i + 1) / stripes;
      final xTop0 = stallLeft + topInset + totalTopW * t0;
      final xTop1 = stallLeft + topInset + totalTopW * t1;
      final xBot0 = botLeft + totalBotW * t0;
      final xBot1 = botLeft + totalBotW * t1;
      final paint = i.isEven ? greenAwning : creamAwning;

      final panel = Path()
        ..moveTo(xTop0, awningTop)
        ..lineTo(xTop1, awningTop)
        ..lineTo(xBot1, awningBottom)
        ..lineTo(xBot0, awningBottom)
        ..close();
      canvas.drawPath(panel, paint);

      final scallopR = (xBot1 - xBot0) / 2;
      final scallopCenter = Offset((xBot0 + xBot1) / 2, awningBottom);
      canvas.drawCircle(scallopCenter, scallopR, paint);
      canvas.drawArc(
        Rect.fromCircle(center: scallopCenter, radius: scallopR),
        0,
        math.pi,
        false,
        Paint()
          ..color = (i.isEven ? scallopShadowColor : AuthPalette.fieldBorder)
              .withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // Crisp hairline around awning top edge.
    canvas.drawLine(
      Offset(stallLeft + topInset, awningTop),
      Offset(stallRight - topInset, awningTop),
      Paint()
        ..color = const Color(0xFF3E7D34)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _AuthPhoneStallPainter oldDelegate) => false;
}
