import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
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
              const SizedBox(height: 12),
              TextField(
                controller: startCtrl,
                decoration: const InputDecoration(
                  labelText: 'Jam Mulai (HH:MM)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: endCtrl,
                decoration: const InputDecoration(
                  labelText: 'Jam Selesai (HH:MM)',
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
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Gagal memuat jadwal: $err')),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.schedule_outlined,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Center(child: Text('Belum ada jadwal berjualan')),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final s = items[idx];
                return Card(
                  child: ListTile(
                    title: Text(
                      AppFormatters.dayOfWeekLabel(s.dayOfWeek),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${s.startTime} - ${s.endTime}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: s.isActive,
                          onChanged: (v) => ref
                              .read(vendorSchedulesProvider.notifier)
                              .toggleActive(s, v),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppTheme.danger,
                          ),
                          onPressed: () => ref
                              .read(vendorSchedulesProvider.notifier)
                              .remove(s.id),
                        ),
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
