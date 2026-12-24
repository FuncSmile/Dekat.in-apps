import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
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
          const SnackBar(content: Text('Permintaan "Tunggu di Sini" terkirim!')),
        );
        context.go('/customer/activity');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mengirim: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tunggu di Sini')),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter: _meetingPoint,
                initialZoom: 16.5,
                onTap: (_, latLng) => setState(() => _meetingPoint = latLng),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'id.dekatin.mobile',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _meetingPoint,
                      width: 48,
                      height: 48,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppTheme.accent,
                        size: 46,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Ketuk peta untuk menentukan titik pertemuan',
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan opsional',
                    hintText: 'Contoh: Tunggu di depan minimarket',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: Text(
                    _submitting ? 'Mengirim...' : 'Kirim Permintaan Tunggu',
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
