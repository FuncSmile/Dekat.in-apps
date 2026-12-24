import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';

class CustomerFavoritesScreen extends ConsumerWidget {
  const CustomerFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pedagang Favorit')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(favoritesProvider.notifier).load(),
        child: favoritesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Gagal memuat favorit: $err')),
          data: (favorites) {
            if (favorites.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.favorite_outline_rounded,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Belum ada pedagang favorit',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(height: 4),
                  Center(
                    child: Text(
                      'Simpan pedagang langganan untuk mendapat notifikasi saat aktif.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: favorites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final fav = favorites[idx];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.primaryLight,
                      child: Icon(
                        Icons.storefront_rounded,
                        color: AppTheme.primary,
                      ),
                    ),
                    title: Text(
                      fav.businessName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${fav.categoryName} • ${AppFormatters.availabilityLabel(fav.availabilityStatus)}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.favorite_rounded,
                        color: AppTheme.danger,
                      ),
                      onPressed: () => ref
                          .read(favoritesProvider.notifier)
                          .toggle(fav.vendorId),
                    ),
                    onTap: () => context.push('/vendor-detail/${fav.vendorId}'),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
