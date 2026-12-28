import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(String type) {
    final normalized = type.toUpperCase();
    if (normalized.contains('REQUEST') || normalized.contains('WAIT')) {
      return Icons.front_hand_rounded;
    }
    if (normalized.contains('VENDOR')) {
      return Icons.storefront_rounded;
    }
    return Icons.notifications_rounded;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(notificationsProvider.notifier).load(),
        child: notificationsAsync.when(
          loading: () => const LoadingView(message: 'Memuat notifikasi...'),
          error: (err, _) => ErrorState(
            title: 'Notifikasi belum bisa dimuat',
            description: 'Periksa koneksi lalu coba muat ulang.',
            onRetry: () => ref.read(notificationsProvider.notifier).load(),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(WorkspaceTheme.pageMargin),
                children: const [
                  SizedBox(height: 64),
                  EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'Belum ada notifikasi',
                    description: 'Kabar tentang permintaan tunggu dan pedagang langganan akan muncul di sini.',
                  ),
                ],
              );
            }

            final unread = items.where((n) => !n.isRead).length;
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterMd,
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterXl,
              ),
              itemCount: items.length + 1,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: WorkspaceTheme.gutterMd),
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  return Row(
                    children: [
                      Text(
                        unread > 0
                            ? '$unread notifikasi belum dibaca'
                            : 'Semua notifikasi sudah dibaca',
                        style: WorkspaceTheme.bodyMedium(
                          color: WorkspaceTheme.textSecondary,
                        ),
                      ),
                    ],
                  );
                }
                final notification = items[idx - 1];
                return _NotificationCard(
                  notification: notification,
                  icon: _iconFor(notification.type),
                  onTap: notification.isRead
                      ? null
                      : () => ref
                            .read(notificationsProvider.notifier)
                            .markRead(notification.id),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.notification,
    required this.icon,
    required this.onTap,
  });

  final AppNotification notification;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !notification.isRead;
    return DekatCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      backgroundColor: unread
          ? WorkspaceTheme.surfaceContainerLowest
          : WorkspaceTheme.surfaceLow,
      borderColor: unread
          ? WorkspaceTheme.primary.withValues(alpha: 0.45)
          : WorkspaceTheme.outlineVariant,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: unread ? WorkspaceTheme.primary : WorkspaceTheme.warmBand,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: Icon(
              icon,
              size: 20,
              color: unread
                  ? WorkspaceTheme.onPrimary
                  : WorkspaceTheme.textSecondary,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: WorkspaceTheme.titleMedium(
                          color: unread
                              ? WorkspaceTheme.textPrimary
                              : WorkspaceTheme.textSecondary,
                        ),
                      ),
                    ),
                    if (unread)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 6),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: WorkspaceTheme.limeInk,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  notification.body,
                  style: WorkspaceTheme.bodyMedium(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterSm),
                Text(
                  AppFormatters.formatRelativeTime(notification.createdAt),
                  style: WorkspaceTheme.monoSmall(
                    color: WorkspaceTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
