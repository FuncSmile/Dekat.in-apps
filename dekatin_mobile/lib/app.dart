import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/router/app_router.dart';

class DekatinApp extends ConsumerStatefulWidget {
  const DekatinApp({super.key});

  @override
  ConsumerState<DekatinApp> createState() => _DekatinAppState();
}

class _DekatinAppState extends ConsumerState<DekatinApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Dekat.in',
      debugShowCheckedModeBanner: false,
      theme: WorkspaceTheme.light(),
      routerConfig: router,
    );
  }
}
