import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('Lokasi Berjualan')),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 16),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'id.dekatin.mobile',
                ),
                if (vendor?.isActive == true)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: center,
                        width: 48,
                        height: 48,
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: AppTheme.accent,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  vendor?.isActive == true
                      ? 'Berbagi lokasi AKTIF (interval ${config.vendorLocationInterval.inSeconds} dtk)'
                      : 'Lokasi TIDAK dibagikan saat mode offline atau dijeda.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: vendor?.isActive == true
                        ? AppTheme.success
                        : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  loc != null
                      ? 'Terakhir dikirim: ${AppFormatters.formatRelativeTime(loc.locationUpdatedAt)} (${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)})'
                      : 'Belum ada koordinat yang dikirim pada sesi ini.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: vendor?.isActive == true
                      ? () => ref
                            .read(vendorDashboardProvider.notifier)
                            .sendCurrentLocation()
                      : null,
                  icon: const Icon(Icons.gps_fixed_rounded),
                  label: const Text('Kirim Lokasi Sekarang'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
