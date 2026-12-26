import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/widgets/workspace_nav_shell.dart';

/// 5-tab Vendor bottom navigation matching PRD Section 4.2.
class VendorShell extends StatelessWidget {
  const VendorShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _items = <WorkspaceNavItem>[
    WorkspaceNavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    WorkspaceNavItem(
      label: 'Lokasi',
      icon: Icons.my_location_outlined,
      selectedIcon: Icons.my_location_rounded,
    ),
    WorkspaceNavItem(
      label: 'Permintaan',
      icon: Icons.notifications_active_outlined,
      selectedIcon: Icons.notifications_active_rounded,
    ),
    WorkspaceNavItem(
      label: 'Jadwal',
      icon: Icons.schedule_outlined,
      selectedIcon: Icons.schedule_rounded,
    ),
    WorkspaceNavItem(
      label: 'Profil',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return WorkspaceNavShell(navigationShell: navigationShell, items: _items);
  }
}
