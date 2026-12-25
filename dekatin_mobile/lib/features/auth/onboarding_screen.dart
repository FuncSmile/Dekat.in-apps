import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.imageAsset,
    required this.imageAlt,
    required this.badge,
    required this.title,
    required this.body,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.cardBackground,
    required this.cardBorder,
    required this.titleColor,
    required this.bodyColor,
    required this.background,
    required this.waveColor,
    required this.dark,
  });

  final String imageAsset;
  final String imageAlt;
  final String badge;
  final String title;
  final String body;
  final Color badgeBackground;
  final Color badgeForeground;
  final Color cardBackground;
  final Color cardBorder;
  final Color titleColor;
  final Color bodyColor;
  final Color background;
  final Color waveColor;
  final bool dark;
}

const _slides = [
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_village_carts.jpg',
    imageAlt:
        'Ilustrasi suasana perumahan dengan pedagang bakso dan sayur keliling',
    badge: 'RADAR KELILING',
    title: 'Temukan pedagang di sekitar Anda.',
    body: 'Ketahui keberadaan tukang sayur, bakso, tahu bulat, hingga roti hangat yang sedang melintas di sekitar rumah.',
    badgeBackground: AppTheme.secondaryContainer,
    badgeForeground: AppTheme.onSecondaryContainer,
    cardBackground: AppTheme.warmBand,
    cardBorder: AppTheme.outlineVariant,
    titleColor: AppTheme.primary,
    bodyColor: AppTheme.onSurfaceVariant,
    background: AppTheme.surface,
    waveColor: AppTheme.warmBand,
    dark: false,
  ),
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_live_map.jpg',
    imageAlt: 'Ilustrasi peta radar lokasi pedagang keliling secara langsung',
    badge: 'POSISI REAL-TIME',
    title: 'Lihat lokasi pedagang langsung di peta.',
    body: 'Pantau posisi GPS terbaru pedagang aktif, lengkap dengan jarak meter, kategori dagangan, dan jadwal kelilingnya.',
    badgeBackground: AppTheme.accentContainer,
    badgeForeground: AppTheme.onAccentContainer,
    cardBackground: AppTheme.surfaceContainerLowest,
    cardBorder: AppTheme.outlineVariant,
    titleColor: AppTheme.primary,
    bodyColor: AppTheme.onSurfaceVariant,
    background: AppTheme.warmBand,
    waveColor: AppTheme.primary,
    dark: false,
  ),
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_wait_here.jpg',
    imageAlt: 'Ilustrasi pembeli melambaikan tangan meminta pedagang menunggu di depan pagar',
    badge: 'TUNGGU DI SINI',
    title: 'Minta pedagang tunggu di titik temu.',
    body: 'Kirim permintaan menunggu beserta catatan singkat agar pedagang favorit tidak keburu lewat sebelum Anda keluar rumah.',
    badgeBackground: AppTheme.accent,
    badgeForeground: AppTheme.onAccent,
    cardBackground: AppTheme.primaryContainer,
    cardBorder: AppTheme.primaryContainer,
    titleColor: AppTheme.onPrimary,
    bodyColor: AppTheme.onPrimaryContainer,
    background: AppTheme.primary,
    waveColor: AppTheme.warmBand,
    dark: true,
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with TickerProviderStateMixin {
  static const _contentDuration = Duration(milliseconds: 650);

  late final AnimationController _transitionController;
  late final AnimationController _contentController;
  late final AnimationController _ambientController;

  int _current = 0;
  bool _isDragging = false;
  bool _isAnimatingPage = false;
  double _dragDx = 0;
  double _dragProgress = 0;
  int _dragDirection = 0;
  double _dragYFraction = 0.5;

  double _animFrom = 0;
  double _animTo = 0;
  int _animDirection = 0;
  int _animTarget = 0;

  bool _enterFromRight = false;
  bool _ambientStarted = false;

  @override
  void initState() {
    super.initState();
    _transitionController =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 420),
          )
          ..addListener(_onTransitionTick)
          ..addStatusListener(_onTransitionStatus);
    _contentController = AnimationController(
      vsync: this,
      duration: _contentDuration,
    )..forward();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ambientStarted) return;
    _ambientStarted = true;
    for (final slide in _slides) {
      precacheImage(AssetImage(slide.imageAsset), context, onError: (_, _) {});
    }
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _contentController.value = 1;
      _ambientController.value = 1;
    } else {
      _ambientController.forward();
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _contentController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  Future<void> _finish() async {
    await ref.read(authProvider.notifier).completeOnboarding();
    if (mounted) {
      context.go('/login');
    }
  }

  void _advanceWithCue() {
    if (_isAnimatingPage || _current >= _slides.length - 1) return;
    _dragDirection = 1;
    _dragYFraction = 0.5;
    _dragProgress = 0;
    _animateTransition(to: 1, target: _current + 1);
  }

  void _handleDragStart(DragStartDetails details, Size stageSize) {
    if (_isAnimatingPage) return;
    _transitionController.stop();
    _isDragging = true;
    _dragDx = 0;
    _dragDirection = 0;
    _dragProgress = 0;
    _dragYFraction = (details.localPosition.dy / stageSize.height).clamp(
      0.0,
      1.0,
    );
    setState(() {});
  }

  void _handleDragUpdate(DragUpdateDetails details, Size stageSize) {
    if (!_isDragging || _isAnimatingPage) return;
    _dragDx += details.primaryDelta ?? 0;
    _dragYFraction = (details.localPosition.dy / stageSize.height).clamp(
      0.0,
      1.0,
    );

    var direction = 0;
    if (_dragDx < -6 && _current < _slides.length - 1) {
      direction = 1;
    } else if (_dragDx > 6 && _current > 0) {
      direction = -1;
    }

    final progress = direction == 0
        ? 0.0
        : (_dragDx.abs() / (stageSize.width * 0.72)).clamp(0.0, 1.0);

    setState(() {
      _dragDirection = direction;
      _dragProgress = progress;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;

    if (_dragDirection == 0 || _dragProgress == 0) {
      setState(() {
        _dragDirection = 0;
        _dragProgress = 0;
      });
      return;
    }

    final target = _dragDirection == 1 ? _current + 1 : _current - 1;
    if (_dragProgress > 0.22) {
      _animateTransition(to: 1, target: target);
    } else {
      _animateTransition(to: 0, target: _current);
    }
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    if (_dragProgress > 0) {
      _animateTransition(to: 0, target: _current);
    } else {
      setState(() {
        _dragDirection = 0;
        _dragProgress = 0;
      });
    }
  }

  void _animateTransition({required double to, required int target}) {
    if (_isAnimatingPage) return;
    _animDirection = _dragDirection;
    _animTarget = target;
    _animFrom = _dragProgress;
    _animTo = to;

    if (_reduceMotion) {
      if (to == 1) {
        _completePageChange(target);
      } else {
        setState(() {
          _dragProgress = 0;
          _dragDirection = 0;
        });
      }
      return;
    }

    _isAnimatingPage = true;
    _transitionController.duration = Duration(
      milliseconds: to == 1 ? 420 : 280,
    );
    _transitionController.forward(from: 0);
  }

  void _onTransitionTick() {
    final eased = Curves.easeOutCubic.transform(_transitionController.value);
    final value = _animFrom + (_animTo - _animFrom) * eased;
    setState(() => _dragProgress = value);
  }

  void _onTransitionStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _isAnimatingPage = false;
    if (_animTo == 1) {
      _completePageChange(_animTarget);
    } else {
      setState(() {
        _dragProgress = 0;
        _dragDirection = 0;
      });
    }
  }

  void _completePageChange(int target) {
    setState(() {
      _current = target;
      _dragProgress = 0;
      _dragDirection = 0;
      _enterFromRight = _animDirection == 1;
    });
    if (_reduceMotion) {
      _contentController.value = 1;
    } else {
      _contentController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _slides[_current];

    return Scaffold(
      backgroundColor: active.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: active.dark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: AppTheme.primary,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: active.background,
              ),
        child: ColoredBox(
          color: active.background,
          child: LayoutBuilder(
            builder: (context, outerConstraints) {
              final stageWidth = outerConstraints.maxWidth.clamp(0.0, 390.0);
              final stageHeight = outerConstraints.maxHeight;

              return Center(
                child: SizedBox(
                  width: stageWidth,
                  height: stageHeight,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: (details) => _handleDragStart(
                      details,
                      Size(stageWidth, stageHeight),
                    ),
                    onHorizontalDragUpdate: (details) => _handleDragUpdate(
                      details,
                      Size(stageWidth, stageHeight),
                    ),
                    onHorizontalDragEnd: _handleDragEnd,
                    onHorizontalDragCancel: _handleDragCancel,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildLiquidWave(active),
                        SafeArea(
                          child: Column(
                            children: [
                              _OnboardingHeader(
                                dark: active.dark,
                                onSkip: _finish,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppTheme.pageMargin,
                                    AppTheme.gutterLg,
                                    AppTheme.pageMargin + 40,
                                    AppTheme.gutterLg,
                                  ),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final slideShift = _dragDirection == 1
                                          ? -_dragProgress * 28
                                          : _dragDirection == -1
                                          ? _dragProgress * 28
                                          : 0.0;
                                      final slideOpacity =
                                          1 - _dragProgress * 0.65;

                                      return SingleChildScrollView(
                                        physics: const ClampingScrollPhysics(),
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minHeight: constraints.maxHeight,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Opacity(
                                                opacity: slideOpacity.clamp(
                                                  0.0,
                                                  1.0,
                                                ),
                                                child: Transform.translate(
                                                  offset: Offset(slideShift, 0),
                                                  child: _SlideContent(
                                                    key: ValueKey(_current),
                                                    slide: active,
                                                    animation:
                                                        _contentController,
                                                    enterFromRight:
                                                        _enterFromRight,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              _OnboardingFooter(
                                index: _current,
                                total: _slides.length,
                                dark: active.dark,
                                ambient: _ambientController,
                                onStart: _finish,
                              ),
                            ],
                          ),
                        ),
                        if (!active.dark)
                          Positioned(
                            top: 0,
                            bottom: 0,
                            right: 8,
                            child: Center(
                              child: _SwipeCue(
                                ambient: _ambientController,
                                onTap: _advanceWithCue,
                              ),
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

  Widget _buildLiquidWave(_OnboardingSlide active) {
    final hideAtRest =
        active.dark && _dragProgress <= 0.0001 && _dragDirection == 0;
    if (hideAtRest) return const SizedBox.shrink();

    Color fillColor = active.waveColor;
    if (_dragDirection == 1 && _current < _slides.length - 1) {
      fillColor = _slides[_current + 1].background;
    } else if (_dragDirection == -1 && _current > 0) {
      fillColor = _slides[_current - 1].background;
    }

    return AnimatedBuilder(
      animation: _ambientController,
      builder: (context, _) {
        final ambientT = _ambientController.value;
        final breathe =
            16 + math.sin(ambientT * math.pi * 4) * 3.5 * (1 - ambientT);
        return CustomPaint(
          painter: _LiquidWavePainter(
            progress: _dragProgress,
            direction: _dragDirection == 0 ? 1 : _dragDirection,
            centerYFraction: _dragDirection == 0 ? 0.5 : _dragYFraction,
            fillColor: fillColor,
            breathe: breathe,
          ),
        );
      },
    );
  }
}

class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({required this.dark, required this.onSkip});

  final bool dark;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? AppTheme.onPrimary : AppTheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pageMargin,
        AppTheme.gutterXl,
        AppTheme.pageMargin + 40,
        AppTheme.gutterMd,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: dark ? AppTheme.onPrimary : AppTheme.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.radar_rounded,
              size: 20,
              color: dark ? AppTheme.primary : AppTheme.onPrimary,
            ),
          ),
          const SizedBox(width: AppTheme.gutterSm),
          Text('Dekat.in', style: AppTheme.headlineMedium(color: ink)),
          const Spacer(),
          TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              foregroundColor: ink,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.gutterMd,
                vertical: AppTheme.gutterXs,
              ),
              shape: const StadiumBorder(),
              textStyle: AppTheme.labelLarge(color: ink),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: const Text('Lewati'),
          ),
        ],
      ),
    );
  }
}

class _SlideContent extends StatelessWidget {
  const _SlideContent({
    super.key,
    required this.slide,
    required this.animation,
    required this.enterFromRight,
  });

  final _OnboardingSlide slide;
  final Animation<double> animation;
  final bool enterFromRight;

  static const _totalMs = 650.0;

  double _entrance(double t, int delayMs, int durationMs) {
    final start = delayMs / _totalMs;
    final end = (delayMs + durationMs) / _totalMs;
    final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final cardP = _entrance(t, 40, 460);
        final badgeP = _entrance(t, 90, 460);
        final titleP = _entrance(t, 130, 460);
        final bodyP = _entrance(t, 170, 460);
        final fromX = enterFromRight ? 18.0 : -18.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: cardP,
              child: Transform.translate(
                offset: Offset(fromX * (1 - cardP), 0),
                child: _SlideImageCard(slide: slide),
              ),
            ),
            const SizedBox(height: AppTheme.gutterXl),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Opacity(
                  opacity: badgeP,
                  child: Transform.translate(
                    offset: Offset(fromX * 0.6 * (1 - badgeP), 0),
                    child: _SlideBadge(slide: slide),
                  ),
                ),
                const SizedBox(height: AppTheme.gutterMd),
                Opacity(
                  opacity: titleP,
                  child: Transform.translate(
                    offset: Offset(fromX * (1 - titleP), 0),
                    child: Text(
                      slide.title,
                      textAlign: TextAlign.start,
                      style: AppTheme.displayLargeMobile(
                        color: slide.titleColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.gutterMd),
                Opacity(
                  opacity: bodyP,
                  child: Transform.translate(
                    offset: Offset(fromX * (1 - bodyP), 0),
                    child: Text(
                      slide.body,
                      textAlign: TextAlign.start,
                      style: AppTheme.bodyLarge(color: slide.bodyColor),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _SlideImageCard extends StatelessWidget {
  const _SlideImageCard({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: slide.cardBackground,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        border: Border.all(color: slide.cardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 240,
        width: double.infinity,
        child: Image.asset(
          slide.imageAsset,
          fit: BoxFit.cover,
          semanticLabel: slide.imageAlt,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _SlideBadge extends StatelessWidget {
  const _SlideBadge({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.gutterMd,
        vertical: AppTheme.gutterXs,
      ),
      decoration: BoxDecoration(
        color: slide.badgeBackground,
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(
        slide.badge,
        style: AppTheme.labelMedium(color: slide.badgeForeground)
            .copyWith(letterSpacing: 0.7),
      ),
    );
  }
}

class _OnboardingFooter extends StatelessWidget {
  const _OnboardingFooter({
    required this.index,
    required this.total,
    required this.dark,
    required this.ambient,
    required this.onStart,
  });

  final int index;
  final int total;
  final bool dark;
  final Animation<double> ambient;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.pageMargin,
        AppTheme.gutterMd,
        AppTheme.pageMargin + 40,
        AppTheme.gutterXl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ProgressDots(index: index, total: total, dark: dark),
              if (!dark) _SwipeHint(ambient: ambient),
            ],
          ),
          if (dark) ...[
            const SizedBox(height: AppTheme.gutterMd),
            _CtaReveal(
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onStart,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: AppTheme.accent,
                    foregroundColor: AppTheme.onAccent,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.gutterXl,
                      vertical: AppTheme.gutterMd,
                    ),
                    textStyle: AppTheme.labelLarge(color: AppTheme.onAccent),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Mulai Cari Pedagang'),
                        SizedBox(width: AppTheme.gutterSm),
                        Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({
    required this.index,
    required this.total,
    required this.dark,
  });

  final int index;
  final int total;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Langkah ${index + 1} dari $total',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: AppTheme.surfaceEnter,
              curve: AppTheme.enterCurve,
              width: i == index ? 28 : 10,
              height: 8,
              margin: EdgeInsets.only(
                right: i == total - 1 ? 0 : AppTheme.gutterXs,
              ),
              decoration: BoxDecoration(
                color: i == index
                    ? (dark ? AppTheme.accent : AppTheme.primary)
                    : (dark
                          ? AppTheme.onPrimaryContainer
                          : AppTheme.outlineVariant),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              ),
            ),
        ],
      ),
    );
  }
}

class _SwipeHint extends StatelessWidget {
  const _SwipeHint({required this.ambient});

  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Geser ke kiri untuk lanjut',
      child: AnimatedBuilder(
        animation: ambient,
        builder: (context, _) {
          final t = ambient.value;
          final dx = -3 * (1 - math.cos(t * math.pi * 4));
          final opacity = 0.75 + 0.25 * ((1 - math.cos(t * math.pi * 4)) / 2);

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(dx, 0),
                child: Opacity(
                  opacity: opacity,
                  child: const Icon(
                    Icons.swipe_left_rounded,
                    size: 16,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.gutterXs),
              Text(
                'Geser untuk lanjut',
                style: AppTheme.labelMedium(color: AppTheme.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SwipeCue extends StatelessWidget {
  const _SwipeCue({required this.ambient, required this.onTap});

  final Animation<double> ambient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Lanjut ke halaman berikutnya',
      child: AnimatedBuilder(
        animation: ambient,
        builder: (context, _) {
          final t = ambient.value;
          final dx = -3 * (1 - math.cos(t * math.pi * 4));
          final opacity = 0.75 + 0.25 * ((1 - math.cos(t * math.pi * 4)) / 2);

          return Transform.translate(
            offset: Offset(dx, 0),
            child: Opacity(
              opacity: opacity,
              child: Material(
                color: AppTheme.surfaceContainerLowest.withValues(alpha: 0.90),
                shape: CircleBorder(
                  side: const BorderSide(color: AppTheme.outlineVariant),
                ),
                elevation: 1,
                shadowColor: const Color(0x1A000000),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 20,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CtaReveal extends StatelessWidget {
  const _CtaReveal({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: const Cubic(0.22, 1, 0.36, 1),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Paints the signature liquid curtain that sweeps across the onboarding stage
/// when the user swipes between slides.
class _LiquidWavePainter extends CustomPainter {
  const _LiquidWavePainter({
    required this.progress,
    required this.direction,
    required this.centerYFraction,
    required this.fillColor,
    required this.breathe,
  });

  final double progress;
  final int direction;
  final double centerYFraction;
  final Color fillColor;
  final double breathe;

  double _clamp(double value, double min, double max) {
    if (max < min) return min;
    return value.clamp(min, max).toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final paint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final p = progress.clamp(0.0, 1.0);
    final cy = centerYFraction * h;

    late final Path path;

    if (direction == -1) {
      // Sweeping from the left edge toward the right edge.
      final edgeX = p * (w + 80);
      final bulge = math.sin(p * math.pi) * 115;
      final tipX = edgeX + bulge;
      final topY = _clamp(cy - 170, 80, h - 260);
      final botY = _clamp(cy + 170, 260, h - 80);

      path = Path()
        ..moveTo(0, 0)
        ..lineTo(0, h)
        ..lineTo(edgeX, h)
        ..cubicTo(edgeX + bulge * 0.15, botY + 110, tipX, cy + 55, tipX, cy)
        ..cubicTo(tipX, cy - 55, edgeX + bulge * 0.15, topY - 110, edgeX, 0)
        ..close();
    } else {
      // Idle peek and forward sweep from right edge to left edge.
      final basePeek = p <= 0.0001 ? breathe : 16.0;
      final baseX = w - basePeek - p * (w + 70);
      final curveBulge = (1 - p) * 26 + math.sin(p * math.pi) * 130;
      final apexX = baseX - curveBulge;
      final yCenter = _clamp(cy, 180, h - 180);
      final upperY = yCenter - 150;
      final lowerY = yCenter + 150;

      path = Path()
        ..moveTo(w, 0)
        ..lineTo(w, h)
        ..lineTo(baseX, h)
        ..cubicTo(
          baseX - curveBulge * 0.18,
          lowerY + 120,
          apexX,
          yCenter + 60,
          apexX,
          yCenter,
        )
        ..cubicTo(
          apexX,
          yCenter - 60,
          baseX - curveBulge * 0.18,
          upperY - 120,
          baseX,
          0,
        )
        ..close();
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.direction != direction ||
        oldDelegate.centerYFraction != centerYFraction ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.breathe != breathe;
  }
}
