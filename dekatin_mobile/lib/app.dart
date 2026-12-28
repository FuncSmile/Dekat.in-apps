import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/update/app_update_models.dart';
import 'package:dekatin_mobile/core/widgets/app_update_dialog.dart';
import 'package:dekatin_mobile/providers/app_update_provider.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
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
    Future.microtask(() {
      ref.read(authProvider.notifier).bootstrap();
      ref.read(appUpdateProvider.notifier).checkForUpdate();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final updateState = ref.watch(appUpdateProvider);

    return MaterialApp.router(
      title: 'Dekat.in',
      debugShowCheckedModeBanner: false,
      theme: WorkspaceTheme.light(),
      routerConfig: router,
      builder: (context, child) {
        final showDialogOverlay = updateState.shouldShowDialog;
        final isForced = updateState.urgency == AppUpdateUrgency.forced;
        final info = updateState.info;

        return Stack(
          children: [
            ?child,
            if (showDialogOverlay && info != null) ...[
              ModalBarrier(
                dismissible: !isForced,
                color: Colors.black.withValues(alpha: 0.52),
                onDismiss: isForced
                    ? null
                    : () => ref
                          .read(appUpdateProvider.notifier)
                          .dismissOptionalUpdate(),
              ),
              AppUpdateDialog(
                currentVersion: updateState.currentVersion,
                info: info,
                isForced: isForced,
                resolveUrl: ref.read(appConfigProvider).resolveMediaUrl,
                onDismiss: isForced
                    ? null
                    : () => ref
                          .read(appUpdateProvider.notifier)
                          .dismissOptionalUpdate(),
              ),
            ],
          ],
        );
      },
    );
  }
}
