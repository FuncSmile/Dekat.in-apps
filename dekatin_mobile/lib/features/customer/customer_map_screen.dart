import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/radar_hud_widgets.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

const _radiusOptions = <double>[500, 1000, 3000, 5000];

String _compactRadiusLabel(double meters) {
  if (meters >= 1000) {
    final km = meters / 1000;
    return km == km.roundToDouble() ? '${km.toInt()}km' : '${km.toStringAsFixed(1)}km';
  }
  return '${meters.toInt()}m';
}

class CustomerMapScreen extends ConsumerStatefulWidget {
  const CustomerMapScreen({super.key});

  @override
  ConsumerState<CustomerMapScreen> createState() => _CustomerMapScreenState();
}

class _CustomerMapScreenState extends ConsumerState<CustomerMapScreen> {
  final _mapController = MapController();
  bool _sheetExpanded = false;
  bool _showSearch = false;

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
    final screenH = MediaQuery.sizeOf(context).height;
    final collapsedHeight = (screenH * 0.31).clamp(228.0, 276.0);
    final expandedHeight = (screenH * 0.56).clamp(340.0, 480.0);
    final sheetHeight = _sheetExpanded ? expandedHeight : collapsedHeight;
    final radarCoverage = vendors.isEmpty
        ? 0.0
        : (vendors.where((v) => v.locationStatus == 'FRESH').length /
                vendors.length)
            .clamp(0.15, 1.0);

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
              const MonochromeMapTileLayer(),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: discovery.center,
                    radius: discovery.radiusMeters,
                    useRadiusInMeter: true,
                    color: WorkspaceTheme.lime.withValues(alpha: 0.14),
                    borderColor: WorkspaceTheme.limeInk.withValues(alpha: 0.45),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: discovery.center,
                    width: 48,
                    height: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: WorkspaceTheme.lime.withValues(alpha: 0.25),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: WorkspaceTheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: WorkspaceTheme.lime,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.24),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ...vendors.map(
                    (vendor) => Marker(
                      point: LatLng(vendor.latitude, vendor.longitude),
                      width: 128,
                      height: 76,
                      child: LimeBeaconMarker(
                        label: vendor.businessName,
                        isFresh: vendor.locationStatus == 'FRESH',
                        size: 32,
                        onTap: () =>
                            context.push('/vendor-detail/${vendor.vendorId}'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Top HUD bar: translucent summary pill + left radius rail + right circular buttons.
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterSm,
                WorkspaceTheme.pageMargin,
                0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left vertical radius rail.
                      _RadiusRail(
                        selectedRadius: discovery.radiusMeters,
                        onSelect: (r) => ref
                            .read(nearbyDiscoveryProvider.notifier)
                            .setRadius(r),
                      ),
                      const SizedBox(width: 10),
                      // Center translucent radar summary pill.
                      Expanded(
                        child: _RadarSummaryPill(
                          vendorCount: vendors.length,
                          radiusLabel: AppFormatters.formatDistance(
                            discovery.radiusMeters,
                          ),
                          progress: radarCoverage,
                          isLoading: discovery.isLoading,
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Right vertical stack of circular HUD utility buttons.
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularActionButton.hud(
                            icon: _showSearch
                                ? Icons.close_rounded
                                : Icons.search_rounded,
                            tooltip: 'Cari pedagang',
                            onPressed: () {
                              setState(() => _showSearch = !_showSearch);
                              if (!_showSearch) {
                                ref
                                    .read(nearbyDiscoveryProvider.notifier)
                                    .setSearchQuery('');
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          CircularActionButton.hud(
                            icon: Icons.gps_fixed_rounded,
                            tooltip: 'Lokasi saya',
                            onPressed: _locateMe,
                          ),
                          const SizedBox(height: 8),
                          CircularActionButton.hud(
                            icon: Icons.refresh_rounded,
                            tooltip: 'Muat ulang',
                            onPressed: () => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .loadNearby(),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_showSearch) ...[
                    const SizedBox(height: 10),
                    _SearchPill(
                      onChanged: ref
                          .read(nearbyDiscoveryProvider.notifier)
                          .setSearchQuery,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Two-height architectural rounded bottom sheet.
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: WorkspaceTheme.enterCurve,
              height: sheetHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                color: WorkspaceTheme.surfaceContainerLowest,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 28,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        setState(() => _sheetExpanded = !_sheetExpanded),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        WorkspaceTheme.pageMargin,
                        10,
                        WorkspaceTheme.pageMargin,
                        10,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: WorkspaceTheme.outlineVariant,
                              borderRadius: BorderRadius.circular(
                                WorkspaceTheme.radiusFull,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Text(
                                'Pedagang Sekitar',
                                style: WorkspaceTheme.headlineMd(
                                  color: WorkspaceTheme.textPrimary,
                                ).copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: WorkspaceTheme.limeSoft,
                                  borderRadius: BorderRadius.circular(
                                    WorkspaceTheme.radiusFull,
                                  ),
                                ),
                                child: Text(
                                  '${vendors.length}',
                                  style: WorkspaceTheme.monoSmall(
                                    color: WorkspaceTheme.limeInk,
                                  ).copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                _sheetExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_up_rounded,
                                color: WorkspaceTheme.textSecondary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Category segmented pills.
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: WorkspaceTheme.pageMargin,
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: DekatFilterChip(
                            label: 'Semua',
                            selected: discovery.selectedCategoryId == null,
                            onSelected: (_) => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .setCategory(null),
                          ),
                        ),
                        ...categoriesAsync.maybeWhen(
                          data: (cats) => cats.map(
                            (cat) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: DekatFilterChip(
                                label: cat.name,
                                selected:
                                    discovery.selectedCategoryId == cat.id,
                                onSelected: (_) => ref
                                    .read(nearbyDiscoveryProvider.notifier)
                                    .setCategory(cat.id),
                              ),
                            ),
                          ),
                          orElse: () => const <Widget>[],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: WorkspaceTheme.outlineVariant),
                  Expanded(
                    child: vendors.isEmpty
                        ? _EmptyTray(
                            isLoading: discovery.isLoading,
                            hasError: discovery.errorMessage != null,
                            onRetry: () => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .loadNearby(),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              WorkspaceTheme.pageMargin,
                              6,
                              WorkspaceTheme.pageMargin,
                              12,
                            ),
                            itemCount: vendors.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: WorkspaceTheme.outlineVariant,
                            ),
                            itemBuilder: (context, idx) {
                              final vendor = vendors[idx];
                              final proximity =
                                  (1.0 -
                                          (vendor.distanceMeters /
                                              discovery.radiusMeters))
                                      .clamp(0.12, 0.96);
                              return _VendorListRow(
                                vendor: vendor,
                                proximity: proximity,
                                onTap: () => context.push(
                                  '/vendor-detail/${vendor.vendorId}',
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

class _RadiusRail extends StatelessWidget {
  const _RadiusRail({required this.selectedRadius, required this.onSelect});

  final double selectedRadius;
  final ValueChanged<double> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: WorkspaceTheme.surfaceContainerLowest.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: WorkspaceTheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _radiusOptions.map((r) {
          final selected = selectedRadius == r;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: InkWell(
              onTap: () => onSelect(r),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: WorkspaceTheme.enterCurve,
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: selected
                      ? WorkspaceTheme.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Text(
                  _compactRadiusLabel(r),
                  style: WorkspaceTheme.monoSmall(
                    color: selected
                        ? WorkspaceTheme.onPrimary
                        : WorkspaceTheme.textSecondary,
                  ).copyWith(fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _RadarSummaryPill extends StatelessWidget {
  const _RadarSummaryPill({
    required this.vendorCount,
    required this.radiusLabel,
    required this.progress,
    required this.isLoading,
  });

  final int vendorCount;
  final String radiusLabel;
  final double progress;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: WorkspaceTheme.primary.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: WorkspaceTheme.lime,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$vendorCount pedagang aktif · $radiusLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WorkspaceTheme.labelSmall(
                    color: WorkspaceTheme.onPrimary,
                  ).copyWith(fontSize: 11, letterSpacing: 0),
                ),
              ),
              if (isLoading) ...[
                const SizedBox(width: 6),
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: WorkspaceTheme.lime,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          SignalProgressBar(
            value: progress,
            height: 4,
            trackColor: Colors.white.withValues(alpha: 0.18),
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
      autofocus: true,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari pedagang atau kategori...',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: WorkspaceTheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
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

class _VendorListRow extends StatelessWidget {
  const _VendorListRow({
    required this.vendor,
    required this.proximity,
    required this.onTap,
  });

  final NearbyVendor vendor;
  final double proximity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFresh = vendor.locationStatus == 'FRESH';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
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
                  const SizedBox(height: 2),
                  Text(
                    '${vendor.categoryName.isEmpty ? 'Pedagang keliling' : vendor.categoryName} · ${AppFormatters.formatRelativeTime(vendor.locationUpdatedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: WorkspaceTheme.bodySmall(
                      color: WorkspaceTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  SignalProgressBar(
                    value: proximity,
                    height: 4.5,
                    activeColor: isFresh
                        ? WorkspaceTheme.lime
                        : WorkspaceTheme.warning,
                    trailingLabel: AppFormatters.formatDistance(
                      vendor.distanceMeters,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFresh
                    ? WorkspaceTheme.primary
                    : WorkspaceTheme.surfaceContainerLowest,
                border: isFresh
                    ? null
                    : Border.all(color: WorkspaceTheme.outlineVariant),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isFresh
                      ? WorkspaceTheme.lime
                      : WorkspaceTheme.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircularActionButton.dark(
              icon: Icons.chevron_right_rounded,
              onPressed: onTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTray extends StatelessWidget {
  const _EmptyTray({
    required this.isLoading,
    this.hasError = false,
    this.onRetry,
  });

  final bool isLoading;
  final bool hasError;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              'Mencari pedagang di area ini...',
              style: WorkspaceTheme.bodyMedium(
                color: WorkspaceTheme.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WorkspaceTheme.pageMargin,
        vertical: 12,
      ),
      child: Row(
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
          const SizedBox(width: 12),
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
                      ? 'Periksa koneksi internet lalu tekan ulang.'
                      : 'Coba perbesar radius atau ubah kategori.',
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (hasError && onRetry != null)
            CircularActionButton.dark(
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}
