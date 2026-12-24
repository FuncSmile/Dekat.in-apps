import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class CustomerActivityScreen extends ConsumerWidget {
  const CustomerActivityScreen({super.key});

  Color _statusColor(String status) {
    return switch (status) {
      'ACCEPTED' || 'COMPLETED' => AppTheme.success,
      'PENDING' => AppTheme.warning,
      'REJECTED' || 'CANCELLED' || 'EXPIRED' => AppTheme.danger,
      _ => AppTheme.textSecondary,
    };
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    WidgetRef ref,
    WaitRequestItem item,
  ) async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Ulas ${item.vendorBusinessName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => rating = star),
                    icon: Icon(
                      star <= rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppTheme.warning,
                      size: 32,
                    ),
                  );
                }),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Komentar (opsional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );

    if (submitted == true && context.mounted) {
      try {
        await ref
            .read(extraRepositoryProvider)
            .createReview(
              vendorId: item.vendorId,
              waitRequestId: item.id,
              rating: rating,
              comment: commentCtrl.text.trim(),
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Terima kasih atas ulasan Anda!')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal mengirim ulasan: $e')));
        }
      }
    }
    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(buyerRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Aktivitas Permintaan')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(buyerRequestsProvider.notifier).load(),
        child: requestsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) =>
              Center(child: Text('Gagal memuat aktivitas: $err')),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.history_rounded,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Belum ada riwayat permintaan tunggu',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final item = items[idx];
                final color = _statusColor(item.status);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.vendorBusinessName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppFormatters.requestStatusLabel(item.status),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${AppFormatters.formatRelativeTime(item.createdAt)}'
                          '${item.distanceMeters != null ? ' • ${AppFormatters.formatDistance(item.distanceMeters)}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (item.note != null && item.note!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Catatan: ${item.note}'),
                        ],
                        if (item.isPending ||
                            item.isAccepted ||
                            item.isCompleted) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (item.isPending)
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(120, 40),
                                  ),
                                  onPressed: () => ref
                                      .read(buyerRequestsProvider.notifier)
                                      .cancel(item.id),
                                  child: const Text('Batalkan'),
                                ),
                              if (item.isAccepted)
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(140, 40),
                                  ),
                                  onPressed: () => ref
                                      .read(buyerRequestsProvider.notifier)
                                      .complete(item.id),
                                  child: const Text('Tandai Selesai'),
                                ),
                              if (item.isCompleted)
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(130, 40),
                                  ),
                                  onPressed: () =>
                                      _showReviewDialog(context, ref, item),
                                  icon: const Icon(
                                    Icons.star_outline_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Beri Ulasan'),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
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
