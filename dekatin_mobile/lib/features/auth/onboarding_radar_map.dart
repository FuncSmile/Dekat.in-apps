import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/onboarding_theme.dart';

/// Animated neighborhood radar map for the first onboarding slide.
///
/// Draws a warm, editorial street map with a looping dashed route, a pulsing
/// radar sweep around a moving bakso cart, and a destination pin. The
/// animation is entirely native Flutter, respects reduced-motion settings, and
/// loops seamlessly.
class OnboardingRadarMap extends StatefulWidget {
  const OnboardingRadarMap({super.key, this.semanticLabel});

  static const cartAsset = 'assets/images/onboarding/cart_bakso.png';

  final String? semanticLabel;

  @override
  State<OnboardingRadarMap> createState() => _OnboardingRadarMapState();
}

class _OnboardingRadarMapState extends State<OnboardingRadarMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.value = 0.34;
    } else {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? 'Peta radar animasi dengan gerobak bakso berkeliling di sekitar rumah',
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            final route = _radarRoutePath(size);
            final metric = route.computeMetrics().first;
            final minSide = math.min(size.width, size.height);

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final tangent = metric.getTangentForOffset(metric.length * t);
                final routePoint = tangent?.position ?? Offset.zero;
                final bounce = math.sin(t * math.pi * 2 * 8) * 1.4;
                final cartCenter = routePoint + Offset(0, bounce);
                final homeCenter = Offset(
                  size.width * 0.72,
                  size.height * 0.42,
                );
                final pinPulse = (math.sin(t * math.pi * 2 * 3) + 1) / 2;
                final maxDist = math.max(1.0, minSide * 0.85);
                final normalizedDist = ((routePoint - homeCenter).distance /
                        maxDist)
                    .clamp(0.0, 1.0);
                final distanceMeters = (80 + normalizedDist * 140).round();

                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    const Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _MapBasePainter()),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _MapMotionPainter(
                          progress: t,
                          route: route,
                          cartCenter: routePoint,
                          homeCenter: homeCenter,
                          radarRadius: minSide * 0.24,
                        ),
                      ),
                    ),
                    Positioned(
                      left: homeCenter.dx - 16,
                      top: homeCenter.dy - 16,
                      child: _HomeDestinationPin(pulse: pinPulse),
                    ),
                    Positioned(
                      left: cartCenter.dx - 23,
                      top: cartCenter.dy - 23,
                      child: const _MovingCartMarker(),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: _RadarStatusChip(progress: t),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: _LiveDistancePill(distanceMeters: distanceMeters),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Builds the closed neighborhood route in pixel coordinates. The loop follows
/// the street grid: down the left street, right along the bottom, up the middle
/// street, right again, up the right street, then left along the top street.
Path _radarRoutePath(Size size) {
  final w = size.width;
  final h = size.height;
  final r = math.min(w, h) * 0.045;

  final v1 = w * 0.29;
  final v2 = w * 0.585;
  final v3 = w * 0.865;
  final h1 = h * 0.29;
  final h2 = h * 0.55;
  final h3 = h * 0.80;

  return Path()
    ..moveTo(v1, h * 0.68)
    ..lineTo(v1, h3 - r)
    ..quadraticBezierTo(v1, h3, v1 + r, h3)
    ..lineTo(v2 - r, h3)
    ..quadraticBezierTo(v2, h3, v2, h3 - r)
    ..lineTo(v2, h2 + r)
    ..quadraticBezierTo(v2, h2, v2 + r, h2)
    ..lineTo(v3 - r, h2)
    ..quadraticBezierTo(v3, h2, v3, h2 - r)
    ..lineTo(v3, h1 + r)
    ..quadraticBezierTo(v3, h1, v3 - r, h1)
    ..lineTo(v1 + r, h1)
    ..quadraticBezierTo(v1, h1, v1, h1 + r)
    ..close();
}

class _MapBasePainter extends CustomPainter {
  const _MapBasePainter();

  static const _ground = Color(0xFFEDE7D8);
  static const _paper = Color(0xFFFBF9F2);
  static const _sage = Color(0xFFD5E7DB);
  static const _sageDeep = Color(0xFFA9C7B4);
  static const _stone = Color(0xFFE8E8E5);
  static const _clay = Color(0xFFFDE8E1);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.drawRect(Offset.zero & size, Paint()..color = _ground);

    // Subtle road center marks on the two widest avenues.
    final roadMark = Paint()
      ..color = OnboardingTheme.outlineVariant.withValues(alpha: 0.35)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final dash = Paint()
      ..color = roadMark.color
      ..strokeWidth = roadMark.strokeWidth
      ..strokeCap = StrokeCap.round;
    _drawDashedLine(
      canvas,
      Offset(0, h * 0.55),
      Offset(w, h * 0.55),
      dash,
      dashLength: 5,
      gap: 9,
    );
    _drawDashedLine(
      canvas,
      Offset(w * 0.585, 0),
      Offset(w * 0.585, h),
      dash,
      dashLength: 5,
      gap: 9,
    );

    final radius = math.min(w, h) * 0.045;
    final border = Paint()
      ..color = OnboardingTheme.outlineVariant.withValues(alpha: 0.40)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    void block(
      double l,
      double t,
      double r,
      double b,
      Color color, {
      bool park = false,
      bool buildings = false,
      double tint = 0,
    }) {
      final rect = Rect.fromLTRB(l * w, t * h, r * w, b * h);
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(rrect, Paint()..color = color);
      canvas.drawRRect(rrect, border);

      if (park) {
        _drawPark(canvas, rect, radius);
      } else if (buildings) {
        _drawBuildings(canvas, rect, radius, tint);
      }
    }

    // Row 1
    block(0.035, 0.055, 0.250, 0.250, _sage, park: true);
    block(0.330, 0.055, 0.545, 0.250, _paper, buildings: true, tint: 0.16);
    block(0.625, 0.055, 0.830, 0.250, _clay, buildings: true, tint: 0.20);
    block(0.905, 0.055, 1.000, 0.250, _stone, buildings: true, tint: 0.14);

    // Row 2
    block(0.035, 0.330, 0.250, 0.510, _paper, buildings: true, tint: 0.15);
    block(0.330, 0.330, 0.545, 0.510, _sage, park: true);
    block(
      0.625,
      0.330,
      0.830,
      0.510,
      _clay,
      park: false,
      buildings: true,
      tint: 0.18,
    );
    block(0.905, 0.330, 1.000, 0.510, _paper, buildings: true, tint: 0.13);

    // Row 3
    block(0.035, 0.590, 0.250, 0.760, _stone, buildings: true, tint: 0.13);
    block(0.330, 0.590, 0.545, 0.760, _paper, buildings: true, tint: 0.15);
    block(0.625, 0.590, 0.830, 0.760, _sage, buildings: true, tint: 0.12);
    block(0.905, 0.590, 1.000, 0.760, _sage, park: true);

    // Row 4 (bleeds past the bottom edge)
    block(0.035, 0.840, 0.250, 1.000, _paper, buildings: true, tint: 0.14);
    block(0.330, 0.840, 0.545, 1.000, _clay, buildings: true, tint: 0.16);
    block(0.625, 0.840, 0.830, 1.000, _stone, buildings: true, tint: 0.12);
    block(0.905, 0.840, 1.000, 1.000, _clay, buildings: true, tint: 0.14);
  }

  void _drawBuildings(Canvas canvas, Rect rect, double radius, double tint) {
    final inset = rect.width * 0.16;
    final inner = rect.deflate(inset);
    if (inner.width <= 2 || inner.height <= 2) return;

    final gap = math.min(inner.width, inner.height) * 0.10;
    final cellW = (inner.width - gap) / 2;
    final cellH = (inner.height - gap) / 2;
    final fill = Paint()
      ..color = OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.50);
    final line = Paint()
      ..color = OnboardingTheme.outlineVariant.withValues(alpha: tint)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final radiusSmall = Radius.circular(radius * 0.55);

    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 2; col++) {
        final cell = Rect.fromLTWH(
          inner.left + col * (cellW + gap),
          inner.top + row * (cellH + gap),
          cellW,
          cellH,
        );
        final rr = RRect.fromRectAndRadius(cell, radiusSmall);
        canvas.drawRRect(rr, fill);
        canvas.drawRRect(rr, line);
      }
    }
  }

  void _drawPark(Canvas canvas, Rect rect, double radius) {
    final treeLight = Paint()..color = _sageDeep.withValues(alpha: 0.75);
    final treeDark = Paint()
      ..color = OnboardingTheme.primary.withValues(alpha: 0.28);
    final path = Paint()
      ..color = OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.70)
      ..strokeWidth = math.max(2.0, rect.shortestSide * 0.055)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Winding park footpath.
    final pathRect = rect.deflate(rect.width * 0.12);
    canvas.drawPath(
      Path()
        ..moveTo(pathRect.left, pathRect.bottom - pathRect.height * 0.15)
        ..quadraticBezierTo(
          pathRect.center.dx,
          pathRect.top + pathRect.height * 0.30,
          pathRect.right,
          pathRect.top + pathRect.height * 0.12,
        ),
      path,
    );

    final trees = <(double, double, double)>[
      (0.20, 0.22, 0.055),
      (0.42, 0.34, 0.040),
      (0.72, 0.24, 0.062),
      (0.80, 0.66, 0.045),
      (0.30, 0.72, 0.058),
      (0.55, 0.78, 0.038),
    ];
    for (var i = 0; i < trees.length; i++) {
      final (fx, fy, fr) = trees[i];
      final center = Offset(
        rect.left + rect.width * fx,
        rect.top + rect.height * fy,
      );
      final r = rect.shortestSide * fr;
      canvas.drawCircle(center, r, i.isEven ? treeLight : treeDark);
      canvas.drawCircle(
        center.translate(-r * 0.25, -r * 0.25),
        r * 0.35,
        Paint()
          ..color = OnboardingTheme.surfaceContainerLowest.withValues(
            alpha: 0.3,
          ),
      );
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint paint, {
    required double dashLength,
    required double gap,
  }) {
    final total = (to - from).distance;
    if (total <= 0) return;
    final direction = (to - from) / total;
    var cursor = 0.0;
    while (cursor < total) {
      final end = math.min(cursor + dashLength, total);
      canvas.drawLine(from + direction * cursor, from + direction * end, paint);
      cursor += dashLength + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _MapBasePainter oldDelegate) => false;
}

class _MapMotionPainter extends CustomPainter {
  const _MapMotionPainter({
    required this.progress,
    required this.route,
    required this.cartCenter,
    required this.homeCenter,
    required this.radarRadius,
  });

  final double progress;
  final Path route;
  final Offset cartCenter;
  final Offset homeCenter;
  final double radarRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide <= 0) return;

    // Subtle rotating radar sweep cone centered on the user's home pin.
    final sweepRadius = math.max(size.width, size.height) * 0.42;
    final sweepRect = Rect.fromCircle(center: homeCenter, radius: sweepRadius);
    final sweepAngle = progress * math.pi * 2 * 2;
    canvas.save();
    canvas.translate(homeCenter.dx, homeCenter.dy);
    canvas.rotate(sweepAngle);
    canvas.translate(-homeCenter.dx, -homeCenter.dy);
    canvas.drawCircle(
      homeCenter,
      sweepRadius,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 0.55,
          colors: [
            OnboardingTheme.accent.withValues(alpha: 0.0),
            OnboardingTheme.accent.withValues(alpha: 0.16),
          ],
          stops: const [0.0, 1.0],
        ).createShader(sweepRect),
    );
    canvas.restore();

    // Soft lift under the dashed route.
    canvas.drawPath(
      route,
      Paint()
        ..color = OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.72)
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    // Flowing terracotta dashed route.
    final dashPaint = Paint()
      ..color = OnboardingTheme.accent.withValues(alpha: 0.92)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const dashLength = 7.0;
    const gap = 7.0;
    const cycle = dashLength + gap;
    final phase = (progress * cycle * 8) % cycle;
    for (final metric in route.computeMetrics()) {
      var cursor = phase - cycle;
      while (cursor < metric.length) {
        final start = math.max(cursor, 0.0);
        final end = math.min(cursor + dashLength, metric.length);
        if (end > start) {
          canvas.drawPath(metric.extractPath(start, end), dashPaint);
        }
        cursor += cycle;
      }
    }

    // Expanding radar pulses centered on the moving cart.
    for (var i = 0; i < 3; i++) {
      final pulse = (progress * 3 + i / 3) % 1;
      final radius = radarRadius * 0.30 + pulse * radarRadius;
      final alpha = math.pow(1 - pulse, 2).toDouble();
      canvas.drawCircle(
        cartCenter,
        radius,
        Paint()..color = OnboardingTheme.accent.withValues(alpha: alpha * 0.10),
      );
      canvas.drawCircle(
        cartCenter,
        radius,
        Paint()
          ..color = OnboardingTheme.accent.withValues(alpha: alpha * 0.55)
          ..strokeWidth = 1.3
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MapMotionPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.cartCenter != cartCenter ||
        oldDelegate.homeCenter != homeCenter ||
        oldDelegate.route != route ||
        oldDelegate.radarRadius != radarRadius;
  }
}

class _MovingCartMarker extends StatelessWidget {
  const _MovingCartMarker();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Gerobak bakso keliling',
      child: Container(
        width: 46,
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: OnboardingTheme.warmBand,
          shape: BoxShape.circle,
          border: Border.all(color: OnboardingTheme.accent, width: 1.6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x36012D1D),
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            OnboardingRadarMap.cartAsset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const Icon(
              Icons.storefront_rounded,
              size: 24,
              color: OnboardingTheme.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeDestinationPin extends StatelessWidget {
  const _HomeDestinationPin({required this.pulse});

  final double pulse;

  @override
  Widget build(BuildContext context) {
    final ringScale = 0.95 + pulse * 0.35;
    final ringOpacity = (1 - pulse) * 0.55;

    return Semantics(
      label: 'Titik temu di dekat rumah',
      child: SizedBox(
        width: 32,
        height: 32,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: ringScale,
              child: Opacity(
                opacity: ringOpacity,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: OnboardingTheme.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: OnboardingTheme.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: OnboardingTheme.surfaceContainerLowest,
                  width: 2,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33012D1D),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.home_rounded,
                size: 15,
                color: OnboardingTheme.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RadarStatusChip extends StatelessWidget {
  const _RadarStatusChip({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final dotPulse = (math.sin(progress * math.pi * 2 * 4) + 1) / 2;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.65),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22012D1D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.scale(
            scale: 1 + dotPulse * 0.22,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: OnboardingTheme.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Radar aktif',
            style: OnboardingTheme.labelSmall(color: OnboardingTheme.primary)
                .copyWith(fontSize: 10.5, letterSpacing: 0.2, height: 1.1),
          ),
        ],
      ),
    );
  }
}

class _LiveDistancePill extends StatelessWidget {
  const _LiveDistancePill({required this.distanceMeters});

  final int distanceMeters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.72),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24012D1D),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.near_me_rounded,
            size: 12,
            color: OnboardingTheme.accent,
          ),
          const SizedBox(width: 5),
          Text(
            'Bakso Pak Budi',
            style: OnboardingTheme.labelSmall(color: OnboardingTheme.primary)
                .copyWith(fontSize: 10.5, letterSpacing: 0, height: 1.1),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: OnboardingTheme.accentContainer,
              borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
            ),
            child: Text(
              '$distanceMeters m',
              style: OnboardingTheme.monoSmall(
                color: OnboardingTheme.onAccentContainer,
              ).copyWith(fontSize: 10, height: 1.1),
            ),
          ),
        ],
      ),
    );
  }
}
