import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/onboarding_theme.dart';

class _LiveVendorSample {
  const _LiveVendorSample({
    required this.name,
    required this.category,
    required this.distance,
    required this.schedule,
    required this.color,
    required this.icon,
    required this.startPos,
    required this.targetPos,
  });

  final String name;
  final String category;
  final String distance;
  final String schedule;
  final Color color;
  final IconData icon;
  final Offset startPos;
  final Offset targetPos;
}

const _vendors = <_LiveVendorSample>[
  _LiveVendorSample(
    name: 'Sayur Bu Siti',
    category: 'Sayuran',
    distance: '85 m',
    schedule: '07:00 – 10:30',
    color: Color(0xFF1F6E43),
    icon: Icons.eco_rounded,
    startPos: Offset(0.24, 0.24),
    targetPos: Offset(0.36, 0.34),
  ),
  _LiveVendorSample(
    name: 'Bakso Mas Eko',
    category: 'Makanan',
    distance: '160 m',
    schedule: '11:00 – 17:00',
    color: Color(0xFFC2512D),
    icon: Icons.ramen_dining_rounded,
    startPos: Offset(0.84, 0.26),
    targetPos: Offset(0.71, 0.32),
  ),
  _LiveVendorSample(
    name: 'Roti Hangat',
    category: 'Jajanan',
    distance: '240 m',
    schedule: '15:30 – 19:00',
    color: Color(0xFFB45309),
    icon: Icons.bakery_dining_rounded,
    startPos: Offset(0.82, 0.62),
    targetPos: Offset(0.68, 0.56),
  ),
];

/// Interactive live-GPS neighborhood map showcase for onboarding Slide 2.
///
/// Uses a strictly finite one-shot entrance choreography so widget tests using
/// `pumpAndSettle()` always complete cleanly while still feeling alive and
/// responsive to user taps on individual vendor markers.
class OnboardingLiveMapShowcase extends StatefulWidget {
  const OnboardingLiveMapShowcase({
    super.key,
    this.isActive = true,
    this.semanticLabel,
  });

  final bool isActive;
  final String? semanticLabel;

  @override
  State<OnboardingLiveMapShowcase> createState() =>
      _OnboardingLiveMapShowcaseState();
}

class _OnboardingLiveMapShowcaseState extends State<OnboardingLiveMapShowcase>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _selectedIndex = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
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
      _controller.value = 1.0;
    } else if (widget.isActive) {
      _controller.forward();
    } else {
      _controller.value = 0.72;
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingLiveMapShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _interval(double t, double start, double end) {
    final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _vendors[_selectedIndex];

    return Semantics(
      label:
          widget.semanticLabel ??
          'Peta interaktif posisi GPS pedagang keliling secara langsung',
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final userCenter = Offset(width * 0.48, height * 0.46);
            final innerRingRadius = math.min(width, height) * 0.23;
            final outerRingRadius = math.min(width, height) * 0.41;

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final mapReveal = _interval(t, 0.0, 0.45);
                final markerGlide = _interval(t, 0.08, 0.68);
                final cardReveal = _interval(t, 0.26, 0.76);
                final pulseWave = _interval(t, 0.12, 0.92);

                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _LiveMapCanvasPainter(
                          userCenter: userCenter,
                          innerRadius: innerRingRadius,
                          outerRadius: outerRingRadius,
                          ringReveal: mapReveal,
                          pulseWave: pulseWave,
                        ),
                      ),
                    ),

                    // Distance ring labels in JetBrainsMono.
                    Positioned(
                      left: userCenter.dx + innerRingRadius * 0.62,
                      top: userCenter.dy - innerRingRadius * 0.78,
                      child: Opacity(
                        opacity: mapReveal,
                        child: const _DistanceTag(label: '100 m'),
                      ),
                    ),
                    Positioned(
                      left: userCenter.dx - outerRingRadius * 0.92,
                      top: userCenter.dy - outerRingRadius * 0.46,
                      child: Opacity(
                        opacity: mapReveal,
                        child: const _DistanceTag(label: '250 m'),
                      ),
                    ),

                    // User center GPS dot.
                    Positioned(
                      left: userCenter.dx - 16,
                      top: userCenter.dy - 16,
                      child: _UserLocationDot(pulse: pulseWave),
                    ),

                    // Interactive vendor markers gliding smoothly into place.
                    for (var i = 0; i < _vendors.length; i++)
                      Builder(
                        builder: (context) {
                          final vendor = _vendors[i];
                          final delay = i * 0.08;
                          final move = _interval(t, 0.06 + delay, 0.64 + delay);
                          final pos = Offset.lerp(
                            vendor.startPos,
                            vendor.targetPos,
                            move,
                          )!;
                          final left = pos.dx * width - 22;
                          final top = pos.dy * height - 22;
                          final isSelected = i == _selectedIndex;

                          return Positioned(
                            left: left,
                            top: top,
                            child: Opacity(
                              opacity: math.min(1.0, markerGlide * 1.4),
                              child: Transform.scale(
                                scale: 0.72 + 0.28 * move,
                                child: _VendorPinMarker(
                                  vendor: vendor,
                                  selected: isSelected,
                                  onTap: () {
                                    if (_selectedIndex == i) return;
                                    setState(() => _selectedIndex = i);
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                    // Top-left live GPS status chip.
                    const Positioned(
                      left: 10,
                      top: 10,
                      child: _LiveGpsChip(),
                    ),

                    // Bottom floating telemetry card.
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: Opacity(
                        opacity: cardReveal,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - cardReveal)),
                          child: _TelemetryCard(vendor: selected),
                        ),
                      ),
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

class _LiveMapCanvasPainter extends CustomPainter {
  const _LiveMapCanvasPainter({
    required this.userCenter,
    required this.innerRadius,
    required this.outerRadius,
    required this.ringReveal,
    required this.pulseWave,
  });

  final Offset userCenter;
  final double innerRadius;
  final double outerRadius;
  final double ringReveal;
  final double pulseWave;

  static const _ground = Color(0xFFEEE8DA);
  static const _road = Color(0xFFFBF9F2);
  static const _park = Color(0xFFD5E7DB);
  static const _blockSoft = Color(0xFFE7E2D4);
  static const _blockWarm = Color(0xFFF5E6DD);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    canvas.drawRect(Offset.zero & size, Paint()..color = _ground);

    final radius = Radius.circular(math.min(w, h) * 0.05);
    final border = Paint()
      ..color = OnboardingTheme.outlineVariant.withValues(alpha: 0.42)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    void block(double l, double t, double r, double b, Color color) {
      final rect = Rect.fromLTRB(l * w, t * h, r * w, b * h);
      final rr = RRect.fromRectAndRadius(rect, radius);
      canvas.drawRRect(rr, Paint()..color = color);
      canvas.drawRRect(rr, border);
    }

    // Neighborhood blocks & green park.
    block(0.03, 0.06, 0.28, 0.30, _park);
    block(0.35, 0.06, 0.62, 0.28, _blockSoft);
    block(0.70, 0.06, 0.97, 0.30, _blockWarm);
    block(0.03, 0.38, 0.26, 0.64, _blockSoft);
    block(0.34, 0.36, 0.61, 0.62, _park.withValues(alpha: 0.55));
    block(0.69, 0.38, 0.97, 0.64, _blockSoft);
    block(0.03, 0.72, 0.32, 0.95, _blockWarm);
    block(0.40, 0.70, 0.68, 0.95, _blockSoft);
    block(0.75, 0.72, 0.97, 0.95, _park);

    // Main avenues.
    final roadPaint = Paint()
      ..color = _road
      ..strokeWidth = math.max(9.0, h * 0.045)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, h * 0.34), Offset(w, h * 0.34), roadPaint);
    canvas.drawLine(Offset(0, h * 0.67), Offset(w, h * 0.67), roadPaint);
    canvas.drawLine(Offset(w * 0.31, 0), Offset(w * 0.31, h), roadPaint);
    canvas.drawLine(Offset(w * 0.65, 0), Offset(w * 0.65, h), roadPaint);

    // Subtle park tree dots in top-left park.
    final treePaint = Paint()
      ..color = OnboardingTheme.primary.withValues(alpha: 0.20);
    for (final offset in const [
      Offset(0.09, 0.14),
      Offset(0.16, 0.21),
      Offset(0.22, 0.13),
    ]) {
      canvas.drawCircle(
        Offset(w * offset.dx, h * offset.dy),
        math.min(w, h) * 0.028,
        treePaint,
      );
    }

    // Concentric dashed GPS distance rings.
    final ringPaint = Paint()
      ..color = OnboardingTheme.primary.withValues(alpha: 0.30 * ringReveal)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    _drawDashedCircle(canvas, userCenter, innerRadius, ringPaint, 5, 5);
    _drawDashedCircle(
      canvas,
      userCenter,
      outerRadius,
      Paint()
        ..color = OnboardingTheme.primary.withValues(alpha: 0.19 * ringReveal)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
      6,
      6,
    );

    // One-shot expanding GPS radar ping around user center.
    final pingR = 12 + pulseWave * innerRadius;
    final pingAlpha = (1 - pulseWave) * 0.30;
    canvas.drawCircle(
      userCenter,
      pingR,
      Paint()
        ..color = OnboardingTheme.liveSuccess.withValues(alpha: pingAlpha * 0.35),
    );
    canvas.drawCircle(
      userCenter,
      pingR,
      Paint()
        ..color = OnboardingTheme.liveSuccess.withValues(alpha: pingAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
  }

  void _drawDashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
    double dashArc,
    double gapArc,
  ) {
    if (radius <= 0) return;
    final circumference = 2 * math.pi * radius;
    final step = dashArc + gapArc;
    final count = (circumference / step).floor();
    if (count <= 0) return;
    final angleStep = (2 * math.pi) / count;
    final sweep = angleStep * (dashArc / step);
    final rect = Rect.fromCircle(center: center, radius: radius);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * angleStep, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LiveMapCanvasPainter oldDelegate) {
    return oldDelegate.userCenter != userCenter ||
        oldDelegate.innerRadius != innerRadius ||
        oldDelegate.outerRadius != outerRadius ||
        oldDelegate.ringReveal != ringReveal ||
        oldDelegate.pulseWave != pulseWave;
  }
}

class _DistanceTag extends StatelessWidget {
  const _DistanceTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Text(
        label,
        style: OnboardingTheme.monoSmall(color: OnboardingTheme.primary)
            .copyWith(fontSize: 9.5, height: 1.1),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot({required this.pulse});

  final double pulse;

  @override
  Widget build(BuildContext context) {
    final haloScale = 0.85 + 0.35 * (1 - pulse);
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: haloScale,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: OnboardingTheme.liveSuccess.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: OnboardingTheme.primary,
              shape: BoxShape.circle,
              border: Border.all(
                color: OnboardingTheme.surfaceContainerLowest,
                width: 2.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33012D1D),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorPinMarker extends StatelessWidget {
  const _VendorPinMarker({
    required this.vendor,
    required this.selected,
    required this.onTap,
  });

  final _LiveVendorSample vendor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${vendor.name}, ${vendor.distance}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: selected ? 42 : 0,
                height: selected ? 42 : 0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: vendor.color.withValues(alpha: selected ? 0.18 : 0),
                  border: Border.all(
                    color: vendor.color.withValues(alpha: selected ? 0.55 : 0),
                    width: 1.5,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: selected ? 34 : 30,
                height: selected ? 34 : 30,
                decoration: BoxDecoration(
                  color: selected
                      ? vendor.color
                      : OnboardingTheme.surfaceContainerLowest,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? OnboardingTheme.surfaceContainerLowest
                        : vendor.color,
                    width: 2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2B012D1D),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  vendor.icon,
                  size: selected ? 17 : 15,
                  color: selected ? Colors.white : vendor.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveGpsChip extends StatelessWidget {
  const _LiveGpsChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.65),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A012D1D),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: OnboardingTheme.liveSuccess,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'GPS Aktif · 3 pedagang',
            style: OnboardingTheme.labelSmall(color: OnboardingTheme.primary)
                .copyWith(fontSize: 10, letterSpacing: 0.1, height: 1.1),
          ),
        ],
      ),
    );
  }
}

class _TelemetryCard extends StatelessWidget {
  const _TelemetryCard({required this.vendor});

  final _LiveVendorSample vendor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusLg - 2),
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.72),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26012D1D),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Row(
          key: ValueKey(vendor.name),
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: vendor.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(vendor.icon, size: 18, color: vendor.color),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          vendor.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OnboardingTheme.labelMedium(
                            color: OnboardingTheme.primary,
                          ).copyWith(fontSize: 12.5, letterSpacing: 0),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: OnboardingTheme.liveSuccessContainer,
                          borderRadius: BorderRadius.circular(
                            OnboardingTheme.radiusFull,
                          ),
                        ),
                        child: Text(
                          vendor.distance,
                          style: OnboardingTheme.monoSmall(
                            color: OnboardingTheme.liveSuccess,
                          ).copyWith(fontSize: 9.5, height: 1.1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${vendor.category} · ${vendor.schedule}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OnboardingTheme.bodySmall(
                      color: OnboardingTheme.onSurfaceVariant,
                    ).copyWith(fontSize: 10.5, height: 1.15),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Baru saja',
              style: OnboardingTheme.labelSmall(
                color: OnboardingTheme.liveSuccess,
              ).copyWith(fontSize: 9.5, letterSpacing: 0),
            ),
          ],
        ),
      ),
    );
  }
}
