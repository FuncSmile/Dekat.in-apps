import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class CustomerFavoritesScreen extends ConsumerWidget {
  const CustomerFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesProvider);
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pedagang Favorit')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(favoritesProvider.notifier).load(),
        child: favoritesAsync.when(
          loading: () => const LoadingView(message: 'Memuat favorit...'),
          error: (err, _) => ErrorState(
            title: 'Favorit belum bisa dimuat',
            description: 'Periksa koneksi lalu coba muat ulang.',
            onRetry: () => ref.read(favoritesProvider.notifier).load(),
          ),
          data: (favorites) {
            if (favorites.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(WorkspaceTheme.pageMargin),
                children: [
                  const SizedBox(height: 48),
                  EmptyState(
                    icon: Icons.favorite_outline_rounded,
                    title: 'Belum ada pedagang favorit',
                    description: 'Simpan pedagang langganan agar mudah ditemukan saat kamu ingin membeli lagi.',
                    actionLabel: 'Jelajahi Peta',
                    actionIcon: Icons.map_rounded,
                    onAction: () => context.go('/customer/map'),
                  ),
                ],
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterLg,
                WorkspaceTheme.pageMargin,
                WorkspaceTheme.gutterXl,
              ),
              itemCount: favorites.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: WorkspaceTheme.gutterMd),
              itemBuilder: (context, idx) {
                final fav = favorites[idx];
                return _FavoriteVendorCard(
                  favorite: fav,
                  imageUrl: fav.profileImage == null
                      ? null
                      : config.resolveMediaUrl(fav.profileImage),
                  onTap: () => context.push('/vendor-detail/${fav.vendorId}'),
                  onUnfavorite: () =>
                      ref.read(favoritesProvider.notifier).toggle(fav.vendorId),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _FavoriteVendorCard extends StatelessWidget {
  const _FavoriteVendorCard({
    required this.favorite,
    required this.imageUrl,
    required this.onTap,
    required this.onUnfavorite,
  });

  final FavoriteVendor favorite;
  final String? imageUrl;
  final VoidCallback onTap;
  final VoidCallback onUnfavorite;

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          WorkspaceAvatar(radius: 25, imageUrl: imageUrl),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  favorite.businessName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WorkspaceTheme.titleMedium(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterXs),
                Text(
                  favorite.categoryName.isEmpty
                      ? 'Pedagang keliling'
                      : favorite.categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WorkspaceTheme.bodySmall(
                    color: WorkspaceTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterSm),
                Row(
                  children: [
                    StatusPill.availability(favorite.availabilityStatus),
                    if (favorite.averageRating != null) ...[
                      const SizedBox(width: WorkspaceTheme.gutterSm),
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: WorkspaceTheme.warning,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        favorite.averageRating!.toStringAsFixed(1),
                        style: WorkspaceTheme.monoSmall(
                          color: WorkspaceTheme.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hapus dari favorit',
            onPressed: onUnfavorite,
            icon: const Icon(
              Icons.favorite_rounded,
              color: WorkspaceTheme.accent,
            ),
          ),
        ],
      ),
    );
  }
}
