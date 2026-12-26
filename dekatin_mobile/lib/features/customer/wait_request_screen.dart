import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/widgets/map_bottom_sheet.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class WaitRequestScreen extends ConsumerStatefulWidget {
  const WaitRequestScreen({required this.vendorId, super.key});

  final String vendorId;

  @override
  ConsumerState<WaitRequestScreen> createState() => _WaitRequestScreenState();
}

class _WaitRequestScreenState extends ConsumerState<WaitRequestScreen> {
  final _noteCtrl = TextEditingController();
  final _mapController = MapController();
  late LatLng _meetingPoint;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final discovery = ref.read(nearbyDiscoveryProvider);
    _meetingPoint = discovery.center;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _resetMeetingPoint() {
    final center = ref.read(nearbyDiscoveryProvider).center;
    setState(() => _meetingPoint = center);
    _mapController.move(center, 16.5);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await ref
          .read(requestRepositoryProvider)
          .createRequest(
            vendorId: widget.vendorId,
            latitude: _meetingPoint.latitude,
            longitude: _meetingPoint.longitude,
            note: _noteCtrl.text.trim(),
          );
      await ref.read(buyerRequestsProvider.notifier).load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permintaan "Tunggu di Sini" terkirim!'),
          ),
        );
        context.go('/customer/activity');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal mengirim: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(title: const Text('Tunggu di Sini')),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _meetingPoint,
                      initialZoom: 16.5,
                      onTap: (_, latLng) =>
                          setState(() => _meetingPoint = latLng),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'id.dekatin.mobile',
                      ),
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _meetingPoint,
                            radius: 45,
                            useRadiusInMeter: true,
                            color: WorkspaceTheme.accent.withValues(
                              alpha: 0.12,
                            ),
                            borderColor: WorkspaceTheme.accent.withValues(
                              alpha: 0.5,
                            ),
                            borderStrokeWidth: 1.5,
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _meetingPoint,
                            width: 56,
                            height: 56,
                            child: const Icon(
                              Icons.location_pin,
                              color: WorkspaceTheme.accent,
                              size: 48,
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
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: WorkspaceTheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(
                          WorkspaceTheme.radiusFull,
                        ),
                        border: Border.all(
                          color: WorkspaceTheme.outlineVariant,
                        ),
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
                          const Icon(
                            Icons.touch_app_outlined,
                            size: 18,
                            color: WorkspaceTheme.primary,
                          ),
                          const SizedBox(width: WorkspaceTheme.gutterSm),
                          Expanded(
                            child: Text(
                              'Ketuk peta untuk menentukan titik pertemuan',
                              style: WorkspaceTheme.bodySmall(
                                color: WorkspaceTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: WorkspaceTheme.pageMargin,
                    bottom: WorkspaceTheme.pageMargin,
                    child: FloatingActionButton(
                      heroTag: 'meeting_point_center',
                      tooltip: 'Kembali ke titik awal',
                      backgroundColor: WorkspaceTheme.surfaceContainerLowest,
                      foregroundColor: WorkspaceTheme.primary,
                      elevation: 2,
                      highlightElevation: 4,
                      shape: const CircleBorder(
                        side: BorderSide(color: WorkspaceTheme.outlineVariant),
                      ),
                      onPressed: _resetMeetingPoint,
                      child: const Icon(Icons.my_location_rounded),
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.66,
              ),
              child: MapBottomSheet(
                padding: EdgeInsets.fromLTRB(
                  WorkspaceTheme.pageMargin,
                  0,
                  WorkspaceTheme.pageMargin,
                  WorkspaceTheme.gutterLg + bottomInset,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Titik pertemuan',
                        style: WorkspaceTheme.titleMedium(
                          color: WorkspaceTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: WorkspaceTheme.gutterSm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: WorkspaceTheme.warmBand,
                          borderRadius: BorderRadius.circular(
                            WorkspaceTheme.radiusMd,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 20,
                              color: WorkspaceTheme.accent,
                            ),
                            const SizedBox(width: WorkspaceTheme.gutterSm),
                            Expanded(
                              child: Text(
                                '${_meetingPoint.latitude.toStringAsFixed(5)}, ${_meetingPoint.longitude.toStringAsFixed(5)}',
                                style: WorkspaceTheme.monoSmall(
                                  color: WorkspaceTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: WorkspaceTheme.gutterMd),
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan untuk pedagang (opsional)',
                          hintText: 'Contoh: Tunggu di depan minimarket',
                        ),
                      ),
                      const SizedBox(height: WorkspaceTheme.gutterLg),
                      FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          _submitting
                              ? 'Mengirim...'
                              : 'Kirim Permintaan Tunggu',
                        ),
                      ),
                    ],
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
