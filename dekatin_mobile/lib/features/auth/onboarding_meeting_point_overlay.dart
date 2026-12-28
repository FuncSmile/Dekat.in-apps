import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/onboarding_theme.dart';

/// One-shot closing animation for the final onboarding slide.
///
/// Layers a meeting-point pin, pulse rings, and a compact wait-request card
/// over the illustration. The sequence settles in a confirmed state within
/// ~2.4 seconds, so the final call-to-action remains the focal point.
class OnboardingMeetingPointOverlay extends StatefulWidget {
  const OnboardingMeetingPointOverlay({
    super.key,
    required this.frameWidth,
    required this.frameHeight,
    this.isActive = true,
  });

  /// Width of the illustration card (excluding the offset plaque sliver).
  final double frameWidth;

  /// Height of the illustration card (excluding overhang).
  final double frameHeight;

  /// Whether Slide 3 is currently the settled active slide.
  final bool isActive;

  @override
  State<OnboardingMeetingPointOverlay> createState() =>
      _OnboardingMeetingPointOverlayState();
}

class _OnboardingMeetingPointOverlayState
    extends State<OnboardingMeetingPointOverlay>
    with SingleTickerProviderStateMixin {
  static const _totalMs = 2400.0;

  late final AnimationController _controller;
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
      _controller.value = 1;
    } else if (widget.isActive) {
      _controller.forward();
    } else {
      // Gentle preview frame while the liquid curtain is revealing Slide 3.
      _controller.value = 0.42;
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingMeetingPointOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduceMotion) {
        _controller.value = 1;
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

  double _interval(double ms, double start, double end) {
    if (end <= start) return ms >= end ? 1 : 0;
    return ((ms - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final ms = _controller.value * _totalMs;

        final pinRaw = _interval(ms, 60, 540);
        final pinOpacity = _interval(ms, 60, 220);
        final pinCurve = Curves.elasticOut.transform(pinRaw);
        final pinCenterX = widget.frameWidth * 0.27;
        final pinTipY = widget.frameHeight * 0.335;
        final pinTop = pinTipY - 42;
        final pinBodyCenterY = pinTop + 16;

        final labelRaw = _interval(ms, 190, 580);
        final labelEase = Curves.easeOutCubic.transform(labelRaw);

        final cardRaw = _interval(ms, 340, 840);
        final cardEase = Curves.easeOutCubic.transform(cardRaw);
        final timerRaw = _interval(ms, 620, 980);
        final timerEase = Curves.easeOutCubic.transform(timerRaw);
        final noteOut = _interval(ms, 1260, 1580);
        final confirmRaw = _interval(ms, 1360, 1840);
        final confirmEase = Curves.easeOutCubic.transform(confirmRaw);

        final cardWidth = math.min(216.0, widget.frameWidth * 0.76);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Expanding pulse rings around the pin body.
            if (ms >= 80 && ms <= 1180)
              for (var i = 0; i < 2; i++)
                Builder(
                  builder: (context) {
                    final shifted = ms - 80 + i * 230;
                    final pulse = ((shifted % 460) / 460).clamp(0.0, 1.0);
                    final diameter = 32 + pulse * 44;
                    final opacity = (1 - pulse) * 0.5;
                    return Positioned(
                      left: pinCenterX - diameter / 2,
                      top: pinBodyCenterY - diameter / 2,
                      child: Opacity(
                        opacity: opacity,
                        child: Container(
                          width: diameter,
                          height: diameter,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: OnboardingTheme.accent,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

            // Drop-in meeting point pin.
            Positioned(
              left: pinCenterX - 17,
              top: pinTop,
              child: Opacity(
                opacity: pinOpacity,
                child: Transform.translate(
                  offset: Offset(0, -20 * (1 - pinCurve)),
                  child: const _MeetingPointPin(),
                ),
              ),
            ),

            // Small "Titik temu" label next to the pin.
            Positioned(
              left: pinCenterX + 21,
              top: pinBodyCenterY - 11,
              child: Opacity(
                opacity: labelEase,
                child: Transform.translate(
                  offset: Offset(-6 * (1 - labelEase), 0),
                  child: const _MeetingPointLabel(),
                ),
              ),
            ),

            // Wait-request card with confirmed state.
            Positioned(
              left: 12,
              bottom: 0,
              width: cardWidth,
              child: Opacity(
                opacity: cardEase,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - cardEase)),
                  child: _WaitRequestCard(
                    timerProgress: timerEase,
                    noteOpacity: (1 - noteOut).clamp(0.0, 1.0),
                    confirmProgress: confirmEase,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MeetingPointPin extends StatelessWidget {
  const _MeetingPointPin();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Titik temu di dekat rumah',
      child: SizedBox(
        width: 34,
        height: 42,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            const CustomPaint(
              size: Size(34, 42),
              painter: _MeetingPinPainter(),
            ),
            Positioned(
              top: 8,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  color: OnboardingTheme.surfaceContainerLowest,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.home_rounded,
                  size: 11,
                  color: OnboardingTheme.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeetingPinPainter extends CustomPainter {
  const _MeetingPinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, 16);
    const radius = 14.0;

    final path = Path()
      ..moveTo(w / 2, h - 1)
      ..cubicTo(
        w / 2 - 7,
        h - 12,
        center.dx - radius,
        center.dy + 8,
        center.dx - radius,
        center.dy,
      )
      ..arcToPoint(
        Offset(center.dx + radius, center.dy),
        radius: const Radius.circular(radius),
        clockwise: true,
      )
      ..cubicTo(
        center.dx + radius,
        center.dy + 8,
        w / 2 + 7,
        h - 12,
        w / 2,
        h - 1,
      )
      ..close();

    canvas.drawShadow(path, const Color(0x55012D1D), 6, true);
    canvas.drawPath(path, Paint()..color = OnboardingTheme.accent);
    canvas.drawPath(
      path,
      Paint()
        ..color = OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _MeetingPinPainter oldDelegate) => false;
}

class _MeetingPointLabel extends StatelessWidget {
  const _MeetingPointLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
        border: Border.all(
          color: OnboardingTheme.accent.withValues(alpha: 0.40),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26012D1D),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        'Titik temu',
        style: OnboardingTheme.labelSmall(color: OnboardingTheme.primary)
            .copyWith(fontSize: 9.5, letterSpacing: 0.2, height: 1.1),
      ),
    );
  }
}

class _WaitRequestCard extends StatelessWidget {
  const _WaitRequestCard({
    required this.timerProgress,
    required this.noteOpacity,
    required this.confirmProgress,
  });

  final double timerProgress;
  final double noteOpacity;
  final double confirmProgress;

  @override
  Widget build(BuildContext context) {
    final borderColor = Color.lerp(
      OnboardingTheme.outlineVariant.withValues(alpha: 0.55),
      OnboardingTheme.accent.withValues(alpha: 0.55),
      confirmProgress,
    )!;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: OnboardingTheme.surfaceContainerLowest.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusLg),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x38012D1D),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 19,
                height: 19,
                decoration: const BoxDecoration(
                  color: OnboardingTheme.accentContainer,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.notifications_active_rounded,
                  size: 11,
                  color: OnboardingTheme.accent,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Permintaan tunggu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OnboardingTheme.labelSmall(
                    color: OnboardingTheme.primary,
                  ).copyWith(fontSize: 10.5, letterSpacing: 0, height: 1.15),
                ),
              ),
              const SizedBox(width: 5),
              Opacity(
                opacity: timerProgress,
                child: Transform.scale(
                  scale: 0.86 + 0.14 * timerProgress,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: OnboardingTheme.accentContainer,
                      borderRadius: BorderRadius.circular(
                        OnboardingTheme.radiusFull,
                      ),
                    ),
                    child: Text(
                      '10 mnt',
                      style: OnboardingTheme.monoSmall(
                        color: OnboardingTheme.onAccentContainer,
                      ).copyWith(fontSize: 9.5, height: 1.1),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 17,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Opacity(
                  opacity: noteOpacity,
                  child: Text(
                    'Tunggu di gerbang ya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OnboardingTheme.bodySmall(
                      color: OnboardingTheme.onSurfaceVariant,
                    ).copyWith(fontSize: 11, height: 1.2),
                  ),
                ),
                Opacity(
                  opacity: confirmProgress,
                  child: Transform.translate(
                    offset: Offset(0, (1 - confirmProgress) * 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: 0.6 + 0.4 * confirmProgress,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: const BoxDecoration(
                              color: OnboardingTheme.primary,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: OnboardingTheme.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Pedagang bersedia menunggu',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                OnboardingTheme.labelSmall(
                                  color: OnboardingTheme.primary,
                                ).copyWith(
                                  fontSize: 11,
                                  letterSpacing: 0,
                                  height: 1.2,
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
        ],
      ),
    );
  }
}
