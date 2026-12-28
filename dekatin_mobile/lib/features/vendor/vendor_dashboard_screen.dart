import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/radar_hud_widgets.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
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

  Future<void> _confirmStopSelling() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hentikan mode berjualan?'),
        content: const Text(
          'Lokasi kamu akan berhenti dibagikan dan pembeli tidak bisa menemukanmu sampai kamu mulai berjualan lagi.',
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
            child: const Text('Berhenti'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(vendorDashboardProvider.notifier).stopSelling();
    }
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
            ? const LoadingView(message: 'Memuat dashboard...')
            : vendor == null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(WorkspaceTheme.pageMargin),
                children: [
                  const SizedBox(height: 64),
                  EmptyState(
                    icon: Icons.storefront_outlined,
                    title: 'Profil pedagang belum tersedia',
                    description: 'Lengkapi profil usaha dulu supaya pembeli bisa mengenali daganganmu.',
                    actionLabel: 'Buat Profil Pedagang',
                    actionIcon: Icons.add_business_rounded,
                    onAction: () => context.push('/vendor/onboarding'),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  WorkspaceTheme.pageMargin,
                  WorkspaceTheme.gutterSm,
                  WorkspaceTheme.pageMargin,
                  WorkspaceTheme.gutterXl,
                ),
                children: [
                  _SellingStatusCard(
                    vendor: vendor,
                    isBusy: dash.isActionBusy,
                    onStart: () => ref
                        .read(vendorDashboardProvider.notifier)
                        .startSelling(),
                    onPause: () => ref
                        .read(vendorDashboardProvider.notifier)
                        .pauseSelling(),
                    onStop: _confirmStopSelling,
                  ),
                  if (dash.statusMessage != null) ...[
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    InfoBanner(
                      message: dash.statusMessage!,
                      tone: InfoBannerTone.success,
                    ),
                  ],
                  if (dash.errorMessage != null) ...[
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    InfoBanner(
                      message: dash.errorMessage!,
                      tone: InfoBannerTone.danger,
                    ),
                  ],
                  const SizedBox(height: WorkspaceTheme.gutterLg),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricCard(
                          icon: Icons.notifications_active_outlined,
                          label: 'Permintaan masuk',
                          value: '$pendingCount',
                          valueColor: WorkspaceTheme.primary,
                          accentBadge: true,
                          onTap: () => context.go('/vendor/requests'),
                        ),
                      ),
                      const SizedBox(width: WorkspaceTheme.gutterMd),
                      Expanded(
                        child: _MetricCard(
                          icon: Icons.verified_outlined,
                          label: 'Status verifikasi',
                          value: _verificationLabel(vendor.verificationStatus),
                          valueColor: WorkspaceTheme.textPrimary,
                          compactValue: true,
                        ),
                      ),
                    ],
                  ),
                  if (vendor.averageRating != null) ...[
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    DekatCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: WorkspaceTheme.gutterLg,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: WorkspaceTheme.warningContainer,
                              borderRadius: BorderRadius.circular(
                                WorkspaceTheme.radiusMd,
                              ),
                            ),
                            child: const Icon(
                              Icons.star_rounded,
                              size: 20,
                              color: WorkspaceTheme.warning,
                            ),
                          ),
                          const SizedBox(width: WorkspaceTheme.gutterMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rating pembeli',
                                  style: WorkspaceTheme.bodySmall(
                                    color: WorkspaceTheme.textSecondary,
                                  ),
                                ),
                                Text(
                                  '${vendor.averageRating!.toStringAsFixed(1)} dari ${vendor.reviewCount} ulasan',
                                  style: WorkspaceTheme.titleMedium(
                                    color: WorkspaceTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: WorkspaceTheme.gutterXl),
                  SectionHeader(
                    title: 'Riwayat sesi berjualan',
                    subtitle: dash.sessions.isEmpty
                        ? null
                        : '${dash.sessions.length} sesi terakhir',
                  ),
                  const SizedBox(height: WorkspaceTheme.gutterMd),
                  if (dash.sessions.isEmpty)
                    const _EmptySessions()
                  else
                    ...dash.sessions.map(
                      (session) => Padding(
                        padding: const EdgeInsets.only(
                          bottom: WorkspaceTheme.gutterMd,
                        ),
                        child: _SessionCard(session: session),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  String _verificationLabel(String status) {
    return switch (status) {
      'VERIFIED' => 'Terverifikasi',
      'PENDING' => 'Menunggu verifikasi',
      'REJECTED' => 'Ditolak',
      'SUSPENDED' => 'Ditangguhkan',
      _ => status,
    };
  }
}

class _SellingStatusCard extends StatelessWidget {
  const _SellingStatusCard({
    required this.vendor,
    required this.isBusy,
    required this.onStart,
    required this.onPause,
    required this.onStop,
  });

  final VendorProfile vendor;
  final bool isBusy;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final isActive = vendor.isActive;
    final isPaused = vendor.isPaused;
    final foreground = isActive
        ? WorkspaceTheme.onPrimary
        : isPaused
        ? WorkspaceTheme.onWarningContainer
        : WorkspaceTheme.textPrimary;
    final secondary = isActive
        ? WorkspaceTheme.onPrimaryContainer
        : isPaused
        ? WorkspaceTheme.onWarningContainer
        : WorkspaceTheme.textSecondary;
    final background = isActive
        ? WorkspaceTheme.primary
        : isPaused
        ? WorkspaceTheme.warningContainer
        : WorkspaceTheme.surfaceContainerLowest;
    final border = isActive
        ? WorkspaceTheme.primaryContainer
        : isPaused
        ? WorkspaceTheme.warning.withValues(alpha: 0.4)
        : WorkspaceTheme.outlineVariant;

    return DekatCard(
      backgroundColor: background,
      borderColor: border,
      radius: 26,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isActive) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: WorkspaceTheme.lime,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  'STATUS BERJUALAN',
                  style: WorkspaceTheme.labelSmall(color: secondary)
                      .copyWith(letterSpacing: 1),
                ),
              ),
              StatusPill.availability(vendor.availabilityStatus),
            ],
          ),
          const SizedBox(height: WorkspaceTheme.gutterSm),
          Text(
            vendor.businessName,
            style: WorkspaceTheme.headlineMobile(color: foreground)
                .copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: WorkspaceTheme.gutterXs),
          Text(
            isActive
                ? 'Lokasi kamu sedang dibagikan ke pembeli sekitar'
                : isPaused
                ? 'Berjualan dijeda sementara. Lokasi tidak dibagikan.'
                : 'Mode offline. Mulai berjualan untuk membagikan lokasi.',
            style: WorkspaceTheme.bodyMedium(color: secondary),
          ),
          if (isActive) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            SignalProgressBar(
              value: 0.85,
              height: 4.5,
              trackColor: Colors.white.withValues(alpha: 0.16),
              trailingLabel: vendor.activeDurationSeconds != null
                  ? AppFormatters.formatDuration(vendor.activeDurationSeconds)
                  : 'LIVE',
              labelColor: WorkspaceTheme.onPrimaryContainer,
            ),
          ],
          const SizedBox(height: WorkspaceTheme.gutterLg),
          if (!isActive)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isBusy ? null : onStart,
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(
                  isPaused ? 'Lanjutkan Berjualan' : 'Mulai Berjualan',
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WorkspaceTheme.onPrimary,
                      backgroundColor: Colors.transparent,
                      side: const BorderSide(
                        color: WorkspaceTheme.onPrimaryContainer,
                      ),
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: isBusy ? null : onPause,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('Jeda'),
                  ),
                ),
                const SizedBox(width: WorkspaceTheme.gutterMd),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor: WorkspaceTheme.danger,
                      foregroundColor: WorkspaceTheme.onPrimary,
                    ),
                    onPressed: isBusy ? null : onStop,
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Berhenti'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
    this.onTap,
    this.compactValue = false,
    this.accentBadge = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;
  final VoidCallback? onTap;
  final bool compactValue;
  final bool accentBadge;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accentBadge
                      ? WorkspaceTheme.limeSoft
                      : WorkspaceTheme.warmBand,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: accentBadge
                      ? WorkspaceTheme.limeInk
                      : WorkspaceTheme.primary,
                ),
              ),
              const Spacer(),
              if (onTap != null)
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: WorkspaceTheme.textMuted,
                ),
            ],
          ),
          const SizedBox(height: WorkspaceTheme.gutterSm),
          Text(
            label,
            style: WorkspaceTheme.bodySmall(
              color: WorkspaceTheme.textSecondary,
            ),
          ),
          const SizedBox(height: WorkspaceTheme.gutterXs),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: compactValue
                ? WorkspaceTheme.titleMedium(color: valueColor)
                : WorkspaceTheme.monoLarge(color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final VendorSession session;

  @override
  Widget build(BuildContext context) {
    final label = switch (session.status) {
      'ACTIVE' => 'Sesi sedang berlangsung',
      'ENDED' || 'COMPLETED' => 'Sesi selesai',
      _ => 'Sesi ${session.status}',
    };
    return DekatCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: WorkspaceTheme.warmBand,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: const Icon(
              Icons.history_rounded,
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
                  label,
                  style: WorkspaceTheme.titleMedium(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Mulai ${AppFormatters.formatRelativeTime(session.startedAt)}',
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterSm),
          Text(
            AppFormatters.formatDuration(session.durationSeconds),
            style: WorkspaceTheme.monoSmall(color: WorkspaceTheme.primary)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmptySessions extends StatelessWidget {
  const _EmptySessions();

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: WorkspaceTheme.warmBand,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: const Icon(
              Icons.schedule_outlined,
              size: 19,
              color: WorkspaceTheme.primary,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Text(
              'Belum ada riwayat sesi berjualan. Sesi pertamamu akan muncul setelah mulai berjualan.',
              style: WorkspaceTheme.bodyMedium(
                color: WorkspaceTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
