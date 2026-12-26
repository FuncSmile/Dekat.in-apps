import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorRequestsScreen extends ConsumerStatefulWidget {
  const VendorRequestsScreen({super.key});

  @override
  ConsumerState<VendorRequestsScreen> createState() =>
      _VendorRequestsScreenState();
}

class _VendorRequestsScreenState extends ConsumerState<VendorRequestsScreen> {
  String _filter = 'ALL';

  static const _filters = <({String value, String label})>[
    (value: 'ALL', label: 'Semua'),
    (value: 'PENDING', label: 'Menunggu'),
    (value: 'ACCEPTED', label: 'Diterima'),
    (value: 'COMPLETED', label: 'Selesai'),
  ];

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(vendorRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Permintaan Pembeli')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(vendorRequestsProvider.notifier).load(),
        child: requestsAsync.when(
          loading: () => const LoadingView(message: 'Memuat permintaan...'),
          error: (err, _) => ErrorState(
            title: 'Permintaan belum bisa dimuat',
            description: 'Periksa koneksi lalu coba muat ulang.',
            onRetry: () => ref.read(vendorRequestsProvider.notifier).load(),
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
                  const EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'Belum ada permintaan "Tunggu di Sini"',
                    description: 'Saat pembeli meminta kamu menunggu di titik tertentu, permintaannya akan muncul di sini.',
                  )
                else if (filtered.isEmpty)
                  const EmptyState(
                    compact: true,
                    icon: Icons.filter_alt_off_outlined,
                    title: 'Tidak ada permintaan di filter ini',
                    description:
                        'Pilih filter Semua untuk melihat permintaan lain.',
                  )
                else
                  ...filtered.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(
                        bottom: WorkspaceTheme.gutterMd,
                      ),
                      child: _RequestCard(
                        item: item,
                        onReject: () => ref
                            .read(vendorRequestsProvider.notifier)
                            .reject(item.id),
                        onAccept: () => ref
                            .read(vendorRequestsProvider.notifier)
                            .accept(item.id),
                        onComplete: () => ref
                            .read(vendorRequestsProvider.notifier)
                            .complete(item.id),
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

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.item,
    required this.onReject,
    required this.onAccept,
    required this.onComplete,
  });

  final WaitRequestItem item;
  final VoidCallback onReject;
  final VoidCallback onAccept;
  final VoidCallback onComplete;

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
                  item.buyerName,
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
          if (item.isPending) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WorkspaceTheme.danger,
                    ),
                    onPressed: onReject,
                    child: const Text('Tolak'),
                  ),
                ),
                const SizedBox(width: WorkspaceTheme.gutterMd),
                Expanded(
                  child: FilledButton(
                    onPressed: onAccept,
                    child: const Text('Terima'),
                  ),
                ),
              ],
            ),
          ] else if (item.isAccepted) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onComplete,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Tandai Selesai'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
