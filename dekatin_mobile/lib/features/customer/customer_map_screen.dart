import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

const _radiusOptions = <double>[500, 1000, 3000, 5000];

class CustomerMapScreen extends ConsumerStatefulWidget {
  const CustomerMapScreen({super.key});

  @override
  ConsumerState<CustomerMapScreen> createState() => _CustomerMapScreenState();
}

class _CustomerMapScreenState extends ConsumerState<CustomerMapScreen> {
  final _mapController = MapController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(nearbyDiscoveryProvider.notifier).locateAndLoad(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final discovery = ref.watch(nearbyDiscoveryProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final vendors = discovery.filteredVendors;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: discovery.center,
              initialZoom: 15.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'id.dekatin.mobile',
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: discovery.center,
                    radius: discovery.radiusMeters,
                    useRadiusInMeter: true,
                    color: AppTheme.primary.withValues(alpha: 0.10),
                    borderColor: AppTheme.primary.withValues(alpha: 0.45),
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: discovery.center,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: AppTheme.primary,
                      size: 32,
                    ),
                  ),
                  ...vendors.map(
                    (vendor) => Marker(
                      point: LatLng(vendor.latitude, vendor.longitude),
                      width: 110,
                      height: 60,
                      child: GestureDetector(
                        onTap: () =>
                            context.push('/vendor-detail/${vendor.vendorId}'),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Text(
                                vendor.businessName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.storefront_rounded,
                              color: vendor.locationStatus == 'FRESH'
                                  ? AppTheme.accent
                                  : AppTheme.warning,
                              size: 30,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    onChanged: ref
                        .read(nearbyDiscoveryProvider.notifier)
                        .setSearchQuery,
                    decoration: const InputDecoration(
                      hintText: 'Cari pedagang atau kategori...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ..._radiusOptions.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(AppFormatters.formatDistance(r)),
                              selected: discovery.radiusMeters == r,
                              onSelected: (_) => ref
                                  .read(nearbyDiscoveryProvider.notifier)
                                  .setRadius(r),
                            ),
                          ),
                        ),
                        categoriesAsync.maybeWhen(
                          data: (cats) => Row(
                            children: cats
                                .map(
                                  (cat) => Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: FilterChip(
                                      label: Text(cat.name),
                                      selected:
                                          discovery.selectedCategoryId ==
                                          cat.id,
                                      onSelected: (_) => ref
                                          .read(
                                            nearbyDiscoveryProvider.notifier,
                                          )
                                          .setCategory(cat.id),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          orElse: () => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 185,
            child: FloatingActionButton.small(
              heroTag: 'locate_me',
              onPressed: () async {
                await ref
                    .read(nearbyDiscoveryProvider.notifier)
                    .locateAndLoad();
                final updated = ref.read(nearbyDiscoveryProvider);
                _mapController.move(updated.center, 15.5);
              },
              child: const Icon(Icons.gps_fixed_rounded),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 170,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text(
                      '${vendors.length} pedagang aktif ditemukan',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    child: vendors.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada pedagang aktif di area ini.',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          )
                        : ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            itemCount: vendors.length,
                            itemBuilder: (context, idx) {
                              final v = vendors[idx];
                              return SizedBox(
                                width: 220,
                                child: Card(
                                  margin: const EdgeInsets.only(right: 10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => context.push(
                                      '/vendor-detail/${v.vendorId}',
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            v.businessName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            AppFormatters.formatDistance(
                                              v.distanceMeters,
                                            ),
                                            style: const TextStyle(
                                              color: AppTheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Update ${AppFormatters.formatRelativeTime(v.locationUpdatedAt)}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
