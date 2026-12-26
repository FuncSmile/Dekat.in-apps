import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Hairline-bordered surface used across post-login screens.
class DekatCard extends StatelessWidget {
  const DekatCard({
    required this.child,
    super.key,
    this.onTap,
    this.padding = const EdgeInsets.all(WorkspaceTheme.gutterLg),
    this.margin = EdgeInsets.zero,
    this.backgroundColor = WorkspaceTheme.surfaceContainerLowest,
    this.borderColor = WorkspaceTheme.outlineVariant,
    this.radius = WorkspaceTheme.radiusLg,
    this.elevated = false,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color backgroundColor;
  final Color borderColor;
  final double radius;
  final bool elevated;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: elevated
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: backgroundColor,
          borderRadius: borderRadius,
          clipBehavior: clipBehavior,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                border: Border.all(color: borderColor),
              ),
              padding: padding,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
