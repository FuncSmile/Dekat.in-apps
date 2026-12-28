import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/config/app_config.dart';
import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/radar_hud_widgets.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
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
          scrollable: true,
          title: const Text('Laporkan Pedagang'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items:
                    const [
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
              const SizedBox(height: WorkspaceTheme.gutterMd),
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
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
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
            tooltip: isFav ? 'Hapus dari favorit' : 'Simpan ke favorit',
            onPressed: () =>
                ref.read(favoritesProvider.notifier).toggle(widget.vendorId),
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav ? WorkspaceTheme.danger : WorkspaceTheme.textPrimary,
            ),
          ),
          IconButton(
            onPressed: _showReportDialog,
            tooltip: 'Laporkan pedagang',
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      bottomNavigationBar: _loading || _detail == null
          ? null
          : _DetailActionBar(
              detail: _detail!,
              onWait: () => context.push('/wait-request/${_detail!.id}'),
            ),
      body: _loading
          ? const LoadingView(message: 'Memuat detail pedagang...')
          : _error != null
          ? ErrorState(
              title: 'Detail pedagang belum bisa dimuat',
              description: 'Periksa koneksi lalu coba lagi.',
              onRetry: _load,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterSm,
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterXl,
              ),
              children: [
                _VendorHeroCard(detail: _detail!, config: config),
                const SizedBox(height: WorkspaceTheme.gutterLg),
                _VendorSpecsCard(detail: _detail!),
                const SizedBox(height: WorkspaceTheme.gutterXl),
                const SectionHeader(title: 'Perkiraan jadwal berjualan'),
                const SizedBox(height: WorkspaceTheme.gutterMd),
                if (_detail!.schedules.isEmpty)
                  const _InfoSurface(
                    icon: Icons.event_busy_outlined,
                    message: 'Belum ada jadwal yang ditambahkan pedagang.',
                  )
                else
                  DekatCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < _detail!.schedules.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _ScheduleRow(schedule: _detail!.schedules[i]),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: WorkspaceTheme.gutterXl),
                SectionHeader(
                  title: 'Ulasan pembeli',
                  subtitle: _detail!.reviewCount > 0
                      ? '${_detail!.reviewCount} ulasan dari pembeli sekitar'
                      : null,
                ),
                const SizedBox(height: WorkspaceTheme.gutterMd),
                if (_reviews.isEmpty)
                  const _InfoSurface(
                    icon: Icons.star_border_rounded,
                    message: 'Belum ada ulasan untuk pedagang ini.',
                  )
                else
                  ..._reviews.map(
                    (review) => Padding(
                      padding: const EdgeInsets.only(
                        bottom: WorkspaceTheme.gutterMd,
                      ),
                      child: _ReviewCard(review: review),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _DetailActionBar extends StatelessWidget {
  const _DetailActionBar({required this.detail, required this.onWait});

  final VendorDetail detail;
  final VoidCallback onWait;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: WorkspaceTheme.surfaceContainerLowest,
        border: const Border(
          top: BorderSide(color: WorkspaceTheme.outlineVariant),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterMd,
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterMd,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!detail.isActive) ...[
              Text(
                'Pedagang sedang tidak berbagi lokasi. Coba cek lagi nanti atau simpan sebagai favorit.',
                style: WorkspaceTheme.bodySmall(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterSm),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                shape: const StadiumBorder(),
                backgroundColor: detail.isActive
                    ? WorkspaceTheme.primary
                    : WorkspaceTheme.outlineVariant.withValues(alpha: 0.6),
                foregroundColor: detail.isActive
                    ? WorkspaceTheme.onPrimary
                    : WorkspaceTheme.textMuted,
              ),
              onPressed: detail.isActive ? onWait : null,
              icon: Icon(
                Icons.front_hand_rounded,
                size: 18,
                color: detail.isActive
                    ? WorkspaceTheme.lime
                    : WorkspaceTheme.textMuted,
              ),
              label: Text(
                detail.isActive
                    ? 'Tunggu di Sini'
                    : 'Pedagang Sedang Tidak Aktif',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VendorHeroCard extends StatelessWidget {
  const _VendorHeroCard({required this.detail, required this.config});

  final VendorDetail detail;
  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final avatarUrl =
        detail.profileImage == null || detail.profileImage!.isEmpty
        ? null
        : config.resolveMediaUrl(detail.profileImage);
    final statusTone = switch (detail.availabilityStatus) {
      'ACTIVE' => StatusTone.success,
      'PAUSED' => StatusTone.warning,
      _ => StatusTone.neutral,
    };

    return DekatCard(
      backgroundColor: WorkspaceTheme.surfaceContainerLowest,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WorkspaceAvatar(radius: 30, imageUrl: avatarUrl),
              const SizedBox(width: WorkspaceTheme.gutterMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.businessName,
                      style: WorkspaceTheme.headlineMobile(
                        color: WorkspaceTheme.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail.category.name,
                      style: WorkspaceTheme.bodyMedium(
                        color: WorkspaceTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: WorkspaceTheme.gutterMd),
          Wrap(
            spacing: WorkspaceTheme.gutterSm,
            runSpacing: WorkspaceTheme.gutterSm,
            children: [
              StatusPill(
                label: AppFormatters.availabilityLabel(
                  detail.availabilityStatus,
                ),
                tone: statusTone,
              ),
              if (detail.verificationStatus == 'VERIFIED')
                const StatusPill(
                  label: 'Terverifikasi',
                  tone: StatusTone.primary,
                  showDot: false,
                  icon: Icons.verified_rounded,
                ),
              if (detail.averageRating != null)
                StatusPill(
                  label:
                      '${detail.averageRating!.toStringAsFixed(1)} (${detail.reviewCount})',
                  tone: StatusTone.accent,
                  showDot: false,
                  icon: Icons.star_rounded,
                ),
            ],
          ),
          if (detail.description != null && detail.description!.isNotEmpty) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            Text(
              detail.description!,
              style: WorkspaceTheme.bodyMedium(
                color: WorkspaceTheme.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reference Phone 3 structured key-value card with hairline dividers and
/// slim two-tone signal bar for location freshness.
class _VendorSpecsCard extends StatelessWidget {
  const _VendorSpecsCard({required this.detail});

  final VendorDetail detail;

  @override
  Widget build(BuildContext context) {
    final loc = detail.latestLocation;
    final isFresh = loc?.locationStatus == 'FRESH';
    final signalValue = loc == null ? 0.08 : (isFresh ? 0.88 : 0.42);
    final signalColor = loc == null
        ? WorkspaceTheme.textMuted
        : (isFresh ? WorkspaceTheme.lime : WorkspaceTheme.warning);
    final signalLabel = loc == null
        ? 'Offline'
        : AppFormatters.formatRelativeTime(loc.locationUpdatedAt);
    final verificationLabel = detail.verificationStatus == 'VERIFIED'
        ? 'Terverifikasi'
        : 'Menunggu';

    return DekatCard(
      padding: const EdgeInsets.symmetric(
        horizontal: WorkspaceTheme.gutterLg,
        vertical: 6,
      ),
      child: Column(
        children: [
          _SpecRow(label: 'Kategori', value: detail.category.name),
          const Divider(height: 1, color: WorkspaceTheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Status Lokasi',
                      style: WorkspaceTheme.labelMedium(
                        color: WorkspaceTheme.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      signalLabel,
                      style: WorkspaceTheme.monoSmall(
                        color: WorkspaceTheme.textPrimary,
                      ).copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SignalProgressBar(
                  value: signalValue,
                  height: 5,
                  activeColor: signalColor,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: WorkspaceTheme.outlineVariant),
          _SpecRow(label: 'Verifikasi', value: verificationLabel),
          if (detail.averageRating != null) ...[
            const Divider(height: 1, color: WorkspaceTheme.outlineVariant),
            _SpecRow(
              label: 'Rating',
              value:
                  '${detail.averageRating!.toStringAsFixed(1)} (${detail.reviewCount} ulasan)',
            ),
          ],
          if (detail.phoneNumber != null && detail.phoneNumber!.isNotEmpty) ...[
            const Divider(height: 1, color: WorkspaceTheme.outlineVariant),
            _SpecRow(
              label: 'Kontak',
              value: detail.phoneNumber!,
              mono: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Text(
            label,
            style: WorkspaceTheme.labelMedium(
              color: WorkspaceTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? WorkspaceTheme.monoSmall(
                      color: WorkspaceTheme.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w600)
                  : WorkspaceTheme.bodyMedium(
                      color: WorkspaceTheme.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.schedule});

  final VendorScheduleItem schedule;

  @override
  Widget build(BuildContext context) {
    return Padding(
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
              color: WorkspaceTheme.warmBand,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
              size: 17,
              color: WorkspaceTheme.primary,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppFormatters.dayOfWeekLabel(schedule.dayOfWeek),
                  style: WorkspaceTheme.titleMedium(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                Text(
                  '${schedule.startTime} - ${schedule.endTime}',
                  style: WorkspaceTheme.monoSmall(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          StatusPill(
            label: schedule.isActive ? 'Aktif' : 'Nonaktif',
            tone: schedule.isActive ? StatusTone.success : StatusTone.neutral,
            compact: true,
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final VendorReview review;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      padding: const EdgeInsets.all(WorkspaceTheme.gutterLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const WorkspaceAvatar(radius: 18, icon: Icons.person_rounded),
              const SizedBox(width: WorkspaceTheme.gutterSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.userName,
                      style: WorkspaceTheme.titleMedium(
                        color: WorkspaceTheme.textPrimary,
                      ),
                    ),
                    Text(
                      AppFormatters.formatRelativeTime(review.createdAt),
                      style: WorkspaceTheme.bodySmall(
                        color: WorkspaceTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: '${review.rating}',
                tone: StatusTone.accent,
                showDot: false,
                icon: Icons.star_rounded,
                compact: true,
              ),
            ],
          ),
          if (review.comment != null && review.comment!.isNotEmpty) ...[
            const SizedBox(height: WorkspaceTheme.gutterMd),
            Text(
              review.comment!,
              style: WorkspaceTheme.bodyMedium(
                color: WorkspaceTheme.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoSurface extends StatelessWidget {
  const _InfoSurface({required this.icon, required this.message});

  final IconData icon;
  final String message;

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
            child: Icon(icon, size: 19, color: WorkspaceTheme.primary),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Text(
              message,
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
