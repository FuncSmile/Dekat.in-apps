import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Full-pill filter chip matching the design system.
class DekatFilterChip extends StatelessWidget {
  const DekatFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 16,
              color: selected
                  ? WorkspaceTheme.onPrimary
                  : WorkspaceTheme.textSecondary,
            ),
      label: Text(label),
      labelStyle: WorkspaceTheme.labelMedium(
        color: selected
            ? WorkspaceTheme.onPrimary
            : WorkspaceTheme.textSecondary,
      ),
      backgroundColor: WorkspaceTheme.surfaceContainerLowest,
      selectedColor: WorkspaceTheme.primary,
      surfaceTintColor: Colors.transparent,
      side: BorderSide(
        color: selected
            ? WorkspaceTheme.primary
            : WorkspaceTheme.outlineVariant,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      shape: const StadiumBorder(),
    );
  }
}
