import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';

class WorkspaceNavItem {
  const WorkspaceNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Shared role-based shell with a floating pill navigation dock.
///
/// Keeps the exact five-tab navigation from PRD Section 4.2 for both customer
/// and vendor modes.
class WorkspaceNavShell extends StatelessWidget {
  const WorkspaceNavShell({
    required this.navigationShell,
    required this.items,
    super.key,
  });

  final StatefulNavigationShell navigationShell;
  final List<WorkspaceNavItem> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WorkspaceTheme.surface,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          WorkspaceTheme.pageMargin,
          0,
          WorkspaceTheme.pageMargin,
          16,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: WorkspaceTheme.surfaceContainerLowest,
            shape: const StadiumBorder(
              side: BorderSide(color: WorkspaceTheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Row(
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final selected = navigationShell.currentIndex == index;
                  return Expanded(
                    child: Semantics(
                      selected: selected,
                      button: true,
                      label: item.label,
                      child: InkWell(
                        onTap: () => navigationShell.goBranch(
                          index,
                          initialLocation:
                              index == navigationShell.currentIndex,
                        ),
                        borderRadius: BorderRadius.circular(
                          WorkspaceTheme.radiusFull,
                        ),
                        child: AnimatedContainer(
                          duration: WorkspaceTheme.surfaceEnter,
                          curve: WorkspaceTheme.enterCurve,
                          padding: const EdgeInsets.symmetric(
                            vertical: 7,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? WorkspaceTheme.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              WorkspaceTheme.radiusFull,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                selected ? item.selectedIcon : item.icon,
                                size: 21,
                                color: selected
                                    ? WorkspaceTheme.onPrimary
                                    : WorkspaceTheme.textMuted,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: WorkspaceTheme.labelSmall(
                                  color: selected
                                      ? WorkspaceTheme.onPrimary
                                      : WorkspaceTheme.textMuted,
                                ).copyWith(fontSize: 10, letterSpacing: 0),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
