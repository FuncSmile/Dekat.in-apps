import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';

/// Placeholder animated brand mark for Dekat.in ("Titik Dekat").
///
/// The mark is intentionally code-drawn so it stays crisp on every screen
/// density and can be replaced by the final designer logo later without
/// touching call sites.
class BrandMark extends StatefulWidget {
  const BrandMark({
    super.key,
    this.markSize = 40,
    this.fontSize = 26,
    this.light = false,
    this.stacked = false,
    this.animate = true,
    this.showWordmark = true,
  });

  /// Height/width of the beacon symbol.
  final double markSize;

  /// Font size of the `dekat.in` wordmark.
  final double fontSize;

  /// Use the reversed (light) variant on dark/teal backgrounds.
  final bool light;

  /// Stack the symbol above the wordmark instead of beside it.
  final bool stacked;

  /// Play the one-shot intro animation when mounted.
  final bool animate;

  /// Hide the wordmark to render only the beacon symbol.
  final bool showWordmark;

  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );
    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant BrandMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !oldWidget.animate) {
      _controller.forward(from: 0);
    } else if (!widget.animate && oldWidget.animate) {
      _controller.value = 1;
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
      label: 'Dekat.in',
      container: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final arcs = Curves.easeOutCubic.transform(
              const Interval(0, 0.62).transform(t),
            );
            final dot = Curves.elasticOut.transform(
              const Interval(0.18, 0.72).transform(t),
            );
            final word = Curves.easeOutCubic.transform(
              const Interval(0.42, 1).transform(t),
            );

            final mark = CustomPaint(
              size: Size.square(widget.markSize),
              painter: _BeaconPainter(
                arcsProgress: arcs,
                dotProgress: dot,
                light: widget.light,
              ),
            );

            if (!widget.showWordmark) {
              return mark;
            }

            final wordmark = Opacity(
              opacity: word,
              child: Transform.translate(
                offset: Offset(0, (1 - word) * 6),
                child: _Wordmark(
                  fontSize: widget.fontSize,
                  light: widget.light,
                ),
              ),
            );

            if (widget.stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  mark,
                  SizedBox(height: widget.markSize * 0.16),
                  wordmark,
                ],
              );
            }

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                mark,
                SizedBox(width: widget.markSize * 0.24),
                wordmark,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.fontSize, required this.light});

  final double fontSize;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final baseColor = light ? Colors.white : AppTheme.primary;
    final accent = light ? const Color(0xFFFF9A5C) : AppTheme.accent;

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'dekat',
            style: TextStyle(color: baseColor),
          ),
          TextSpan(
            text: '.',
            style: TextStyle(color: accent),
          ),
          TextSpan(
            text: 'in',
            style: TextStyle(color: baseColor),
          ),
        ],
      ),
      style: TextStyle(
        fontFamily: AppTheme.displayFontFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.0,
      ),
    );
  }
}

class _BeaconPainter extends CustomPainter {
  const _BeaconPainter({
    required this.arcsProgress,
    required this.dotProgress,
    required this.light,
  });

  final double arcsProgress;
  final double dotProgress;
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    final ink = light ? Colors.white : AppTheme.primary;
    final accent = light ? const Color(0xFFFF9A5C) : AppTheme.accent;

    // Soft halo behind the beacon.
    final haloPaint = Paint()
      ..color = ink.withValues(alpha: light ? 0.14 : 0.07)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.92, haloPaint);

    final arcPaint = Paint()
      ..color = ink.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, size.shortestSide * 0.065)
      ..strokeCap = StrokeCap.round;

    // Outer arc: an open radar ring.
    final outerSweep = math.pi * 1.12 * arcsProgress;
    if (outerSweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.88),
        -math.pi * 0.78,
        outerSweep,
        false,
        arcPaint,
      );
    }

    // Inner arc: opposite side, shorter.
    final innerSweep = math.pi * 0.78 * arcsProgress;
    if (innerSweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.58),
        math.pi * 0.22,
        innerSweep,
        false,
        arcPaint..color = ink.withValues(alpha: 0.55),
      );
    }

    // Location beacon dot.
    final dotRadius = radius * 0.24 * dotProgress.clamp(0.0, 1.25);
    if (dotRadius > 0) {
      canvas.drawCircle(center, dotRadius, Paint()..color = accent);
      canvas.drawCircle(
        center,
        dotRadius * 0.42,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BeaconPainter oldDelegate) {
    return oldDelegate.arcsProgress != arcsProgress ||
        oldDelegate.dotProgress != dotProgress ||
        oldDelegate.light != light;
  }
}
