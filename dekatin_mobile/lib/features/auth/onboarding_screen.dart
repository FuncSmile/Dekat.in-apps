import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/onboarding_liquid_curtain.dart';
import 'package:dekatin_mobile/features/auth/onboarding_live_map_showcase.dart';
import 'package:dekatin_mobile/features/auth/onboarding_meeting_point_overlay.dart';
import 'package:dekatin_mobile/features/auth/onboarding_radar_map.dart';
import 'package:dekatin_mobile/features/auth/onboarding_theme.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';

enum _SlideFrame { radar, liveMap, plaque }

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.frame,
    required this.badge,
    required this.badgeDotColor,
    required this.title,
    required this.body,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.cardBackground,
    required this.cardBorder,
    required this.titleColor,
    required this.bodyColor,
    required this.background,
    required this.peekColor,
    required this.peekGripColor,
    required this.dark,
    this.imageAsset,
    this.imageAlt = '',
  });

  final String? imageAsset;
  final String imageAlt;
  final _SlideFrame frame;
  final String badge;
  final Color badgeDotColor;
  final String title;
  final String body;
  final Color badgeBackground;
  final Color badgeForeground;
  final Color cardBackground;
  final Color cardBorder;
  final Color titleColor;
  final Color bodyColor;
  final Color background;
  final Color peekColor;
  final Color peekGripColor;
  final bool dark;
}

const _slides = [
  _OnboardingSlide(
    imageAsset: OnboardingRadarMap.cartAsset,
    imageAlt:
        'Peta radar animasi dengan gerobak bakso berkeliling di sekitar rumah',
    frame: _SlideFrame.radar,
    badge: 'RADAR KELILING',
    badgeDotColor: OnboardingTheme.accent,
    title: 'Temukan pedagang di sekitarmu.',
    body:
        'Intip tukang sayur, bakso, tahu bulat, sampai roti hangat yang lagi keliling dekat rumah.',
    badgeBackground: OnboardingTheme.secondaryContainer,
    badgeForeground: OnboardingTheme.onSecondaryContainer,
    cardBackground: OnboardingTheme.warmBand,
    cardBorder: OnboardingTheme.outlineVariant,
    titleColor: OnboardingTheme.primary,
    bodyColor: OnboardingTheme.onSurfaceVariant,
    background: OnboardingTheme.surface,
    peekColor: OnboardingTheme.warmBand,
    peekGripColor: OnboardingTheme.primary,
    dark: false,
  ),
  _OnboardingSlide(
    imageAlt: 'Peta interaktif lokasi GPS pedagang keliling secara langsung',
    frame: _SlideFrame.liveMap,
    badge: 'POSISI REAL-TIME',
    badgeDotColor: OnboardingTheme.liveSuccess,
    title: 'Pantau lokasinya langsung di peta.',
    body:
        'Lihat posisi GPS terbaru, jarak, kategori dagangan, dan jadwal kelilingnya tanpa perlu menebak arah.',
    badgeBackground: OnboardingTheme.accentContainer,
    badgeForeground: OnboardingTheme.onAccentContainer,
    cardBackground: OnboardingTheme.surfaceContainerLowest,
    cardBorder: OnboardingTheme.outlineVariant,
    titleColor: OnboardingTheme.primary,
    bodyColor: OnboardingTheme.onSurfaceVariant,
    background: OnboardingTheme.warmBand,
    peekColor: OnboardingTheme.primary,
    peekGripColor: OnboardingTheme.onPrimaryContainer,
    dark: false,
  ),
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_wait_here.jpg',
    imageAlt:
        'Ilustrasi pembeli melambaikan tangan meminta pedagang menunggu di depan pagar',
    frame: _SlideFrame.plaque,
    badge: 'TUNGGU DI SINI',
    badgeDotColor: OnboardingTheme.onAccent,
    title: 'Minta pedagang tunggu di titik temu.',
    body:
        'Kirim permintaan singkat dan catatan, biar pedagang favoritmu nggak keburu lewat sebelum kamu keluar rumah.',
    badgeBackground: OnboardingTheme.accent,
    badgeForeground: OnboardingTheme.onAccent,
    cardBackground: OnboardingTheme.warmBand,
    cardBorder: OnboardingTheme.warmBand,
    titleColor: OnboardingTheme.onPrimary,
    bodyColor: OnboardingTheme.onPrimaryContainer,
    background: OnboardingTheme.primary,
    peekColor: OnboardingTheme.warmBand,
    peekGripColor: OnboardingTheme.primary,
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
  static const _contentDuration = Duration(milliseconds: 620);
  static const _commitThreshold = 0.24;

  late final AnimationController _transitionController;
  late final AnimationController _edgePullController;
  late final AnimationController _contentController;
  late final AnimationController _ambientController;

  int _current = 0;
  bool _isDragging = false;
  bool _isAnimatingPage = false;
  double _dragDx = 0;
  double _dragProgress = 0;
  int _dragDirection = 0;
  int? _targetOverride;
  double _targetYFraction = 0.5;
  double _visualYFraction = 0.5;
  double _edgePull = 0;
  double _edgePullReleaseFrom = 0;
  double _velocityBoost = 0;
  bool _crossedThreshold = false;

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
    _edgePullController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onEdgePullTick);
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
      final asset = slide.imageAsset;
      if (asset != null) {
        precacheImage(AssetImage(asset), context, onError: (_, _) {});
      }
    }
    if (_reduceMotion) {
      _contentController.value = 1;
      _ambientController.value = 1;
    } else {
      _ambientController.forward();
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _edgePullController.dispose();
    _contentController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  int _resolveTargetIndex() {
    final override = _targetOverride;
    if (override != null && override >= 0 && override < _slides.length) {
      return override;
    }
    return switch (_dragDirection) {
      1 => _current + 1,
      -1 => _current - 1,
      _ => _current,
    };
  }

  Future<void> _finish() async {
    HapticFeedback.selectionClick();
    await ref.read(authProvider.notifier).completeOnboarding();
    if (mounted) {
      context.go('/login');
    }
  }

  void _advanceWithCue() {
    if (_isAnimatingPage || _current >= _slides.length - 1) return;
    HapticFeedback.selectionClick();
    _jumpToSlide(_current + 1);
  }

  void _jumpToSlide(int target) {
    if (_isAnimatingPage ||
        target == _current ||
        target < 0 ||
        target >= _slides.length) {
      return;
    }
    HapticFeedback.selectionClick();
    _edgePullController.stop();
    _dragDirection = target > _current ? 1 : -1;
    _targetOverride = target;
    _targetYFraction = 0.5;
    _visualYFraction = 0.5;
    _dragProgress = 0;
    _edgePull = 0;
    _velocityBoost = 0.25;
    _animateTransition(to: 1, target: target);
  }

  void _handleDragStart(DragStartDetails details, Size stageSize) {
    if (_isAnimatingPage) return;
    _transitionController.stop();
    _edgePullController.stop();
    _isDragging = true;
    _dragDx = 0;
    _dragDirection = 0;
    _targetOverride = null;
    _dragProgress = 0;
    _edgePull = 0;
    _velocityBoost = 0;
    _crossedThreshold = false;
    final yFrac = (details.localPosition.dy / stageSize.height).clamp(0.0, 1.0);
    _targetYFraction = yFrac;
    _visualYFraction = yFrac;
    setState(() {});
  }

  void _handleDragUpdate(DragUpdateDetails details, Size stageSize) {
    if (!_isDragging || _isAnimatingPage) return;
    _dragDx += details.primaryDelta ?? 0;
    _targetYFraction = (details.localPosition.dy / stageSize.height).clamp(
      0.0,
      1.0,
    );
    _visualYFraction += (_targetYFraction - _visualYFraction) * 0.28;

    var direction = 0;
    if (_dragDx < -6 && _current < _slides.length - 1) {
      direction = 1;
    } else if (_dragDx > 6 && _current > 0) {
      direction = -1;
    }

    final progress = direction == 0
        ? 0.0
        : (_dragDx.abs() / (stageSize.width * 0.72)).clamp(0.0, 1.0);
    final edgePull = direction == 0
        ? 20.0 * (1.0 - math.exp(-_dragDx.abs() / 110.0)) * _dragDx.sign
        : 0.0;

    if (direction != 0) {
      final crossed = progress > _commitThreshold;
      if (crossed && !_crossedThreshold) {
        HapticFeedback.selectionClick();
      }
      _crossedThreshold = crossed;
    } else {
      _crossedThreshold = false;
    }

    setState(() {
      _dragDirection = direction;
      _targetOverride = null;
      _dragProgress = progress;
      _edgePull = edgePull;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0.0;

    if (_dragDirection == 0 || _dragProgress == 0) {
      _releaseEdgePull();
      setState(() {
        _dragDirection = 0;
        _targetOverride = null;
        _dragProgress = 0;
      });
      return;
    }

    _velocityBoost = (velocity.abs() / 1800.0).clamp(0.0, 1.0);
    final shouldAdvanceForward =
        _dragDirection == 1 &&
        (_dragProgress > _commitThreshold ||
            (velocity < -320 && _dragProgress > 0.04));
    final shouldAdvanceBackward =
        _dragDirection == -1 &&
        (_dragProgress > _commitThreshold ||
            (velocity > 320 && _dragProgress > 0.04));

    if (shouldAdvanceForward || shouldAdvanceBackward) {
      final target = _dragDirection == 1 ? _current + 1 : _current - 1;
      _animateTransition(to: 1, target: target);
    } else {
      _animateTransition(to: 0, target: _current);
    }
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    _velocityBoost = 0;
    if (_dragProgress > 0) {
      _animateTransition(to: 0, target: _current);
    } else {
      _releaseEdgePull();
      setState(() {
        _dragDirection = 0;
        _targetOverride = null;
        _dragProgress = 0;
      });
    }
  }

  void _releaseEdgePull() {
    if (_edgePull.abs() < 0.1) {
      _edgePull = 0;
      return;
    }
    if (_reduceMotion) {
      setState(() => _edgePull = 0);
      return;
    }
    _edgePullReleaseFrom = _edgePull;
    _edgePullController.forward(from: 0);
  }

  void _onEdgePullTick() {
    final eased = Curves.easeOutCubic.transform(_edgePullController.value);
    setState(() => _edgePull = _edgePullReleaseFrom * (1.0 - eased));
  }

  void _animateTransition({required double to, required int target}) {
    if (_isAnimatingPage) return;
    _animDirection = _dragDirection;
    _animTarget = target;
    _animFrom = _dragProgress;
    _animTo = to;
    _edgePull = 0;

    if (_reduceMotion) {
      if (to == 1) {
        _completePageChange(target);
      } else {
        setState(() {
          _dragProgress = 0;
          _dragDirection = 0;
          _targetOverride = null;
          _velocityBoost = 0;
        });
      }
      return;
    }

    _isAnimatingPage = true;
    final durationMs = to == 1
        ? (440 - (160 * _velocityBoost)).round().clamp(280, 440)
        : (240 + (60 * _dragProgress)).round().clamp(240, 300);
    _transitionController.duration = Duration(milliseconds: durationMs);
    _transitionController.forward(from: 0);
  }

  void _onTransitionTick() {
    final eased = Curves.easeOutQuart.transform(_transitionController.value);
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
        _targetOverride = null;
        _velocityBoost = 0;
      });
    }
  }

  void _completePageChange(int target) {
    setState(() {
      _current = target;
      _dragProgress = 0;
      _dragDirection = 0;
      _targetOverride = null;
      _edgePull = 0;
      _velocityBoost = 0;
      _crossedThreshold = false;
      _enterFromRight = _animDirection == 1;
    });
    // The incoming slide is already fully laid out while the curtain reveals
    // it, so keep content at full opacity to avoid a post-snap jump.
    _contentController.value = 1;
    if (_reduceMotion) {
      _ambientController.value = 1;
    } else {
      _ambientController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _slides[_current];
    final targetIndex = _resolveTargetIndex();
    final targetValid =
        targetIndex != _current &&
        targetIndex >= 0 &&
        targetIndex < _slides.length;
    final progress = _dragProgress.clamp(0.0, 1.0);
    final hasTransition =
        _dragDirection != 0 && targetValid && progress > 0.0001;
    final displayed = hasTransition && progress >= 0.5
        ? _slides[targetIndex]
        : active;
    final edgeOffset = _dragDirection == 0 ? _edgePull : 0.0;
    final outgoingScale = hasTransition ? 1.0 - 0.03 * progress : 1.0;
    final outgoingShift = hasTransition
        ? -_dragDirection * 14.0 * progress
        : edgeOffset;
    final incomingScale = hasTransition ? 0.985 + 0.015 * progress : 1.0;
    final incomingShift = hasTransition
        ? _dragDirection * (1.0 - progress) * 24.0
        : 0.0;

    return Scaffold(
      backgroundColor: displayed.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: displayed.dark
            ? SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: OnboardingTheme.primary,
              )
            : SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: displayed.background,
              ),
        child: ColoredBox(
          color: displayed.background,
          child: LayoutBuilder(
            builder: (context, outerConstraints) {
              final stageWidth = math.min(outerConstraints.maxWidth, 520.0);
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
                    child: ClipRect(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Outgoing (or active) slide layer.
                          IgnorePointer(
                            ignoring: _isDragging || _isAnimatingPage,
                            child: Transform.translate(
                              offset: Offset(outgoingShift, 0),
                              child: Transform.scale(
                                scale: outgoingScale,
                                child: RepaintBoundary(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _buildSlideLayer(
                                        index: _current,
                                        isActive: !hasTransition,
                                        entrance: _contentController,
                                      ),
                                      if (hasTransition)
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: ColoredBox(
                                              color: Colors.black.withValues(
                                                alpha: 0.14 * progress,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Idle liquid peek on Slides 1 & 2 inviting drag/tap.
                          if (!hasTransition && !active.dark) ...[
                            Positioned.fill(
                              child: IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _ambientController,
                                  builder: (context, _) {
                                    final t = _ambientController.value;
                                    final breathe =
                                        15.0 +
                                        math.sin(t * math.pi * 4) *
                                            3.0 *
                                            (1 - t);
                                    return CustomPaint(
                                      painter: LiquidIdlePeekPainter(
                                        fillColor: active.peekColor,
                                        gripColor: active.peekGripColor,
                                        breathe: breathe,
                                        centerYFraction: 0.5,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 0,
                              bottom: 0,
                              width: 32,
                              child: Semantics(
                                button: true,
                                label: 'Lanjut ke halaman berikutnya',
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onTap: _advanceWithCue,
                                ),
                              ),
                            ),
                          ],

                          // Incoming slide revealed by the liquid curtain.
                          if (hasTransition) ...[
                            IgnorePointer(
                              ignoring: _isDragging || _isAnimatingPage,
                              child: ClipPath(
                                key: const ValueKey(
                                  'onboarding-curtain-reveal',
                                ),
                                clipper: LiquidCurtainClipper(
                                  progress: progress,
                                  direction: _dragDirection,
                                  centerYFraction: _visualYFraction,
                                  velocityBoost: _velocityBoost,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Transform.translate(
                                  offset: Offset(incomingShift, 0),
                                  child: Transform.scale(
                                    scale: incomingScale,
                                    child: RepaintBoundary(
                                      child: _buildSlideLayer(
                                        index: targetIndex,
                                        isActive: false,
                                        entrance:
                                            const AlwaysStoppedAnimation<
                                              double
                                            >(1.0),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: LiquidCurtainEdgePainter(
                                    progress: progress,
                                    direction: _dragDirection,
                                    centerYFraction: _visualYFraction,
                                    incomingDark: _slides[targetIndex].dark,
                                    velocityBoost: _velocityBoost,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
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

  /// Builds a complete, self-contained onboarding slide (background, header,
  /// hero visual, copy, and footer) so the liquid curtain reveals it cleanly.
  Widget _buildSlideLayer({
    required int index,
    required bool isActive,
    required Animation<double> entrance,
  }) {
    final slide = _slides[index];

    return KeyedSubtree(
      key: ValueKey('slide-layer-$index'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (slide.dark)
            const DecoratedBox(
              decoration: BoxDecoration(
                color: OnboardingTheme.primary,
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.35),
                  radius: 1.05,
                  colors: [
                    OnboardingTheme.darkSurfaceGlow,
                    OnboardingTheme.primary,
                  ],
                ),
              ),
            )
          else
            ColoredBox(color: slide.background),
          SafeArea(
            child: Column(
              children: [
                _OnboardingHeader(
                  index: index,
                  total: _slides.length,
                  dark: slide.dark,
                  onSkip: _finish,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: OnboardingTheme.pageMarginModern,
                      vertical: OnboardingTheme.gutterMd,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SlideContent(
                                  slide: slide,
                                  isActive: isActive,
                                  animation: entrance,
                                  enterFromRight: _enterFromRight,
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
                  index: index,
                  total: _slides.length,
                  dark: slide.dark,
                  ambient: _ambientController,
                  onStart: _finish,
                  onNext: _advanceWithCue,
                  onSelectDot: _jumpToSlide,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({
    required this.index,
    required this.total,
    required this.dark,
    required this.onSkip,
  });

  final int index;
  final int total;
  final bool dark;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? OnboardingTheme.onPrimary : OnboardingTheme.primary;
    const logo = Image(
      image: AssetImage('assets/images/onboarding/dekatin_logo.png'),
      height: 36,
      fit: BoxFit.contain,
      semanticLabel: 'Dekat.in',
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OnboardingTheme.pageMarginModern,
        OnboardingTheme.gutterLg,
        OnboardingTheme.pageMarginModern,
        OnboardingTheme.gutterSm,
      ),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            if (dark)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: OnboardingTheme.warmBand,
                  borderRadius: BorderRadius.circular(
                    OnboardingTheme.radiusFull,
                  ),
                  border: Border.all(
                    color: OnboardingTheme.onPrimaryContainer.withValues(
                      alpha: 0.45,
                    ),
                  ),
                ),
                child: logo,
              )
            else
              logo,
            const Spacer(),
            if (dark)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: OnboardingTheme.onPrimaryContainer.withValues(
                    alpha: 0.14,
                  ),
                  borderRadius: BorderRadius.circular(
                    OnboardingTheme.radiusFull,
                  ),
                  border: Border.all(
                    color: OnboardingTheme.onPrimaryContainer.withValues(
                      alpha: 0.30,
                    ),
                  ),
                ),
                child: Text(
                  '${index + 1} / $total',
                  style: OnboardingTheme.monoSmall(
                    color: OnboardingTheme.onPrimaryContainer,
                  ).copyWith(fontSize: 12, height: 1.1),
                ),
              )
            else
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  foregroundColor: ink,
                  backgroundColor: OnboardingTheme.surfaceContainerLowest
                      .withValues(alpha: 0.72),
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: OnboardingTheme.gutterLg,
                    vertical: OnboardingTheme.gutterXs,
                  ),
                  side: BorderSide(
                    color: OnboardingTheme.outlineVariant.withValues(
                      alpha: 0.65,
                    ),
                  ),
                  shape: const StadiumBorder(),
                  textStyle: OnboardingTheme.labelLarge(
                    color: ink,
                  ).copyWith(fontSize: 13),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: const Text('Lewati'),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlideContent extends StatelessWidget {
  const _SlideContent({
    required this.slide,
    required this.isActive,
    required this.animation,
    required this.enterFromRight,
  });

  final _OnboardingSlide slide;
  final bool isActive;
  final Animation<double> animation;
  final bool enterFromRight;

  static const _totalMs = 620.0;

  double _entrance(double t, int delayMs, int durationMs) {
    final start = delayMs / _totalMs;
    final end = (delayMs + durationMs) / _totalMs;
    final raw = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.height < 700 || screen.width < 360;
    final titleStyle =
        OnboardingTheme.displayLargeMobile(color: slide.titleColor).copyWith(
          fontSize: compact ? 26 : 31,
          height: compact ? 32 / 26 : 37 / 31,
          letterSpacing: -0.4,
        );
    final bodyStyle = OnboardingTheme.bodyLarge(color: slide.bodyColor)
        .copyWith(
          fontSize: compact ? 15 : 16,
          height: compact ? 22 / 15 : 24 / 16,
        );
    final imageGap = compact
        ? OnboardingTheme.gutterLg
        : OnboardingTheme.gutterXl;
    final textGap = compact ? 10.0 : OnboardingTheme.gutterMd;

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final cardP = _entrance(t, 40, 440);
        final badgeP = _entrance(t, 90, 440);
        final titleP = _entrance(t, 130, 440);
        final bodyP = _entrance(t, 170, 440);
        final fromX = enterFromRight ? 18.0 : -18.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Opacity(
              opacity: cardP,
              child: Transform.translate(
                offset: Offset(fromX * (1 - cardP), 0),
                child: _SlideHeroCard(slide: slide, isActive: isActive),
              ),
            ),
            SizedBox(height: imageGap),
            Opacity(
              opacity: badgeP,
              child: Transform.translate(
                offset: Offset(fromX * 0.6 * (1 - badgeP), 0),
                child: _SlideBadge(slide: slide),
              ),
            ),
            SizedBox(height: textGap),
            Opacity(
              opacity: titleP,
              child: Transform.translate(
                offset: Offset(fromX * (1 - titleP), 0),
                child: Text(
                  slide.title,
                  textAlign: TextAlign.start,
                  style: titleStyle,
                ),
              ),
            ),
            SizedBox(height: textGap),
            Opacity(
              opacity: bodyP,
              child: Transform.translate(
                offset: Offset(fromX * (1 - bodyP), 0),
                child: Text(
                  slide.body,
                  textAlign: TextAlign.start,
                  style: bodyStyle,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SlideHeroCard extends StatelessWidget {
  const _SlideHeroCard({required this.slide, required this.isActive});

  final _OnboardingSlide slide;
  final bool isActive;

  static const _shadow = <BoxShadow>[
    BoxShadow(color: Color(0x1C012D1D), blurRadius: 24, offset: Offset(0, 12)),
  ];

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.height < 700 || screen.width < 360;
    final heroHeight = compact
        ? (screen.height * 0.30).clamp(165.0, 220.0)
        : (screen.height * 0.36).clamp(215.0, 305.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return switch (slide.frame) {
          _SlideFrame.radar => _buildRadarMap(heroHeight),
          _SlideFrame.liveMap => _buildLiveMap(heroHeight),
          _SlideFrame.plaque => _buildPlaque(width, heroHeight),
        };
      },
    );
  }

  /// Editorial asymmetrical-corner frame for the animated neighborhood radar.
  Widget _buildRadarMap(double height) {
    const frameRadius = BorderRadius.only(
      topLeft: Radius.circular(OnboardingTheme.section + 6),
      topRight: Radius.circular(OnboardingTheme.radiusLg),
      bottomLeft: Radius.circular(OnboardingTheme.radiusLg),
      bottomRight: Radius.circular(OnboardingTheme.section + 10),
    );

    return Container(
      width: double.infinity,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: OnboardingTheme.warmBand,
        borderRadius: frameRadius,
        border: Border.all(
          color: OnboardingTheme.outlineVariant.withValues(alpha: 0.72),
        ),
        boxShadow: _shadow,
      ),
      child: OnboardingRadarMap(semanticLabel: slide.imageAlt),
    );
  }

  /// Clean editorial live-GPS map card with subtle sage offset plate.
  Widget _buildLiveMap(double height) {
    const radius = BorderRadius.all(
      Radius.circular(OnboardingTheme.radiusXl + 2),
    );

    return SizedBox(
      width: double.infinity,
      height: height + 10,
      child: Stack(
        children: [
          Positioned(
            left: 10,
            right: 0,
            top: 10,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: OnboardingTheme.secondaryContainer,
                borderRadius: radius,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 10,
            top: 0,
            bottom: 10,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: slide.cardBackground,
                borderRadius: radius,
                border: Border.all(
                  color: OnboardingTheme.outlineVariant.withValues(alpha: 0.78),
                ),
                boxShadow: _shadow,
              ),
              child: OnboardingLiveMapShowcase(
                isActive: isActive,
                semanticLabel: slide.imageAlt,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Warm watercolor illustration floating over a terracotta offset plaque
  /// with a subtle bottom vignette for crisp overlay legibility.
  Widget _buildPlaque(double width, double height) {
    const backRadius = BorderRadius.only(
      topLeft: Radius.circular(OnboardingTheme.radiusXl + 4),
      topRight: Radius.circular(OnboardingTheme.radiusXl + 4),
      bottomLeft: Radius.circular(OnboardingTheme.radiusXl + 4),
      bottomRight: Radius.circular(OnboardingTheme.radiusMd),
    );
    const frontRadius = BorderRadius.only(
      topLeft: Radius.circular(OnboardingTheme.radiusXl + 2),
      topRight: Radius.circular(OnboardingTheme.radiusXl + 2),
      bottomLeft: Radius.circular(OnboardingTheme.radiusXl + 2),
      bottomRight: Radius.circular(OnboardingTheme.radiusSm),
    );
    const overhang = 14.0;
    final cardHeight = math.max(120.0, height - 10 - overhang);

    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 10,
            right: 0,
            top: 10,
            bottom: overhang,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: OnboardingTheme.accent,
                borderRadius: backRadius,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 10,
            top: 0,
            bottom: 10 + overhang,
            child: Container(
              decoration: BoxDecoration(
                color: slide.cardBackground,
                borderRadius: frontRadius,
                border: Border.all(color: slide.cardBorder),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x38000000),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    slide.imageAsset!,
                    fit: BoxFit.cover,
                    semanticLabel: slide.imageAlt,
                    filterQuality: FilterQuality.medium,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: cardHeight * 0.34,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              OnboardingTheme.primary.withValues(alpha: 0.28),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: OnboardingMeetingPointOverlay(
                frameWidth: math.max(0.0, width - 10),
                frameHeight: cardHeight,
                isActive: isActive,
              ),
            ),
          ),
        ],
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
        horizontal: OnboardingTheme.gutterMd,
        vertical: OnboardingTheme.gutterXs + 1,
      ),
      decoration: BoxDecoration(
        color: slide.badgeBackground,
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: slide.badgeDotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            slide.badge,
            style: OnboardingTheme.labelMedium(color: slide.badgeForeground)
                .copyWith(letterSpacing: 0.7),
          ),
        ],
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
    required this.onNext,
    required this.onSelectDot,
  });

  final int index;
  final int total;
  final bool dark;
  final Animation<double> ambient;
  final VoidCallback onStart;
  final VoidCallback onNext;
  final ValueChanged<int> onSelectDot;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OnboardingTheme.pageMarginModern,
        OnboardingTheme.gutterMd,
        OnboardingTheme.pageMarginModern,
        OnboardingTheme.gutterXl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _ProgressDots(
                index: index,
                total: total,
                dark: dark,
                onSelect: onSelectDot,
              ),
              if (!dark) ...[
                const SizedBox(width: OnboardingTheme.gutterSm),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _SwipeCue(ambient: ambient, onTap: onNext),
                  ),
                ),
              ],
            ],
          ),
          if (dark) ...[
            const SizedBox(height: OnboardingTheme.gutterLg),
            _CtaReveal(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    OnboardingTheme.radiusFull,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: OnboardingTheme.accent.withValues(alpha: 0.36),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: FilledButton(
                  onPressed: onStart,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: OnboardingTheme.accent,
                    foregroundColor: OnboardingTheme.onAccent,
                    elevation: 0,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: OnboardingTheme.gutterXl,
                      vertical: OnboardingTheme.gutterMd,
                    ),
                    textStyle: OnboardingTheme.labelLarge(
                      color: OnboardingTheme.onAccent,
                    ).copyWith(fontSize: 15.5),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Mulai Cari Pedagang'),
                        SizedBox(width: OnboardingTheme.gutterSm),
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
    required this.onSelect,
  });

  final int index;
  final int total;
  final bool dark;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < total; i++)
          Semantics(
            button: true,
            selected: i == index,
            label: 'Halaman ${i + 1}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: EdgeInsets.only(
                  top: 8,
                  bottom: 8,
                  right: i == total - 1 ? 4 : 6,
                ),
                child: AnimatedContainer(
                  duration: OnboardingTheme.surfaceEnter,
                  curve: OnboardingTheme.enterCurve,
                  width: i == index ? 28 : 10,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == index
                        ? (dark
                              ? OnboardingTheme.accent
                              : OnboardingTheme.primary)
                        : (dark
                              ? OnboardingTheme.onPrimaryContainer.withValues(
                                  alpha: 0.45,
                                )
                              : OnboardingTheme.outlineVariant),
                    borderRadius: BorderRadius.circular(
                      OnboardingTheme.radiusFull,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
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
      label: 'Geser ke kiri atau ketuk untuk lanjut',
      child: AnimatedBuilder(
        animation: ambient,
        builder: (context, _) {
          final t = ambient.value;
          final dx = 3.0 * (1 - math.cos(t * math.pi * 4));

          return Material(
            color: OnboardingTheme.surfaceContainerLowest.withValues(
              alpha: 0.9,
            ),
            shape: StadiumBorder(
              side: BorderSide(
                color: OnboardingTheme.outlineVariant.withValues(alpha: 0.72),
              ),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 5, 5, 5),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Geser untuk lanjut',
                        maxLines: 1,
                        style: OnboardingTheme.labelMedium(
                          color: OnboardingTheme.primary,
                        ).copyWith(letterSpacing: 0.1),
                      ),
                      const SizedBox(width: OnboardingTheme.gutterSm),
                      Transform.translate(
                        offset: Offset(dx, 0),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: OnboardingTheme.primary,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: OnboardingTheme.onPrimary,
                          ),
                        ),
                      ),
                    ],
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
