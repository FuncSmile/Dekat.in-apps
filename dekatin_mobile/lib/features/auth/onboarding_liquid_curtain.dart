import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

double _safeClamp(double value, double min, double max) {
  if (max < min) return min;
  return value.clamp(min, max).toDouble();
}

/// Geometry helper describing the active organic liquid curtain wave.
class _LiquidWaveMetrics {
  const _LiquidWaveMetrics({
    required this.edgeX,
    required this.apexX,
    required this.cy,
    required this.topCtrlX,
    required this.topCtrlY,
    required this.apexTopCtrlY,
    required this.apexBotCtrlY,
    required this.botCtrlX,
    required this.botCtrlY,
    required this.bulge,
    required this.sine,
    required this.isForward,
  });

  final double edgeX;
  final double apexX;
  final double cy;
  final double topCtrlX;
  final double topCtrlY;
  final double apexTopCtrlY;
  final double apexBotCtrlY;
  final double botCtrlX;
  final double botCtrlY;
  final double bulge;
  final double sine;
  final bool isForward;

  factory _LiquidWaveMetrics.compute({
    required Size size,
    required double progress,
    required int direction,
    required double centerYFraction,
    double velocityBoost = 0,
  }) {
    final w = size.width;
    final h = size.height;
    final p = progress.clamp(0.0, 1.0);
    final v = velocityBoost.clamp(0.0, 1.0);
    final sine = math.sin(p * math.pi);
    final isForward = direction >= 0;

    final maxBulge = math.min(w * 0.26, 108.0);
    final bulge = sine * maxBulge * (1.0 + 0.22 * v);
    final overshoot = maxBulge * 1.35;

    final edgeX = isForward
        ? w - p * (w + overshoot)
        : -overshoot + p * (w + overshoot);

    final cy = _safeClamp(centerYFraction * h, h * 0.18, h * 0.82);
    final spread = _safeClamp(
      h * (0.24 + 0.14 * sine),
      math.min(110.0, h * 0.35),
      h * 0.42,
    );

    final dirSign = isForward ? -1.0 : 1.0;
    final apexX = edgeX + dirSign * bulge;
    // Slight outward surface-tension inflection near the top & bottom borders.
    final shoulderX = edgeX - dirSign * bulge * 0.08;
    final topCtrlY = _safeClamp(cy - spread * 0.92, 0.0, cy);
    final botCtrlY = _safeClamp(cy + spread * 0.92, cy, h);
    final apexTopCtrlY = _safeClamp(cy - spread * 0.52, 0.0, cy);
    final apexBotCtrlY = _safeClamp(cy + spread * 0.52, cy, h);

    return _LiquidWaveMetrics(
      edgeX: edgeX,
      apexX: apexX,
      cy: cy,
      topCtrlX: shoulderX,
      topCtrlY: topCtrlY,
      apexTopCtrlY: apexTopCtrlY,
      apexBotCtrlY: apexBotCtrlY,
      botCtrlX: shoulderX,
      botCtrlY: botCtrlY,
      bulge: bulge,
      sine: sine,
      isForward: isForward,
    );
  }
}

/// Builds a C1-continuous organic liquid wave clip path for revealing the
/// incoming onboarding slide.
Path buildLiquidCurtainPath({
  required Size size,
  required double progress,
  required int direction,
  required double centerYFraction,
  double velocityBoost = 0,
}) {
  final w = size.width;
  final h = size.height;
  if (w <= 0 || h <= 0) return Path();

  final m = _LiquidWaveMetrics.compute(
    size: size,
    progress: progress,
    direction: direction,
    centerYFraction: centerYFraction,
    velocityBoost: velocityBoost,
  );

  final path = Path();
  final anchorX = m.isForward ? w : 0.0;

  path
    ..moveTo(anchorX, 0)
    ..lineTo(m.edgeX, 0)
    ..cubicTo(
      m.topCtrlX,
      m.topCtrlY,
      m.apexX,
      m.apexTopCtrlY,
      m.apexX,
      m.cy,
    )
    ..cubicTo(
      m.apexX,
      m.apexBotCtrlY,
      m.botCtrlX,
      m.botCtrlY,
      m.edgeX,
      h,
    )
    ..lineTo(anchorX, h)
    ..close();

  return path;
}

/// Builds the open curved boundary of the liquid wave lip for painting edge
/// shadow and specular highlights.
Path buildLiquidCurtainEdgeStroke({
  required Size size,
  required double progress,
  required int direction,
  required double centerYFraction,
  double velocityBoost = 0,
}) {
  final w = size.width;
  final h = size.height;
  if (w <= 0 || h <= 0) return Path();

  final m = _LiquidWaveMetrics.compute(
    size: size,
    progress: progress,
    direction: direction,
    centerYFraction: centerYFraction,
    velocityBoost: velocityBoost,
  );

  return Path()
    ..moveTo(m.edgeX, 0)
    ..cubicTo(
      m.topCtrlX,
      m.topCtrlY,
      m.apexX,
      m.apexTopCtrlY,
      m.apexX,
      m.cy,
    )
    ..cubicTo(
      m.apexX,
      m.apexBotCtrlY,
      m.botCtrlX,
      m.botCtrlY,
      m.edgeX,
      h,
    );
}

/// Clips the incoming onboarding slide along the interactive liquid curtain.
class LiquidCurtainClipper extends CustomClipper<Path> {
  const LiquidCurtainClipper({
    required this.progress,
    required this.direction,
    required this.centerYFraction,
    this.velocityBoost = 0,
  });

  final double progress;
  final int direction;
  final double centerYFraction;
  final double velocityBoost;

  @override
  Path getClip(Size size) {
    return buildLiquidCurtainPath(
      size: size,
      progress: progress,
      direction: direction,
      centerYFraction: centerYFraction,
      velocityBoost: velocityBoost,
    );
  }

  @override
  bool shouldReclip(covariant LiquidCurtainClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.direction != direction ||
        oldClipper.centerYFraction != centerYFraction ||
        oldClipper.velocityBoost != velocityBoost;
  }
}

/// Paints a soft depth shadow ahead of the liquid lip and a delicate specular
/// highlight directly along its crest.
class LiquidCurtainEdgePainter extends CustomPainter {
  const LiquidCurtainEdgePainter({
    required this.progress,
    required this.direction,
    required this.centerYFraction,
    required this.incomingDark,
    this.velocityBoost = 0,
  });

  final double progress;
  final int direction;
  final double centerYFraction;
  final bool incomingDark;
  final double velocityBoost;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final p = progress.clamp(0.0, 1.0);
    final sine = math.sin(p * math.pi);
    if (sine <= 0.001) return;

    final edgePath = buildLiquidCurtainEdgeStroke(
      size: size,
      progress: p,
      direction: direction,
      centerYFraction: centerYFraction,
      velocityBoost: velocityBoost,
    );

    final shadowShift = direction >= 0 ? -5.0 : 5.0;
    canvas.save();
    canvas.translate(shadowShift, 0);
    canvas.drawPath(
      edgePath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18 * sine)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();

    canvas.drawPath(
      edgePath,
      Paint()
        ..color = Colors.white.withValues(
          alpha: (incomingDark ? 0.18 : 0.45) * sine,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant LiquidCurtainEdgePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.direction != direction ||
        oldDelegate.centerYFraction != centerYFraction ||
        oldDelegate.incomingDark != incomingDark ||
        oldDelegate.velocityBoost != velocityBoost;
  }
}

/// Paints the resting organic liquid peek along the right edge of Slides 1 & 2,
/// inviting users to drag or tap to reveal the next slide.
class LiquidIdlePeekPainter extends CustomPainter {
  const LiquidIdlePeekPainter({
    required this.fillColor,
    required this.gripColor,
    required this.breathe,
    this.centerYFraction = 0.5,
  });

  final Color fillColor;
  final Color gripColor;
  final double breathe;
  final double centerYFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final basePeek = _safeClamp(breathe, 8.0, 26.0);
    final baseX = w - basePeek;
    final cy = _safeClamp(centerYFraction * h, h * 0.25, h * 0.75);
    final bulge = 14.0 + basePeek * 0.65;
    final apexX = baseX - bulge;
    final spread = _safeClamp(h * 0.22, 100.0, 190.0);

    final path = Path()
      ..moveTo(w, 0)
      ..lineTo(baseX, 0)
      ..cubicTo(
        baseX + 2,
        cy - spread * 0.85,
        apexX,
        cy - spread * 0.48,
        apexX,
        cy,
      )
      ..cubicTo(
        apexX,
        cy + spread * 0.48,
        baseX + 2,
        cy + spread * 0.85,
        baseX,
        h,
      )
      ..lineTo(w, h)
      ..close();

    // Subtle edge shadow under the resting liquid peek.
    canvas.save();
    canvas.translate(-2.5, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Translucent vertical grip pill inviting horizontal swipe.
    final pillCenterX = apexX + (w - apexX) * 0.42;
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(pillCenterX, cy),
        width: 3.0,
        height: 28.0,
      ),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = gripColor.withValues(alpha: 0.48),
    );
  }

  @override
  bool shouldRepaint(covariant LiquidIdlePeekPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.gripColor != gripColor ||
        oldDelegate.breathe != breathe ||
        oldDelegate.centerYFraction != centerYFraction;
  }
}
