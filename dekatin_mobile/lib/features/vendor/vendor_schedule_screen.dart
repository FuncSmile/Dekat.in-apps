import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorScheduleScreen extends ConsumerWidget {
  const VendorScheduleScreen({super.key});

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    int day = 1;
    final startCtrl = TextEditingController(text: '06:00');
    final endCtrl = TextEditingController(text: '11:00');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('Tambah Jadwal Berjualan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: day,
                decoration: const InputDecoration(labelText: 'Hari'),
                items: List.generate(
                  7,
                  (d) => DropdownMenuItem(
                    value: d,
                    child: Text(AppFormatters.dayOfWeekLabel(d)),
                  ),
                ),
                onChanged: (v) {
                  if (v != null) setDialogState(() => day = v);
                },
              ),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              TextField(
                controller: startCtrl,
                keyboardType: TextInputType.datetime,
                decoration: const InputDecoration(
                  labelText: 'Jam Mulai',
                  hintText: '06:00',
                  helperText: 'Format 24 jam (HH:MM)',
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              TextField(
                controller: endCtrl,
                keyboardType: TextInputType.datetime,
                decoration: const InputDecoration(
                  labelText: 'Jam Selesai',
                  hintText: '11:00',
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      try {
        await ref
            .read(vendorSchedulesProvider.notifier)
            .create(
              dayOfWeek: day,
              startTime: startCtrl.text.trim(),
              endTime: endCtrl.text.trim(),
            );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal menyimpan jadwal: $e')));
        }
      }
    }
    startCtrl.dispose();
    endCtrl.dispose();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    VendorScheduleItem schedule,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus jadwal?'),
        content: Text(
          'Jadwal ${AppFormatters.dayOfWeekLabel(schedule.dayOfWeek)} ${schedule.startTime} - ${schedule.endTime} akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              backgroundColor: WorkspaceTheme.danger,
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(vendorSchedulesProvider.notifier).remove(schedule.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedulesAsync = ref.watch(vendorSchedulesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Berjualan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddDialog(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Jadwal'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(vendorSchedulesProvider.notifier).load(),
        child: schedulesAsync.when(
          loading: () => const LoadingView(message: 'Memuat jadwal...'),
          error: (err, _) => ErrorState(
            title: 'Jadwal belum bisa dimuat',
            description: 'Periksa koneksi lalu coba muat ulang.',
            onRetry: () => ref.read(vendorSchedulesProvider.notifier).load(),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(WorkspaceTheme.pageMargin),
                children: [
                  const SizedBox(height: 56),
                  EmptyState(
                    icon: Icons.schedule_outlined,
                    title: 'Belum ada jadwal berjualan',
                    description: 'Tambahkan jam biasa kamu berjualan agar pembeli tahu kapan bisa mencari daganganmu.',
                    actionLabel: 'Tambah Jadwal',
                    actionIcon: Icons.add_rounded,
                    onAction: () => _showAddDialog(context, ref),
                  ),
                ],
              );
            }

            final sorted = [...items]
              ..sort((a, b) {
                final dayCompare = a.dayOfWeek.compareTo(b.dayOfWeek);
                if (dayCompare != 0) return dayCompare;
                return a.startTime.compareTo(b.startTime);
              });

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterMd,
                WorkspaceTheme.pageMargin,
                104,
              ),
              itemCount: sorted.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: WorkspaceTheme.gutterMd),
              itemBuilder: (context, idx) {
                final schedule = sorted[idx];
                return _ScheduleCard(
                  schedule: schedule,
                  onToggle: (value) => ref
                      .read(vendorSchedulesProvider.notifier)
                      .toggleActive(schedule, value),
                  onDelete: () => _confirmDelete(context, ref, schedule),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.schedule,
    required this.onToggle,
    required this.onDelete,
  });

  final VendorScheduleItem schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: WorkspaceTheme.warmBand,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
              size: 19,
              color: WorkspaceTheme.primary,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppFormatters.dayOfWeekLabel(schedule.dayOfWeek),
                  style: WorkspaceTheme.titleMedium(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${schedule.startTime} - ${schedule.endTime}',
                  style: WorkspaceTheme.monoSmall(
                    color: WorkspaceTheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  schedule.isActive ? 'Aktif' : 'Nonaktif',
                  style: WorkspaceTheme.bodySmall(
                    color: schedule.isActive
                        ? WorkspaceTheme.success
                        : WorkspaceTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: schedule.isActive, onChanged: onToggle),
          IconButton(
            tooltip: 'Hapus jadwal',
            onPressed: onDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: WorkspaceTheme.danger,
            ),
          ),
        ],
      ),
    );
  }
}
