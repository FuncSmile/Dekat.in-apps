import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/widgets/workspace_nav_shell.dart';

/// 5-tab Customer bottom navigation matching PRD Section 4.2.
class CustomerShell extends StatelessWidget {
  const CustomerShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _items = <WorkspaceNavItem>[
    WorkspaceNavItem(
      label: 'Beranda',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    WorkspaceNavItem(
      label: 'Peta',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map_rounded,
    ),
    WorkspaceNavItem(
      label: 'Favorit',
      icon: Icons.favorite_outline_rounded,
      selectedIcon: Icons.favorite_rounded,
    ),
    WorkspaceNavItem(
      label: 'Aktivitas',
      icon: Icons.history_rounded,
      selectedIcon: Icons.history_rounded,
    ),
    WorkspaceNavItem(
      label: 'Profil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return WorkspaceNavShell(navigationShell: navigationShell, items: _items);
  }
}
