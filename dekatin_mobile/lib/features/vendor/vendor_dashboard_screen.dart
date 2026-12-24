import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  ConsumerState<VendorDashboardScreen> createState() =>
      _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(vendorDashboardProvider.notifier).loadDashboard(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(vendorDashboardProvider);
    final requests = ref.watch(vendorRequestsProvider).value ?? const [];
    final pendingCount = requests.where((r) => r.isPending).length;
    final vendor = dash.vendor;

    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard Pedagang')),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(vendorDashboardProvider.notifier).loadDashboard();
          await ref.read(vendorRequestsProvider.notifier).load();
        },
        child: dash.isLoading && vendor == null
            ? const Center(child: CircularProgressIndicator())
            : vendor == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Profil pedagang belum tersedia.'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => context.push('/vendor/onboarding'),
                        child: const Text('Buat Profil Pedagang'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: vendor.isActive
                        ? AppTheme.primary
                        : vendor.isPaused
                        ? AppTheme.warning
                        : Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vendor.businessName,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: vendor.isOffline
                                  ? AppTheme.textPrimary
                                  : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Status: ${AppFormatters.availabilityLabel(vendor.availabilityStatus)}'
                            '${vendor.activeDurationSeconds != null ? ' • ${AppFormatters.formatDuration(vendor.activeDurationSeconds)}' : ''}',
                            style: TextStyle(
                              color: vendor.isOffline
                                  ? AppTheme.textSecondary
                                  : Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (!vendor.isActive)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: vendor.isOffline
                                    ? AppTheme.primary
                                    : Colors.white,
                                foregroundColor: vendor.isOffline
                                    ? Colors.white
                                    : AppTheme.warning,
                              ),
                              onPressed: dash.isActionBusy
                                  ? null
                                  : () => ref
                                        .read(vendorDashboardProvider.notifier)
                                        .startSelling(),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(
                                vendor.isPaused
                                    ? 'LANJUTKAN BERJUALAN'
                                    : 'MULAI BERJUALAN',
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Colors.white54,
                                      ),
                                    ),
                                    onPressed: dash.isActionBusy
                                        ? null
                                        : () => ref
                                              .read(
                                                vendorDashboardProvider
                                                    .notifier,
                                              )
                                              .pauseSelling(),
                                    icon: const Icon(Icons.pause_rounded),
                                    label: const Text('JEDA'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.danger,
                                    ),
                                    onPressed: dash.isActionBusy
                                        ? null
                                        : () => ref
                                              .read(
                                                vendorDashboardProvider
                                                    .notifier,
                                              )
                                              .stopSelling(),
                                    icon: const Icon(Icons.stop_rounded),
                                    label: const Text('BERHENTI'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (dash.statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dash.statusMessage!,
                      style: const TextStyle(color: AppTheme.primary),
                    ),
                  ],
                  if (dash.errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dash.errorMessage!,
                      style: const TextStyle(color: AppTheme.danger),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => context.go('/vendor/requests'),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Permintaan Masuk',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$pendingCount',
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Status Verifikasi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  vendor.verificationStatus,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Riwayat Sesi Berjualan',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (dash.sessions.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Belum ada riwayat sesi berjualan.'),
                      ),
                    )
                  else
                    ...dash.sessions.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.history_rounded),
                            title: Text('Sesi ${s.status}'),
                            subtitle: Text(
                              'Mulai ${AppFormatters.formatRelativeTime(s.startedAt)}',
                            ),
                            trailing: Text(
                              AppFormatters.formatDuration(s.durationSeconds),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
