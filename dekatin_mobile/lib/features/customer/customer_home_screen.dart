import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/dekat_filter_chip.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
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
            padding: EdgeInsets.zero,
            children: [
              _HomeHeader(
                firstName: user?.name.split(' ').first ?? 'Pengguna',
                unreadCount: unreadCount,
                onNotifications: () => context.push('/notifications'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  WorkspaceTheme.pageMargin,
                  WorkspaceTheme.gutterLg,
                  WorkspaceTheme.pageMargin,
                  WorkspaceTheme.gutterXl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _RadarHeroCard(discovery: discovery),
                    if (discovery.usingFallbackLocation) ...[
                      const SizedBox(height: WorkspaceTheme.gutterMd),
                      const InfoBanner(
                        message: 'Lokasi GPS belum tersedia. Menampilkan area contoh agar kamu tetap bisa menjelajah.',
                        tone: InfoBannerTone.warning,
                      ),
                    ],
                    if (discovery.errorMessage != null) ...[
                      const SizedBox(height: WorkspaceTheme.gutterMd),
                      InfoBanner(
                        message: 'Data pedagang belum bisa diperbarui. Tarik layar ke bawah untuk mencoba lagi.',
                        tone: InfoBannerTone.danger,
                      ),
                    ],
                    const SizedBox(height: WorkspaceTheme.gutterXl),
                    const SectionHeader(title: 'Kategori dagangan'),
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    categoriesAsync.when(
                      loading: () => const SizedBox(
                        height: 38,
                        child: LinearProgressIndicator(),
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
                                  selected:
                                      discovery.selectedCategoryId == cat.id,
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
                      const LoadingView(
                        message: 'Mencari pedagang di sekitarmu...',
                      )
                    else if (discovery.vendors.isEmpty)
                      EmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'Belum ada pedagang aktif di radius ini',
                        description: 'Coba perluas radius pencarian di halaman Peta atau muat ulang radar.',
                        actionLabel: 'Buka Peta',
                        actionIcon: Icons.map_rounded,
                        onAction: () => context.go('/customer/map'),
                      )
                    else
                      ...discovery.vendors.map(
                        (vendor) => _VendorCard(
                          vendor: vendor,
                          onTap: () =>
                              context.push('/vendor-detail/${vendor.vendorId}'),
                        ),
                      ),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(
        WorkspaceTheme.pageMargin,
        WorkspaceTheme.gutterLg,
        WorkspaceTheme.pageMargin,
        WorkspaceTheme.gutterLg,
      ),
      decoration: const BoxDecoration(
        color: WorkspaceTheme.warmBand,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Row(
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
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterXs),
                Text(
                  'Temukan pedagang keliling terdekat di sekitarmu.',
                  style: WorkspaceTheme.bodyMedium(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          DecoratedBox(
            decoration: BoxDecoration(
              color: WorkspaceTheme.surfaceContainerLowest,
              shape: BoxShape.circle,
              border: Border.all(color: WorkspaceTheme.outlineVariant),
            ),
            child: Badge(
              isLabelVisible: unreadCount > 0,
              backgroundColor: WorkspaceTheme.accent,
              textColor: WorkspaceTheme.onAccent,
              offset: const Offset(-4, 4),
              label: Text('$unreadCount'),
              child: IconButton(
                tooltip: 'Notifikasi',
                onPressed: onNotifications,
                icon: const Icon(
                  Icons.notifications_outlined,
                  color: WorkspaceTheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarHeroCard extends StatelessWidget {
  const _RadarHeroCard({required this.discovery});

  final NearbyDiscoveryState discovery;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      backgroundColor: WorkspaceTheme.primary,
      borderColor: WorkspaceTheme.primaryContainer,
      radius: WorkspaceTheme.radiusXl,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RADAR PEDAGANG AKTIF',
                  style: WorkspaceTheme.labelSmall(
                    color: WorkspaceTheme.onPrimaryContainer,
                  ).copyWith(letterSpacing: 1),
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
                const SizedBox(height: WorkspaceTheme.gutterXs),
                Text(
                  'Aktif dalam radius ${AppFormatters.formatDistance(discovery.radiusMeters)}',
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterLg),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: WorkspaceTheme.warmBand,
                    foregroundColor: WorkspaceTheme.primary,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => context.go('/customer/map'),
                  icon: const Icon(Icons.map_rounded, size: 18),
                  label: const Text('Buka Peta'),
                ),
              ],
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          const _RadarGlyph(),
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
      width: 86,
      height: 86,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WorkspaceTheme.onPrimary.withValues(alpha: 0.06),
              border: Border.all(
                color: WorkspaceTheme.onPrimary.withValues(alpha: 0.18),
              ),
            ),
          ),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: WorkspaceTheme.onPrimary.withValues(alpha: 0.22),
              ),
            ),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WorkspaceTheme.accent,
              border: Border.all(
                color: WorkspaceTheme.onAccent.withValues(alpha: 0.45),
              ),
            ),
            child: const Icon(
              Icons.near_me_rounded,
              size: 18,
              color: WorkspaceTheme.onAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.vendor, required this.onTap});

  final NearbyVendor vendor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: WorkspaceTheme.gutterMd),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          WorkspaceAvatar(radius: 25, icon: Icons.storefront_rounded),
          const SizedBox(width: WorkspaceTheme.gutterMd),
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
                const SizedBox(height: WorkspaceTheme.gutterXs),
                Text.rich(
                  TextSpan(
                    children: [
                      if (vendor.categoryName.isNotEmpty)
                        TextSpan(
                          text: '${vendor.categoryName} • ',
                          style: WorkspaceTheme.bodySmall(
                            color: WorkspaceTheme.textSecondary,
                          ),
                        ),
                      TextSpan(
                        text: AppFormatters.formatDistance(
                          vendor.distanceMeters,
                        ),
                        style: WorkspaceTheme.monoSmall(
                          color: WorkspaceTheme.primary,
                        ),
                      ),
                      TextSpan(
                        text:
                            ' • ${AppFormatters.formatRelativeTime(vendor.locationUpdatedAt)}',
                        style: WorkspaceTheme.bodySmall(
                          color: WorkspaceTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterSm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusPill.freshness(vendor.locationStatus),
              const SizedBox(height: WorkspaceTheme.gutterXs),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: WorkspaceTheme.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
