import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class CustomerActivityScreen extends ConsumerStatefulWidget {
  const CustomerActivityScreen({super.key});

  @override
  ConsumerState<CustomerActivityScreen> createState() =>
      _CustomerActivityScreenState();
}

class _CustomerActivityScreenState
    extends ConsumerState<CustomerActivityScreen> {
  String _filter = 'ALL';

  static const _filters = <({String value, String label})>[
    (value: 'ALL', label: 'Semua'),
    (value: 'PENDING', label: 'Menunggu'),
    (value: 'ACCEPTED', label: 'Diterima'),
    (value: 'COMPLETED', label: 'Selesai'),
  ];

  Future<void> _showReviewDialog(WaitRequestItem item) async {
    int rating = 5;
    final commentCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text('Ulas ${item.vendorBusinessName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Bagaimana pengalaman kamu menunggu di sini?',
                style: WorkspaceTheme.bodyMedium(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => rating = star),
                    tooltip: '$star bintang',
                    icon: Icon(
                      star <= rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: WorkspaceTheme.warning,
                      size: 32,
                    ),
                  );
                }),
              ),
              const SizedBox(height: WorkspaceTheme.gutterSm),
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
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );

    if (submitted == true && mounted) {
      try {
        await ref
            .read(extraRepositoryProvider)
            .createReview(
              vendorId: item.vendorId,
              waitRequestId: item.id,
              rating: rating,
              comment: commentCtrl.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Terima kasih atas ulasan Anda!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal mengirim ulasan: $e')));
        }
      }
    }
    commentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(buyerRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Aktivitas Permintaan')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(buyerRequestsProvider.notifier).load(),
        child: requestsAsync.when(
          loading: () => const LoadingView(message: 'Memuat aktivitas...'),
          error: (err, _) => ErrorState(
            title: 'Aktivitas belum bisa dimuat',
            description: 'Periksa koneksi lalu coba muat ulang.',
            onRetry: () => ref.read(buyerRequestsProvider.notifier).load(),
          ),
          data: (items) {
            final filtered = _filter == 'ALL'
                ? items
                : items.where((item) => item.status == _filter).toList();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterMd,
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterXl,
              ),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _filters
                        .map(
                          (filter) => Padding(
                            padding: const EdgeInsets.only(
                              right: WorkspaceTheme.gutterSm,
                            ),
                            child: DekatFilterChip(
                              label: filter.label,
                              selected: _filter == filter.value,
                              onSelected: (_) =>
                                  setState(() => _filter = filter.value),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterLg),
                if (items.isEmpty)
                  EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Belum ada riwayat permintaan tunggu',
                    description: 'Saat kamu meminta pedagang menunggu di satu titik, statusnya akan muncul di sini.',
                  )
                else if (filtered.isEmpty)
                  const EmptyState(
                    compact: true,
                    icon: Icons.filter_alt_off_outlined,
                    title: 'Tidak ada permintaan di filter ini',
                    description:
                        'Pilih filter Semua untuk melihat riwayat lain.',
                  )
                else
                  ...filtered.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(
                        bottom: WorkspaceTheme.gutterMd,
                      ),
                      child: _ActivityCard(
                        item: item,
                        onCancel: () => ref
                            .read(buyerRequestsProvider.notifier)
                            .cancel(item.id),
                        onComplete: () => ref
                            .read(buyerRequestsProvider.notifier)
                            .complete(item.id),
                        onReview: () => _showReviewDialog(item),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.item,
    required this.onCancel,
    required this.onComplete,
    required this.onReview,
  });

  final WaitRequestItem item;
  final VoidCallback onCancel;
  final VoidCallback onComplete;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      padding: const EdgeInsets.all(WorkspaceTheme.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.vendorBusinessName,
                  style: WorkspaceTheme.titleLarge(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: WorkspaceTheme.gutterSm),
              StatusPill.request(item.status),
            ],
          ),
          const SizedBox(height: WorkspaceTheme.gutterSm),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: AppFormatters.formatRelativeTime(item.createdAt),
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
                if (item.distanceMeters != null)
                  TextSpan(
                    text:
                        '  •  ${AppFormatters.formatDistance(item.distanceMeters)}',
                    style: WorkspaceTheme.monoSmall(
                      color: WorkspaceTheme.primary,
                    ),
                  ),
              ],
            ),
          ),
          if (item.note != null && item.note!.isNotEmpty) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(WorkspaceTheme.gutterMd),
              decoration: BoxDecoration(
                color: WorkspaceTheme.warmBand,
                borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.sticky_note_2_outlined,
                    size: 17,
                    color: WorkspaceTheme.textSecondary,
                  ),
                  const SizedBox(width: WorkspaceTheme.gutterSm),
                  Expanded(
                    child: Text(
                      item.note!,
                      style: WorkspaceTheme.bodyMedium(
                        color: WorkspaceTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (item.isPending || item.isAccepted || item.isCompleted) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            if (item.isPending)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WorkspaceTheme.danger,
                  ),
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Batalkan Permintaan'),
                ),
              ),
            if (item.isAccepted)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onComplete,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Tandai Selesai'),
                ),
              ),
            if (item.isCompleted)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onReview,
                  icon: const Icon(Icons.star_outline_rounded, size: 18),
                  label: const Text('Beri Ulasan'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
