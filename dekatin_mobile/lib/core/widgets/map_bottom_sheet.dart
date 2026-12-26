import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

/// Rounded bottom sheet surface used above map screens.
class MapBottomSheet extends StatelessWidget {
  const MapBottomSheet({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.fromLTRB(
      WorkspaceTheme.pageMargin,
      0,
      WorkspaceTheme.pageMargin,
      WorkspaceTheme.gutterLg,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: WorkspaceTheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(WorkspaceTheme.radiusXl),
        ),
        border: Border.all(color: WorkspaceTheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: WorkspaceTheme.outlineVariant,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
            ),
          ),
          const SizedBox(height: 10),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}
