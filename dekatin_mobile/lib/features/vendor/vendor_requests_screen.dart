import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorRequestsScreen extends ConsumerWidget {
  const VendorRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(vendorRequestsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Permintaan Pembeli')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(vendorRequestsProvider.notifier).load(),
        child: requestsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) =>
              Center(child: Text('Gagal memuat permintaan: $err')),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.inbox_outlined,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Center(child: Text('Belum ada permintaan "Tunggu di Sini"')),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final item = items[idx];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.buyerName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            Chip(
                              label: Text(
                                AppFormatters.requestStatusLabel(item.status),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${AppFormatters.formatRelativeTime(item.createdAt)}'
                          '${item.distanceMeters != null ? ' • Jarak ${AppFormatters.formatDistance(item.distanceMeters)}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        if (item.note != null && item.note!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Catatan: ${item.note}'),
                        ],
                        if (item.isPending) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => ref
                                      .read(vendorRequestsProvider.notifier)
                                      .reject(item.id),
                                  child: const Text('Tolak'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => ref
                                      .read(vendorRequestsProvider.notifier)
                                      .accept(item.id),
                                  child: const Text('Terima'),
                                ),
                              ),
                            ],
                          ),
                        ] else if (item.isAccepted) ...[
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => ref
                                .read(vendorRequestsProvider.notifier)
                                .complete(item.id),
                            child: const Text('Tandai Selesai'),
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
