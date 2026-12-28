import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/radar_hud_widgets.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(nearbyDiscoveryProvider.notifier).locateAndLoad(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final discovery = ref.watch(nearbyDiscoveryProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final unreadCount =
        ref
            .watch(notificationsProvider)
            .value
            ?.where((n) => !n.isRead)
            .length ??
        0;

    return Scaffold(
      backgroundColor: WorkspaceTheme.surface,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(nearbyDiscoveryProvider.notifier).locateAndLoad(),
          color: WorkspaceTheme.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              WorkspaceTheme.pageMargin,
              WorkspaceTheme.gutterLg,
              WorkspaceTheme.pageMargin,
              WorkspaceTheme.gutterXl,
            ),
            children: [
              _HomeHeader(
                firstName: user?.name.split(' ').first ?? 'Pengguna',
                unreadCount: unreadCount,
                onNotifications: () => context.push('/notifications'),
              ),
              const SizedBox(height: WorkspaceTheme.gutterLg),
              _RadarHeroCard(discovery: discovery),
              if (discovery.usingFallbackLocation) ...[
                const SizedBox(height: WorkspaceTheme.gutterMd),
                const InfoBanner(
                  message:
                      'Lokasi GPS belum tersedia. Menampilkan area contoh agar kamu tetap bisa menjelajah.',
                  tone: InfoBannerTone.warning,
                ),
              ],
              if (discovery.errorMessage != null) ...[
                const SizedBox(height: WorkspaceTheme.gutterMd),
                const InfoBanner(
                  message:
                      'Data pedagang belum bisa diperbarui. Tarik layar ke bawah untuk mencoba lagi.',
                  tone: InfoBannerTone.danger,
                ),
              ],
              const SizedBox(height: WorkspaceTheme.gutterXl),
              const SectionHeader(title: 'Kategori dagangan'),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              categoriesAsync.when(
                loading: () => const SizedBox(
                  height: 36,
                  child: Center(child: LinearProgressIndicator()),
                ),
                error: (err, _) => const InfoBanner(
                  message: 'Kategori belum bisa dimuat.',
                  tone: InfoBannerTone.warning,
                ),
                data: (categories) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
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
                      ...categories.map(
                        (cat) => Padding(
                          padding: const EdgeInsets.only(
                            right: WorkspaceTheme.gutterSm,
                          ),
                          child: DekatFilterChip(
                            label: cat.name,
                            selected: discovery.selectedCategoryId == cat.id,
                            onSelected: (_) => ref
                                .read(nearbyDiscoveryProvider.notifier)
                                .setCategory(cat.id),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterXl),
              SectionHeader(
                title: 'Sedang melintas di sekitar',
                subtitle:
                    '${discovery.vendors.length} pedagang dalam radius ${AppFormatters.formatDistance(discovery.radiusMeters)}',
                actionLabel: 'Lihat Peta',
                onAction: () => context.go('/customer/map'),
              ),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              if (discovery.isLoading && discovery.vendors.isEmpty)
                const LoadingView(message: 'Mencari pedagang di sekitarmu...')
              else if (discovery.vendors.isEmpty)
                EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'Belum ada pedagang aktif di radius ini',
                  description:
                      'Coba perluas radius pencarian di halaman Peta atau muat ulang radar.',
                  actionLabel: 'Buka Peta',
                  actionIcon: Icons.map_rounded,
                  onAction: () => context.go('/customer/map'),
                )
              else
                DekatCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: WorkspaceTheme.gutterLg,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < discovery.vendors.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            color: WorkspaceTheme.outlineVariant,
                          ),
                        _VendorRow(
                          vendor: discovery.vendors[i],
                          radiusMeters: discovery.radiusMeters,
                          onTap: () => context.push(
                            '/vendor-detail/${discovery.vendors[i].vendorId}',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.firstName,
    required this.unreadCount,
    required this.onNotifications,
  });

  final String firstName;
  final int unreadCount;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo, $firstName',
                style: WorkspaceTheme.displayLargeMobile(
                  color: WorkspaceTheme.textPrimary,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                'Temukan pedagang keliling terdekat.',
                style: WorkspaceTheme.bodyMedium(
                  color: WorkspaceTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: WorkspaceTheme.gutterMd),
        Badge(
          isLabelVisible: unreadCount > 0,
          backgroundColor: WorkspaceTheme.lime,
          textColor: WorkspaceTheme.onAccent,
          offset: const Offset(-2, 2),
          label: Text(
            '$unreadCount',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          child: CircularActionButton.hud(
            icon: Icons.notifications_outlined,
            tooltip: 'Notifikasi',
            onPressed: onNotifications,
          ),
        ),
      ],
    );
  }
}

class _RadarHeroCard extends StatelessWidget {
  const _RadarHeroCard({required this.discovery});

  final NearbyDiscoveryState discovery;

  @override
  Widget build(BuildContext context) {
    final freshCount = discovery.vendors
        .where((v) => v.locationStatus == 'FRESH')
        .length;
    final ratio = discovery.vendors.isEmpty
        ? 0.0
        : (freshCount / discovery.vendors.length).clamp(0.15, 1.0);

    return DekatCard(
      backgroundColor: WorkspaceTheme.primary,
      borderColor: WorkspaceTheme.primaryContainer,
      radius: 26,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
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
                        Flexible(
                          child: Text(
                            'RADAR PEDAGANG AKTIF',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: WorkspaceTheme.labelSmall(
                              color: WorkspaceTheme.onPrimaryContainer,
                            ).copyWith(letterSpacing: 0.9, fontSize: 10.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterSm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${discovery.vendors.length}',
                          style: WorkspaceTheme.monoLarge(
                            color: WorkspaceTheme.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'pedagang',
                          style: WorkspaceTheme.titleMedium(
                            color: WorkspaceTheme.onPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Radius ${AppFormatters.formatDistance(discovery.radiusMeters)}',
                      style: WorkspaceTheme.bodySmall(
                        color: WorkspaceTheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: WorkspaceTheme.gutterMd),
              const _RadarGlyph(),
            ],
          ),
          const SizedBox(height: 14),
          SignalProgressBar(
            value: ratio,
            height: 5,
            trackColor: Colors.white.withValues(alpha: 0.16),
            trailingLabel: '${discovery.vendors.length} live',
            labelColor: WorkspaceTheme.onPrimaryContainer,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: WorkspaceTheme.lime,
              foregroundColor: WorkspaceTheme.onAccent,
              minimumSize: const Size(0, 44),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () => context.go('/customer/map'),
            icon: const Icon(Icons.map_rounded, size: 18),
            label: const Text('Buka Peta'),
          ),
        ],
      ),
    );
  }
}

class _RadarGlyph extends StatelessWidget {
  const _RadarGlyph();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WorkspaceTheme.lime.withValues(alpha: 0.08),
              border: Border.all(
                color: WorkspaceTheme.lime.withValues(alpha: 0.25),
              ),
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: WorkspaceTheme.lime.withValues(alpha: 0.42),
              ),
            ),
          ),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WorkspaceTheme.lime,
              boxShadow: [
                BoxShadow(
                  color: WorkspaceTheme.lime.withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
              ],
            ),
            child: const Icon(
              Icons.near_me_rounded,
              size: 15,
              color: WorkspaceTheme.onAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorRow extends StatelessWidget {
  const _VendorRow({
    required this.vendor,
    required this.radiusMeters,
    required this.onTap,
  });

  final NearbyVendor vendor;
  final double radiusMeters;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFresh = vendor.locationStatus == 'FRESH';
    final proximity = (1.0 - (vendor.distanceMeters / radiusMeters)).clamp(
      0.12,
      0.96,
    );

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
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFresh
                    ? WorkspaceTheme.limeInk
                    : WorkspaceTheme.warning,
              ),
            ),
            const SizedBox(width: 10),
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
