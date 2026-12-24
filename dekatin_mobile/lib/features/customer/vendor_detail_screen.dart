import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class VendorDetailScreen extends ConsumerStatefulWidget {
  const VendorDetailScreen({required this.vendorId, super.key});

  final String vendorId;

  @override
  ConsumerState<VendorDetailScreen> createState() => _VendorDetailScreenState();
}

class _VendorDetailScreenState extends ConsumerState<VendorDetailScreen> {
  VendorDetail? _detail;
  List<VendorReview> _reviews = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await ref
          .read(vendorRepositoryProvider)
          .getVendorDetail(widget.vendorId);
      final reviews = await ref
          .read(extraRepositoryProvider)
          .getVendorReviews(widget.vendorId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _reviews = reviews.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _showReportDialog() async {
    String category = 'INCORRECT_LOCATION';
    final descCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Laporkan Pedagang'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: const [
                  'FAKE_VENDOR',
                  'INCORRECT_LOCATION',
                  'INAPPROPRIATE_CONTENT',
                  'FRAUD',
                  'OTHER',
                ]
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(AppFormatters.reportCategoryLabel(c)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (min. 10 karakter)',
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
              child: const Text('Kirim Laporan'),
            ),
          ],
        ),
      ),
    );

    if (submitted == true && mounted) {
      try {
        await ref
            .read(extraRepositoryProvider)
            .createReport(
              vendorId: widget.vendorId,
              category: category,
              description: descCtrl.text.trim(),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Laporan berhasil dikirim.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Gagal mengirim laporan: $e')));
        }
      }
    }
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final favorites = ref.watch(favoritesProvider).value ?? const [];
    final isFav = favorites.any((f) => f.vendorId == widget.vendorId);
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pedagang'),
        actions: [
          IconButton(
            onPressed: () =>
                ref.read(favoritesProvider.notifier).toggle(widget.vendorId),
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? AppTheme.danger : null,
            ),
          ),
          IconButton(
            onPressed: _showReportDialog,
            tooltip: 'Laporkan pedagang',
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppTheme.primaryLight,
                              backgroundImage:
                                  _detail?.profileImage != null &&
                                      _detail!.profileImage!.isNotEmpty
                                  ? NetworkImage(
                                      config.resolveMediaUrl(
                                        _detail!.profileImage,
                                      ),
                                    )
                                  : null,
                              child:
                                  (_detail?.profileImage == null ||
                                      _detail!.profileImage!.isEmpty)
                                  ? const Icon(
                                      Icons.storefront_rounded,
                                      size: 30,
                                      color: AppTheme.primary,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _detail!.businessName,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _detail!.category.name,
                                    style: const TextStyle(
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              label: Text(
                                AppFormatters.availabilityLabel(
                                  _detail!.availabilityStatus,
                                ),
                              ),
                              backgroundColor: _detail!.isActive
                                  ? AppTheme.success.withValues(alpha: 0.12)
                                  : AppTheme.cardBorder,
                            ),
                            if (_detail!.averageRating != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: AppTheme.warning,
                                ),
                                label: Text(
                                  '${_detail!.averageRating!.toStringAsFixed(1)} (${_detail!.reviewCount})',
                                ),
                              ),
                            if (_detail!.latestLocation != null)
                              Chip(
                                label: Text(
                                  'Update ${AppFormatters.formatRelativeTime(_detail!.latestLocation!.locationUpdatedAt)}',
                                ),
                              ),
                          ],
                        ),
                        if (_detail!.description != null &&
                            _detail!.description!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(_detail!.description!),
                        ],
                        if (_detail!.phoneNumber != null &&
                            _detail!.phoneNumber!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.phone_outlined,
                                size: 18,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(_detail!.phoneNumber!),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _detail!.isActive
                      ? () => context.push('/wait-request/${_detail!.id}')
                      : null,
                  icon: const Icon(Icons.front_hand_rounded),
                  label: Text(
                    _detail!.isActive
                        ? 'Tunggu di Sini'
                        : 'Pedagang Sedang Tidak Aktif',
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Perkiraan Jadwal Berjualan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (_detail!.schedules.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Belum ada jadwal yang ditambahkan pedagang.',
                      ),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: _detail!.schedules
                          .map(
                            (s) => ListTile(
                              title: Text(
                                AppFormatters.dayOfWeekLabel(s.dayOfWeek),
                              ),
                              trailing: Text('${s.startTime} - ${s.endTime}'),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                const SizedBox(height: 20),
                const Text(
                  'Ulasan Pembeli',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (_reviews.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada ulasan untuk pedagang ini.'),
                    ),
                  )
                else
                  ..._reviews.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          title: Text(r.userName),
                          subtitle: r.comment != null
                              ? Text(r.comment!)
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: AppTheme.warning,
                                size: 18,
                              ),
                              Text('${r.rating}'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
