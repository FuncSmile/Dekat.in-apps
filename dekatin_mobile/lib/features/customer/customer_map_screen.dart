import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/map_bottom_sheet.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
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

  Future<void> _locateMe() async {
    await ref.read(nearbyDiscoveryProvider.notifier).locateAndLoad();
    final updated = ref.read(nearbyDiscoveryProvider);
    _mapController.move(updated.center, 15.5);
  }

  @override
  Widget build(BuildContext context) {
    final discovery = ref.watch(nearbyDiscoveryProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final vendors = discovery.filteredVendors;
    final trayHeight = (MediaQuery.sizeOf(context).height * 0.27).clamp(
      210.0,
      244.0,
    );
    final trayListHeight = trayHeight - 72;

    return Scaffold(
      backgroundColor: WorkspaceTheme.surface,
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
                    color: WorkspaceTheme.primary.withValues(alpha: 0.08),
                    borderColor: WorkspaceTheme.primary.withValues(alpha: 0.38),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: discovery.center,
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: WorkspaceTheme.surfaceContainerLowest,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: WorkspaceTheme.primary,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: WorkspaceTheme.primary,
                        size: 22,
                      ),
                    ),
                  ),
                  ...vendors.map(
                    (vendor) => Marker(
                      point: LatLng(vendor.latitude, vendor.longitude),
                      width: 128,
                      height: 76,
                      child: _VendorMapMarker(
                        vendor: vendor,
                        onTap: () =>
                            context.push('/vendor-detail/${vendor.vendorId}'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterMd,
                WorkspaceTheme.pageMargin,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SearchPill(
                    onChanged: ref
                        .read(nearbyDiscoveryProvider.notifier)
                        .setSearchQuery,
                  ),
                  const SizedBox(height: WorkspaceTheme.gutterSm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ..._radiusOptions.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(
                              right: WorkspaceTheme.gutterSm,
                            ),
                            child: DekatFilterChip(
                              label: AppFormatters.formatDistance(r),
                              selected: discovery.radiusMeters == r,
                              onSelected: (_) => ref
                                  .read(nearbyDiscoveryProvider.notifier)
                                  .setRadius(r),
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 24,
                          margin: const EdgeInsets.only(
                            right: WorkspaceTheme.gutterSm,
                          ),
                          color: WorkspaceTheme.outlineVariant,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(
                            right: WorkspaceTheme.gutterSm,
                          ),
                          child: DekatFilterChip(
                            label: 'Semua',
                            selected: discovery.selectedCategoryId == null,
                            onSelected: (_) => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .setCategory(null),
                          ),
                        ),
                        categoriesAsync.maybeWhen(
                          data: (cats) => Row(
                            children: cats
                                .map(
                                  (cat) => Padding(
                                    padding: const EdgeInsets.only(
                                      right: WorkspaceTheme.gutterSm,
                                    ),
                                    child: DekatFilterChip(
                                      label: cat.name,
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
            right: WorkspaceTheme.pageMargin,
            bottom: trayHeight + WorkspaceTheme.gutterMd,
            child: FloatingActionButton(
              heroTag: 'locate_me',
              tooltip: 'Lokasi saya',
              backgroundColor: WorkspaceTheme.surfaceContainerLowest,
              foregroundColor: WorkspaceTheme.primary,
              elevation: 2,
              highlightElevation: 4,
              shape: const CircleBorder(
                side: BorderSide(color: WorkspaceTheme.outlineVariant),
              ),
              onPressed: _locateMe,
              child: const Icon(Icons.gps_fixed_rounded),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: trayHeight,
              child: MapBottomSheet(
                padding: const EdgeInsets.fromLTRB(
                  WorkspaceTheme.pageMargin,
                  0,
                  WorkspaceTheme.pageMargin,
                  14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${vendors.length} pedagang aktif ditemukan',
                            style: WorkspaceTheme.titleMedium(
                              color: WorkspaceTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (discovery.isLoading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else if (discovery.errorMessage != null &&
                            vendors.isEmpty)
                          TextButton(
                            onPressed: () => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .loadNearby(),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Coba lagi'),
                          ),
                      ],
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterSm),
                    SizedBox(
                      height: trayListHeight,
                      child: vendors.isEmpty
                          ? _EmptyTray(
                              isLoading: discovery.isLoading,
                              hasError: discovery.errorMessage != null,
                            )
                          : ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: vendors.length,
                              itemBuilder: (context, idx) {
                                final vendor = vendors[idx];
                                return SizedBox(
                                  width: 244,
                                  child: DekatCard(
                                    margin: const EdgeInsets.only(right: 10),
                                    padding: const EdgeInsets.all(13),
                                    onTap: () => context.push(
                                      '/vendor-detail/${vendor.vendorId}',
                                    ),
                                    child: _VendorPreviewCard(vendor: vendor),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari pedagang atau kategori...',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: WorkspaceTheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
          borderSide: const BorderSide(color: WorkspaceTheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
          borderSide: const BorderSide(color: WorkspaceTheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(WorkspaceTheme.radiusFull),
          borderSide: const BorderSide(
            color: WorkspaceTheme.primary,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _VendorMapMarker extends StatelessWidget {
  const _VendorMapMarker({required this.vendor, required this.onTap});

  final NearbyVendor vendor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFresh = vendor.locationStatus == 'FRESH';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 118),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: WorkspaceTheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WorkspaceTheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              vendor.businessName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: WorkspaceTheme.labelSmall(
                color: WorkspaceTheme.textPrimary,
              ).copyWith(fontSize: 10),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isFresh ? WorkspaceTheme.accent : WorkspaceTheme.warning,
              shape: BoxShape.circle,
              border: Border.all(
                color: WorkspaceTheme.surfaceContainerLowest,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.storefront_rounded,
              size: 18,
              color: WorkspaceTheme.onAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorPreviewCard extends StatelessWidget {
  const _VendorPreviewCard({required this.vendor});

  final NearbyVendor vendor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            const WorkspaceAvatar(radius: 19, icon: Icons.storefront_rounded),
            const SizedBox(width: WorkspaceTheme.gutterSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vendor.businessName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: WorkspaceTheme.titleMedium(
                      color: WorkspaceTheme.textPrimary,
                    ),
                  ),
                  Text(
                    vendor.categoryName.isEmpty
                        ? 'Pedagang keliling'
                        : vendor.categoryName,
                    maxLines: 1,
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
        const SizedBox(height: WorkspaceTheme.gutterSm),
        Row(
          children: [
            Text(
              AppFormatters.formatDistance(vendor.distanceMeters),
              style: WorkspaceTheme.monoSmall(color: WorkspaceTheme.primary)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            StatusPill.freshness(vendor.locationStatus),
          ],
        ),
        const SizedBox(height: WorkspaceTheme.gutterXs),
        Text(
          'Update ${AppFormatters.formatRelativeTime(vendor.locationUpdatedAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: WorkspaceTheme.bodySmall(color: WorkspaceTheme.textMuted),
        ),
      ],
    );
  }
}

class _EmptyTray extends StatelessWidget {
  const _EmptyTray({required this.isLoading, this.hasError = false});

  final bool isLoading;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Text(
            'Mencari pedagang di area ini...',
            style: WorkspaceTheme.bodyMedium(
              color: WorkspaceTheme.textSecondary,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: hasError
                ? WorkspaceTheme.dangerContainer
                : WorkspaceTheme.warmBand,
            shape: BoxShape.circle,
          ),
          child: Icon(
            hasError ? Icons.wifi_off_rounded : Icons.storefront_outlined,
            color: hasError ? WorkspaceTheme.danger : WorkspaceTheme.primary,
            size: 22,
          ),
        ),
        const SizedBox(width: WorkspaceTheme.gutterMd),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasError
                    ? 'Data pedagang belum bisa dimuat'
                    : 'Belum ada pedagang aktif',
                style: WorkspaceTheme.titleMedium(
                  color: WorkspaceTheme.textPrimary,
                ),
              ),
              Text(
                hasError
                    ? 'Periksa koneksi internet lalu tekan Coba lagi.'
                    : 'Coba perbesar radius atau ubah kategori dagangan.',
                style: WorkspaceTheme.bodySmall(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
