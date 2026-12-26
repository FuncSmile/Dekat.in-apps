import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Circular avatar with a consistent fallback icon and optional edit badge.
class WorkspaceAvatar extends StatelessWidget {
  const WorkspaceAvatar({
    super.key,
    this.imageUrl,
    this.radius = 28,
    this.icon = Icons.storefront_rounded,
    this.backgroundColor = WorkspaceTheme.primaryLight,
    this.iconColor = WorkspaceTheme.primary,
    this.showEditBadge = false,
  });

  final String? imageUrl;
  final double radius;
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      backgroundImage: hasImage ? NetworkImage(imageUrl!) : null,
      child: hasImage ? null : Icon(icon, size: radius * 0.9, color: iconColor),
    );

    if (!showEditBadge) return avatar;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: WorkspaceTheme.surfaceContainerLowest,
              shape: BoxShape.circle,
              border: Border.all(color: WorkspaceTheme.outlineVariant),
            ),
            child: const Icon(
              Icons.camera_alt_outlined,
              size: 13,
              color: WorkspaceTheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}
