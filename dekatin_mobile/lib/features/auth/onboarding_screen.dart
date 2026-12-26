import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/onboarding_theme.dart';
import 'package:dekatin_mobile/features/auth/onboarding_meeting_point_overlay.dart';
import 'package:dekatin_mobile/features/auth/onboarding_radar_map.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';

enum _SlideFrame { radar, arch, plaque }

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.imageAsset,
    required this.imageAlt,
    required this.frame,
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
  final _SlideFrame frame;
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
    imageAsset: OnboardingRadarMap.cartAsset,
    imageAlt:
        'Peta radar animasi dengan gerobak bakso berkeliling di sekitar rumah',
    frame: _SlideFrame.radar,
    badge: 'RADAR KELILING',
    title: 'Temukan pedagang di sekitarmu.',
    body: 'Intip tukang sayur, bakso, tahu bulat, sampai roti hangat yang lagi keliling dekat rumah.',
    badgeBackground: OnboardingTheme.secondaryContainer,
    badgeForeground: OnboardingTheme.onSecondaryContainer,
    cardBackground: OnboardingTheme.warmBand,
    cardBorder: OnboardingTheme.outlineVariant,
    titleColor: OnboardingTheme.primary,
    bodyColor: OnboardingTheme.onSurfaceVariant,
    background: OnboardingTheme.surface,
    waveColor: OnboardingTheme.warmBand,
    dark: false,
  ),
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_live_map.jpg',
    imageAlt: 'Ilustrasi peta radar lokasi pedagang keliling secara langsung',
    frame: _SlideFrame.arch,
    badge: 'POSISI REAL-TIME',
    title: 'Pantau lokasinya langsung di peta.',
    body: 'Lihat posisi GPS terbaru, jarak, kategori dagangan, dan jadwal kelilingnya tanpa perlu menebak arah.',
    badgeBackground: OnboardingTheme.accentContainer,
    badgeForeground: OnboardingTheme.onAccentContainer,
    cardBackground: OnboardingTheme.warmBand,
    cardBorder: OnboardingTheme.outlineVariant,
    titleColor: OnboardingTheme.primary,
    bodyColor: OnboardingTheme.onSurfaceVariant,
    background: OnboardingTheme.warmBand,
    waveColor: OnboardingTheme.primary,
    dark: false,
  ),
  _OnboardingSlide(
    imageAsset: 'assets/images/onboarding/onboarding_wait_here.jpg',
    imageAlt: 'Ilustrasi pembeli melambaikan tangan meminta pedagang menunggu di depan pagar',
    frame: _SlideFrame.plaque,
    badge: 'TUNGGU DI SINI',
    title: 'Minta pedagang tunggu di titik temu.',
    body: 'Kirim permintaan singkat dan catatan, biar pedagang favoritmu nggak keburu lewat sebelum kamu keluar rumah.',
    badgeBackground: OnboardingTheme.accent,
    badgeForeground: OnboardingTheme.onAccent,
    cardBackground: OnboardingTheme.warmBand,
    cardBorder: OnboardingTheme.warmBand,
    titleColor: OnboardingTheme.onPrimary,
    bodyColor: OnboardingTheme.onPrimaryContainer,
    background: OnboardingTheme.primary,
    waveColor: OnboardingTheme.warmBand,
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
  double _edgePull = 0;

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
    _edgePull = 0;
    _animateTransition(to: 1, target: _current + 1);
  }

  void _handleDragStart(DragStartDetails details, Size stageSize) {
    if (_isAnimatingPage) return;
    _transitionController.stop();
    _isDragging = true;
    _dragDx = 0;
    _dragDirection = 0;
    _dragProgress = 0;
    _edgePull = 0;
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
    final edgePull = direction == 0
        ? (_dragDx * 0.16).clamp(-16.0, 16.0).toDouble()
        : 0.0;

    setState(() {
      _dragDirection = direction;
      _dragProgress = progress;
      _edgePull = edgePull;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;

    if (_dragDirection == 0 || _dragProgress == 0) {
      setState(() {
        _dragDirection = 0;
        _dragProgress = 0;
        _edgePull = 0;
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
        _edgePull = 0;
      });
    }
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
      _edgePull = 0;
      _enterFromRight = _animDirection == 1;
    });
    // The incoming slide is already fully laid out while the curtain reveals
    // it, so replaying an entrance after the snap would make the content jump.
    _contentController.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final active = _slides[_current];
    final targetIndex = switch (_dragDirection) {
      1 => _current + 1,
      -1 => _current - 1,
      _ => _current,
    };
    final targetValid = targetIndex >= 0 && targetIndex < _slides.length;
    final progress = _dragProgress.clamp(0.0, 1.0);
    final hasTransition =
        _dragDirection != 0 && targetValid && progress > 0.0001;
    final displayed = hasTransition && progress >= 0.5
        ? _slides[targetIndex]
        : active;
    final edgeOffset = _dragDirection == 0 ? _edgePull : 0.0;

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
                          IgnorePointer(
                            ignoring: _isDragging || _isAnimatingPage,
                            child: Transform.translate(
                              offset: Offset(edgeOffset, 0),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _buildSlideLayer(
                                    index: _current,
                                    entrance: _contentController,
                                  ),
                                  if (hasTransition)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: ColoredBox(
                                          color: Colors.black.withValues(
                                            alpha: 0.16 * progress,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (hasTransition)
                            IgnorePointer(
                              ignoring: _isDragging || _isAnimatingPage,
                              child: ClipPath(
                                key: const ValueKey(
                                  'onboarding-curtain-reveal',
                                ),
                                clipper: _CurtainRevealClipper(
                                  progress: progress,
                                  direction: _dragDirection,
                                  centerYFraction: _dragYFraction,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Transform.translate(
                                  offset: Offset(
                                    _dragDirection * (1 - progress) * 18,
                                    0,
                                  ),
                                  child: _buildSlideLayer(
                                    index: targetIndex,
                                    entrance:
                                        const AlwaysStoppedAnimation<double>(
                                          1.0,
                                        ),
                                  ),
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
        ),
      ),
    );
  }

  /// Builds a complete, self-contained onboarding slide (background, header,
  /// content, and footer). Rendering every slide with all of its chrome lets
  /// the incoming slide reveal cleanly over the outgoing one.
  Widget _buildSlideLayer({
    required int index,
    required Animation<double> entrance,
  }) {
    final slide = _slides[index];

    return KeyedSubtree(
      key: ValueKey('slide-layer-$index'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: slide.background),
          if (!slide.dark)
            AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) {
                final ambientT = _ambientController.value;
                final breathe =
                    16 +
                    math.sin(ambientT * math.pi * 4) * 3.5 * (1 - ambientT);
                return CustomPaint(
                  painter: _LiquidWavePainter(
                    progress: 0,
                    direction: 1,
                    centerYFraction: 0.5,
                    fillColor: slide.waveColor,
                    breathe: breathe,
                  ),
                );
              },
            ),
          SafeArea(
            child: Column(
              children: [
                _OnboardingHeader(dark: slide.dark, onSkip: _finish),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: OnboardingTheme.pageMargin,
                      vertical: OnboardingTheme.gutterLg,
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
  const _OnboardingHeader({required this.dark, required this.onSkip});

  final bool dark;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? OnboardingTheme.onPrimary : OnboardingTheme.primary;
    const logo = Image(
      image: AssetImage('assets/images/onboarding/dekatin_logo.png'),
      height: 40,
      fit: BoxFit.contain,
      semanticLabel: 'Dekat.in',
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OnboardingTheme.pageMargin,
        OnboardingTheme.gutterXl,
        OnboardingTheme.pageMargin,
        OnboardingTheme.gutterMd,
      ),
      child: Row(
        children: [
          if (dark)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: OnboardingTheme.warmBand,
                borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
              ),
              child: logo,
            )
          else
            logo,
          const Spacer(),
          TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              foregroundColor: ink,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(
                horizontal: OnboardingTheme.gutterMd,
                vertical: OnboardingTheme.gutterXs,
              ),
              shape: const StadiumBorder(),
              textStyle: OnboardingTheme.labelLarge(color: ink),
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
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.height < 700 || screen.width < 360;
    final titleStyle =
        OnboardingTheme.displayLargeMobile(color: slide.titleColor).copyWith(
          fontSize: compact ? 26 : 30,
          height: compact ? 32 / 26 : 36 / 30,
        );
    final bodyStyle = OnboardingTheme.bodyLarge(color: slide.bodyColor)
        .copyWith(
          fontSize: compact ? 15 : 16,
          height: compact ? 23 / 15 : 24 / 16,
        );
    final imageGap = compact
        ? OnboardingTheme.gutterLg
        : OnboardingTheme.gutterXl;
    final textGap = compact ? 10.0 : OnboardingTheme.gutterMd;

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
                child: Align(
                  alignment: Alignment.center,
                  child: FractionallySizedBox(
                    widthFactor: 0.9, // 90% dari lebar tersedia
                    child: _SlideImageCard(slide: slide),
                  ),
                ),
              ),
            ),
            SizedBox(height: imageGap),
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

  static const _shadow = <BoxShadow>[
    BoxShadow(color: Color(0x1A012D1D), blurRadius: 20, offset: Offset(0, 10)),
  ];

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final double naturalHeight = switch (slide.frame) {
          _SlideFrame.radar => width / 1.38,
          _SlideFrame.arch => width / 1.40,
          _SlideFrame.plaque => width / 1.79,
        };
        final ratioCap = switch (slide.frame) {
          _SlideFrame.radar => 0.27,
          _SlideFrame.arch => 0.27,
          _SlideFrame.plaque => 0.24,
        };
        final maxHeight = math.max(140.0, screen.height * ratioCap);
        final height = naturalHeight
            .clamp(140.0, math.min(260.0, maxHeight))
            .toDouble();

        return switch (slide.frame) {
          _SlideFrame.radar => _buildRadarMap(height),
          _SlideFrame.arch => _buildArch(width, height),
          _SlideFrame.plaque => _buildPlaque(width, height),
        };
      },
    );
  }

  Widget _image({Alignment alignment = Alignment.center}) {
    return Image.asset(
      slide.imageAsset,
      fit: BoxFit.cover,
      alignment: alignment,
      semanticLabel: slide.imageAlt,
      filterQuality: FilterQuality.medium,
    );
  }

  /// Organic, borderless radar map panel that animates the first slide. The
  /// asymmetrical corners and soft bottom fade keep it from feeling boxed-in
  /// while staying inside the design-system surface language.
  Widget _buildRadarMap(double height) {
    final frameRadius = BorderRadius.only(
      topLeft: Radius.circular(OnboardingTheme.section + 8),
      topRight: const Radius.circular(OnboardingTheme.radiusLg),
      bottomLeft: const Radius.circular(OnboardingTheme.radiusLg),
      bottomRight: Radius.circular(OnboardingTheme.section + 12),
    );

    return Container(
      width: double.infinity,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: OnboardingTheme.warmBand,
        borderRadius: frameRadius,
        boxShadow: _shadow,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          OnboardingRadarMap(semanticLabel: slide.imageAlt),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: height * 0.12,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      OnboardingTheme.surface.withValues(alpha: 0),
                      OnboardingTheme.surface.withValues(alpha: 0.92),
                      OnboardingTheme.surface,
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Soft arch frame with a sage backing plate for the live-map slide.
  Widget _buildArch(double width, double height) {
    final archRadius = Radius.circular(math.min(width * 0.38, 150));
    final radius = BorderRadius.only(
      topLeft: archRadius,
      topRight: archRadius,
      bottomLeft: const Radius.circular(OnboardingTheme.radiusXl + 4),
      bottomRight: const Radius.circular(OnboardingTheme.radiusXl + 4),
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
              decoration: BoxDecoration(
                color: slide.cardBackground,
                borderRadius: radius,
                border: Border.all(color: slide.cardBorder),
                boxShadow: _shadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox.expand(
                child: _image(alignment: Alignment.topCenter),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Warm paper card floating over a terracotta offset plaque for the final
  /// dark slide.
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

    return SizedBox(
      width: double.infinity,
      height: height + 10 + overhang,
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
                    color: Color(0x33000000),
                    blurRadius: 22,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox.expand(child: _image()),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: OnboardingMeetingPointOverlay(
                frameWidth: math.max(0.0, width - 10),
                frameHeight: height,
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
        vertical: OnboardingTheme.gutterXs,
      ),
      decoration: BoxDecoration(
        color: slide.badgeBackground,
        borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
      ),
      child: Text(
        slide.badge,
        style: OnboardingTheme.labelMedium(color: slide.badgeForeground)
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
    required this.onNext,
  });

  final int index;
  final int total;
  final bool dark;
  final Animation<double> ambient;
  final VoidCallback onStart;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        OnboardingTheme.pageMargin,
        OnboardingTheme.gutterMd,
        OnboardingTheme.pageMargin,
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
              _ProgressDots(index: index, total: total, dark: dark),
              if (!dark) _SwipeCue(ambient: ambient, onTap: onNext),
            ],
          ),
          if (dark) ...[
            const SizedBox(height: OnboardingTheme.gutterMd),
            _CtaReveal(
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onStart,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: OnboardingTheme.accent,
                    foregroundColor: OnboardingTheme.onAccent,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: OnboardingTheme.gutterXl,
                      vertical: OnboardingTheme.gutterMd,
                    ),
                    textStyle: OnboardingTheme.labelLarge(
                      color: OnboardingTheme.onAccent,
                    ),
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
              duration: OnboardingTheme.surfaceEnter,
              curve: OnboardingTheme.enterCurve,
              width: i == index ? 28 : 10,
              height: 8,
              margin: EdgeInsets.only(
                right: i == total - 1 ? 0 : OnboardingTheme.gutterXs,
              ),
              decoration: BoxDecoration(
                color: i == index
                    ? (dark ? OnboardingTheme.accent : OnboardingTheme.primary)
                    : (dark
                          ? OnboardingTheme.onPrimaryContainer
                          : OnboardingTheme.outlineVariant),
                borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
              ),
            ),
        ],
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
      label: 'Geser ke kiri atau ketuk untuk lanjut',
      child: AnimatedBuilder(
        animation: ambient,
        builder: (context, _) {
          final t = ambient.value;
          final dx = -3 * (1 - math.cos(t * math.pi * 4));
          final opacity = 0.75 + 0.25 * ((1 - math.cos(t * math.pi * 4)) / 2);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(OnboardingTheme.radiusFull),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: OnboardingTheme.gutterXs,
                  vertical: OnboardingTheme.gutterXs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Geser untuk lanjut',
                      style: OnboardingTheme.labelMedium(
                        color: OnboardingTheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: OnboardingTheme.gutterSm),
                    Transform.translate(
                      offset: Offset(dx, 0),
                      child: Opacity(
                        opacity: opacity,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: OnboardingTheme.surfaceContainerLowest
                                .withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: OnboardingTheme.outlineVariant,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: OnboardingTheme.primary,
                          ),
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

/// Reveals the incoming onboarding slide along a liquid wave edge that sweeps
/// from the swipe origin across the stage. The outgoing slide stays intact
/// underneath, so content never overlaps or cross-fades awkwardly.
class _CurtainRevealClipper extends CustomClipper<Path> {
  const _CurtainRevealClipper({
    required this.progress,
    required this.direction,
    required this.centerYFraction,
  });

  final double progress;
  final int direction;
  final double centerYFraction;

  double _clamp(double value, double min, double max) {
    if (max < min) return min;
    return value.clamp(min, max).toDouble();
  }

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return Path();

    final p = progress.clamp(0.0, 1.0);
    final cy = _clamp(centerYFraction * h, 96.0, h - 96.0);
    final bulge = math.sin(p * math.pi) * 72.0;
    final path = Path();

    if (direction >= 0) {
      // Next slide enters from the right edge and sweeps left.
      final edgeX = w - p * (w + 144);
      path
        ..moveTo(w, 0)
        ..lineTo(edgeX, 0)
        ..cubicTo(
          edgeX + bulge * 0.25,
          cy - h * 0.2,
          edgeX - bulge,
          cy - 56,
          edgeX - bulge,
          cy,
        )
        ..cubicTo(
          edgeX - bulge,
          cy + 56,
          edgeX + bulge * 0.25,
          cy + h * 0.2,
          edgeX,
          h,
        )
        ..lineTo(w, h)
        ..close();
    } else {
      // Previous slide enters from the left edge and sweeps right.
      final edgeX = -144 + p * (w + 144);
      path
        ..moveTo(0, 0)
        ..lineTo(edgeX, 0)
        ..cubicTo(
          edgeX - bulge * 0.25,
          cy - h * 0.2,
          edgeX + bulge,
          cy - 56,
          edgeX + bulge,
          cy,
        )
        ..cubicTo(
          edgeX + bulge,
          cy + 56,
          edgeX - bulge * 0.25,
          cy + h * 0.2,
          edgeX,
          h,
        )
        ..lineTo(0, h)
        ..close();
    }

    return path;
  }

  @override
  bool shouldReclip(covariant _CurtainRevealClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.direction != direction ||
        oldClipper.centerYFraction != centerYFraction;
  }
}

/// Paints the signature liquid curtain accent that rests along the edge of
/// each light onboarding slide.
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
