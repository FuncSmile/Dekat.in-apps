import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(notificationsProvider.notifier).load(),
        child: notificationsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) =>
              Center(child: Text('Gagal memuat notifikasi: $err')),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Center(child: Text('Belum ada notifikasi')),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final n = items[idx];
                return Card(
                  color: n.isRead ? Colors.white : AppTheme.primaryLight,
                  child: ListTile(
                    title: Text(
                      n.title,
                      style: TextStyle(
                        fontWeight: n.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${n.body}\n${AppFormatters.formatRelativeTime(n.createdAt)}',
                    ),
                    isThreeLine: true,
                    trailing: n.isRead
                        ? null
                        : const Icon(
                            Icons.circle,
                            size: 10,
                            color: AppTheme.primary,
                          ),
                    onTap: n.isRead
                        ? null
                        : () => ref
                              .read(notificationsProvider.notifier)
                              .markRead(n.id),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
