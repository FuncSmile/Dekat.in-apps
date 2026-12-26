import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/map_bottom_sheet.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorLocationScreen extends ConsumerWidget {
  const VendorLocationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(vendorDashboardProvider);
    final config = ref.watch(appConfigProvider);
    final vendor = dash.vendor;
    final loc = dash.lastLocation;

    final center = loc != null
        ? LatLng(loc.latitude, loc.longitude)
        : LatLng(config.defaultLatitude, config.defaultLongitude);
    final isActive = vendor?.isActive == true;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi Berjualan')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(initialCenter: center, initialZoom: 16),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'id.dekatin.mobile',
                    ),
                    if (isActive)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: center,
                            width: 72,
                            height: 72,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: WorkspaceTheme.accent.withValues(
                                      alpha: 0.16,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: WorkspaceTheme.accent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          WorkspaceTheme.surfaceContainerLowest,
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.2,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.storefront_rounded,
                                    color: WorkspaceTheme.onAccent,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                Positioned(
                  left: WorkspaceTheme.pageMargin,
                  right: WorkspaceTheme.pageMargin,
                  top: WorkspaceTheme.gutterMd,
                  child: _LocationStatusBanner(
                    vendorExists: vendor != null,
                    isActive: isActive,
                    isPaused: vendor?.isPaused == true,
                  ),
                ),
              ],
            ),
          ),
          MapBottomSheet(
            padding: EdgeInsets.fromLTRB(
              WorkspaceTheme.pageMargin,
              0,
              WorkspaceTheme.pageMargin,
              WorkspaceTheme.gutterLg + bottomInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Status GPS',
                        style: WorkspaceTheme.titleMedium(
                          color: WorkspaceTheme.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      'Interval ${config.vendorLocationInterval.inSeconds} dtk',
                      style: WorkspaceTheme.monoSmall(
                        color: WorkspaceTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: WorkspaceTheme.gutterMd),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WorkspaceTheme.warmBand,
                    borderRadius: BorderRadius.circular(
                      WorkspaceTheme.radiusMd,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            loc != null
                                ? Icons.my_location_rounded
                                : Icons.location_off_outlined,
                            size: 18,
                            color: WorkspaceTheme.primary,
                          ),
                          const SizedBox(width: WorkspaceTheme.gutterSm),
                          Expanded(
                            child: Text(
                              loc != null
                                  ? 'Terakhir dikirim ${AppFormatters.formatRelativeTime(loc.locationUpdatedAt)}'
                                  : 'Belum ada koordinat yang dikirim pada sesi ini.',
                              style: WorkspaceTheme.bodyMedium(
                                color: WorkspaceTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (loc != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}',
                          style: WorkspaceTheme.monoSmall(
                            color: WorkspaceTheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (vendor == null) ...[
                  const SizedBox(height: WorkspaceTheme.gutterMd),
                  const InfoBanner(
                    message: 'Profil pedagang belum tersedia. Lengkapi profil dulu untuk mulai berbagi lokasi.',
                    tone: InfoBannerTone.warning,
                  ),
                  const SizedBox(height: WorkspaceTheme.gutterLg),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/vendor/onboarding'),
                    icon: const Icon(Icons.add_business_rounded, size: 18),
                    label: const Text('Lengkapi Profil Pedagang'),
                  ),
                ] else if (isActive) ...[
                  const SizedBox(height: WorkspaceTheme.gutterLg),
                  FilledButton.icon(
                    onPressed: () => ref
                        .read(vendorDashboardProvider.notifier)
                        .sendCurrentLocation(),
                    icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                    label: const Text('Kirim Lokasi Sekarang'),
                  ),
                ] else ...[
                  const SizedBox(height: WorkspaceTheme.gutterMd),
                  InfoBanner(
                    message: vendor.isPaused
                        ? 'Lokasi tidak dibagikan saat berjualan dijeda. Lanjutkan dari Dashboard untuk berbagi lagi.'
                        : 'Lokasi hanya dibagikan saat mode berjualan aktif. Mulai dari Dashboard saat siap berjualan.',
                    tone: InfoBannerTone.warning,
                  ),
                  const SizedBox(height: WorkspaceTheme.gutterLg),
                  FilledButton.icon(
                    onPressed: () => context.go('/vendor/dashboard'),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      vendor.isPaused
                          ? 'Lanjutkan di Dashboard'
                          : 'Mulai di Dashboard',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationStatusBanner extends StatelessWidget {
  const _LocationStatusBanner({
    required this.vendorExists,
    required this.isActive,
    required this.isPaused,
  });

  final bool vendorExists;
  final bool isActive;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final active = vendorExists && isActive;
    final title = !vendorExists
        ? 'Profil pedagang belum tersedia'
        : active
        ? 'Lokasi sedang dibagikan'
        : isPaused
        ? 'Lokasi dijeda'
        : 'Lokasi tidak dibagikan';
    final subtitle = active
        ? 'Pembeli dalam radius dapat melihat posisimu.'
        : 'Aktifkan mode berjualan untuk mulai berbagi lokasi.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: WorkspaceTheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
        border: Border.all(color: WorkspaceTheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: active
                  ? WorkspaceTheme.successContainer
                  : WorkspaceTheme.warningContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              active ? Icons.location_on_rounded : Icons.location_off_outlined,
              size: 18,
              color: active ? WorkspaceTheme.success : WorkspaceTheme.warning,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: WorkspaceTheme.titleMedium(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.textSecondary,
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
