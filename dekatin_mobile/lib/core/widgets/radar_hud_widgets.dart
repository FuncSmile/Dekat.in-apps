import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Monochrome architectural grayscale-silver OpenStreetMap tile layer so
/// electric-lime radar beacons and obsidian HUD controls pop crisply.
class MonochromeMapTileLayer extends StatelessWidget {
  const MonochromeMapTileLayer({super.key});

  /// Desaturates OSM tiles using Rec.709 luminance weights with a gentle
  /// brightness lift and subtle contrast flattening for an architectural feel.
  static const ColorFilter _architecturalSilverFilter = ColorFilter.matrix(
    <double>[
      0.19134, 0.64368, 0.06498, 0, 18, //
      0.19134, 0.64368, 0.06498, 0, 18, //
      0.19134, 0.64368, 0.06498, 0, 17, //
      0, 0, 0, 1, 0,
    ],
  );

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: _architecturalSilverFilter,
      child: TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'id.dekatin.mobile',
      ),
    );
  }
}

/// Slim two-tone radar proximity/progress bar: electric-lime active fill over
/// an obsidian charcoal track, with an optional trailing JetBrains Mono label.
class SignalProgressBar extends StatelessWidget {
  const SignalProgressBar({
    super.key,
    required this.value,
    this.height = 5,
    this.trailingLabel,
    this.activeColor = WorkspaceTheme.lime,
    this.trackColor = WorkspaceTheme.primary,
    this.labelColor = WorkspaceTheme.textPrimary,
  });

  final double value;
  final double height;
  final String? trailingLabel;
  final Color activeColor;
  final Color trackColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: trackColor),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: clamped,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(
                    WorkspaceTheme.radiusFull,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (trailingLabel == null) return bar;

    return Row(
      children: [
        Expanded(child: bar),
        const SizedBox(width: 8),
        Text(
          trailingLabel!,
          style: WorkspaceTheme.monoSmall(
            color: labelColor,
          ).copyWith(fontSize: 10.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

enum _CircularButtonVariant { dark, hud }

/// Crisp circular icon action button matching the monochrome architectural UI.
class CircularActionButton extends StatelessWidget {
  const CircularActionButton.dark({
    super.key,
    required this.icon,
    this.onPressed,
    this.size = 34,
    this.iconSize = 19,
    this.tooltip,
    this.iconColor = WorkspaceTheme.onPrimary,
  }) : _variant = _CircularButtonVariant.dark;

  const CircularActionButton.hud({
    super.key,
    required this.icon,
    this.onPressed,
    this.size = 42,
    this.iconSize = 20,
    this.tooltip,
    this.iconColor = WorkspaceTheme.primary,
  }) : _variant = _CircularButtonVariant.hud;

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final String? tooltip;
  final Color iconColor;
  final _CircularButtonVariant _variant;

  @override
  Widget build(BuildContext context) {
    final isDark = _variant == _CircularButtonVariant.dark;
    final fill = isDark
        ? WorkspaceTheme.primary
        : WorkspaceTheme.surfaceContainerLowest;

    final button = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: fill,
        shape: CircleBorder(
          side: isDark
              ? BorderSide.none
              : const BorderSide(color: WorkspaceTheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: iconSize, color: iconColor),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// Glowing electric-lime radar beacon marker for architectural map views.
class LimeBeaconMarker extends StatelessWidget {
  const LimeBeaconMarker({
    super.key,
    this.label,
    this.isFresh = true,
    this.size = 34,
    this.onTap,
  });

  final String? label;
  final bool isFresh;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ringColor = isFresh ? WorkspaceTheme.lime : WorkspaceTheme.warning;
    final haloColor = isFresh ? WorkspaceTheme.lime : WorkspaceTheme.warning;

    final beacon = SizedBox(
      width: size + 14,
      height: size + 14,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size + 12,
            height: size + 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: haloColor.withValues(alpha: 0.28),
            ),
          ),
          Container(
            width: size * 0.78,
            height: size * 0.78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ringColor,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.92),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: haloColor.withValues(alpha: 0.52),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Container(
              width: size * 0.24,
              height: size * 0.24,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    final content = label == null
        ? beacon
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 118),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: WorkspaceTheme.primary,
                  borderRadius: BorderRadius.circular(
                    WorkspaceTheme.radiusFull,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WorkspaceTheme.labelSmall(
                    color: WorkspaceTheme.onPrimary,
                  ).copyWith(fontSize: 10, letterSpacing: 0),
                ),
              ),
              beacon,
            ],
          );

    if (onTap == null) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}
