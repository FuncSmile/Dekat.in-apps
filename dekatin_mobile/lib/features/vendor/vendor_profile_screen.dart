import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorProfileScreen extends ConsumerWidget {
  const VendorProfileScreen({super.key});

  Future<void> _pickImage(BuildContext context, WidgetRef ref) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    await ref.read(vendorDashboardProvider.notifier).uploadAvatar(picked.path);
  }

  Future<void> _editVendorDialog(BuildContext context, WidgetRef ref) async {
    final vendor = ref.read(vendorDashboardProvider).vendor;
    if (vendor == null) return;

    final nameCtrl = TextEditingController(text: vendor.businessName);
    final descCtrl = TextEditingController(text: vendor.description ?? '');
    final phoneCtrl = TextEditingController(text: vendor.phoneNumber ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profil Usaha'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Usaha'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              decoration: const InputDecoration(labelText: 'Nomor Telepon'),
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
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await ref
          .read(vendorDashboardProvider.notifier)
          .updateProfile(
            businessName: nameCtrl.text.trim(),
            description: descCtrl.text.trim(),
            phoneNumber: phoneCtrl.text.trim(),
          );
    }
    nameCtrl.dispose();
    descCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vendor = ref.watch(vendorDashboardProvider).vendor;
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Usaha')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (vendor != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _pickImage(context, ref),
                      child: CircleAvatar(
                        radius: 32,
                        backgroundColor: AppTheme.primaryLight,
                        backgroundImage:
                            vendor.profileImage != null &&
                                vendor.profileImage!.isNotEmpty
                            ? NetworkImage(
                                config.resolveMediaUrl(vendor.profileImage),
                              )
                            : null,
                        child:
                            (vendor.profileImage == null ||
                                vendor.profileImage!.isEmpty)
                            ? const Icon(
                                Icons.storefront_rounded,
                                size: 30,
                                color: AppTheme.primary,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vendor.businessName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            vendor.category.name,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Chip(
                            label: Text(
                              'Verifikasi: ${vendor.verificationStatus}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.person_rounded,
                    color: AppTheme.primary,
                  ),
                  title: const Text(
                    'Beralih ke Mode Pembeli',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Kembali mencari pedagang di sekitar tanpa logout',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await ref
                        .read(authProvider.notifier)
                        .switchMode(AppMode.customer);
                    if (context.mounted) {
                      context.go('/customer/home');
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit Profil Usaha'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _editVendorDialog(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
            icon: const Icon(Icons.logout_rounded, color: AppTheme.danger),
            label: const Text(
              'Keluar',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );
  }
}
