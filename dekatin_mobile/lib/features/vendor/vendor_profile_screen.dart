import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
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
    try {
      await ref
          .read(vendorDashboardProvider.notifier)
          .uploadAvatar(picked.path);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal upload foto: $e')));
      }
    }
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
        scrollable: true,
        title: const Text('Edit Profil Usaha'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Usaha'),
            ),
            const SizedBox(height: WorkspaceTheme.gutterMd),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
            ),
            const SizedBox(height: WorkspaceTheme.gutterMd),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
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
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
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

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Kamu perlu masuk lagi untuk mengelola lapak dan melihat permintaan pembeli.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              backgroundColor: WorkspaceTheme.danger,
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(authProvider.notifier).logout();
    if (context.mounted) {
      context.go('/login');
    }
  }

  String _verificationLabel(String status) {
    return switch (status) {
      'VERIFIED' => 'Terverifikasi',
      'PENDING' => 'Menunggu verifikasi',
      'REJECTED' => 'Ditolak',
      'SUSPENDED' => 'Ditangguhkan',
      _ => status,
    };
  }

  StatusTone _verificationTone(String status) {
    return switch (status) {
      'VERIFIED' => StatusTone.success,
      'PENDING' => StatusTone.warning,
      'REJECTED' || 'SUSPENDED' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vendor = ref.watch(vendorDashboardProvider).vendor;
    final config = ref.watch(appConfigProvider);
    final avatarUrl =
        vendor?.profileImage == null || vendor!.profileImage!.isEmpty
        ? null
        : config.resolveMediaUrl(vendor.profileImage);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Usaha')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterSm,
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterXl,
        ),
        children: [
          if (vendor != null)
            DekatCard(
              backgroundColor: WorkspaceTheme.warmBand,
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: true,
                    label: 'Ganti foto usaha',
                    child: GestureDetector(
                      onTap: () => _pickImage(context, ref),
                      child: WorkspaceAvatar(
                        radius: 34,
                        imageUrl: avatarUrl,
                        showEditBadge: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: WorkspaceTheme.gutterLg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vendor.businessName,
                          style: WorkspaceTheme.headlineMobile(
                            color: WorkspaceTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vendor.category.name,
                          style: WorkspaceTheme.bodyMedium(
                            color: WorkspaceTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: WorkspaceTheme.gutterSm),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            StatusPill(
                              label: _verificationLabel(
                                vendor.verificationStatus,
                              ),
                              tone: _verificationTone(
                                vendor.verificationStatus,
                              ),
                              compact: true,
                            ),
                            if (vendor.averageRating != null)
                              StatusPill(
                                label:
                                    '${vendor.averageRating!.toStringAsFixed(1)} (${vendor.reviewCount})',
                                tone: StatusTone.accent,
                                showDot: false,
                                icon: Icons.star_rounded,
                                compact: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            DekatCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: WorkspaceTheme.warmBand,
                          borderRadius: BorderRadius.circular(
                            WorkspaceTheme.radiusMd,
                          ),
                        ),
                        child: const Icon(
                          Icons.storefront_outlined,
                          color: WorkspaceTheme.primary,
                        ),
                      ),
                      const SizedBox(width: WorkspaceTheme.gutterMd),
                      Expanded(
                        child: Text(
                          'Profil usaha belum tersedia. Lengkapi dulu agar pembeli bisa menemukan lapakmu.',
                          style: WorkspaceTheme.bodyMedium(
                            color: WorkspaceTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: WorkspaceTheme.gutterMd),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/vendor/onboarding'),
                    icon: const Icon(Icons.add_business_rounded, size: 18),
                    label: const Text('Buat Profil Pedagang'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: WorkspaceTheme.gutterXl),
          const SectionHeader(title: 'Mode & pengaturan'),
          const SizedBox(height: WorkspaceTheme.gutterMd),
          DekatCard(
            onTap: () async {
              await ref
                  .read(authProvider.notifier)
                  .switchMode(AppMode.customer);
              if (context.mounted) {
                context.go('/customer/home');
              }
            },
            backgroundColor: WorkspaceTheme.primary,
            borderColor: WorkspaceTheme.primaryContainer,
            radius: WorkspaceTheme.radiusXl,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: WorkspaceTheme.warmBand,
                    borderRadius: BorderRadius.circular(
                      WorkspaceTheme.radiusMd,
                    ),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: WorkspaceTheme.primary,
                  ),
                ),
                const SizedBox(width: WorkspaceTheme.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Beralih ke Mode Pembeli',
                        style: WorkspaceTheme.titleMedium(
                          color: WorkspaceTheme.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Kembali mencari pedagang di sekitar tanpa logout',
                        style: WorkspaceTheme.bodySmall(
                          color: WorkspaceTheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: WorkspaceTheme.gutterSm),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: WorkspaceTheme.onPrimary,
                  size: 20,
                ),
              ],
            ),
          ),
          const SizedBox(height: WorkspaceTheme.gutterMd),
          if (vendor != null)
            DekatCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(WorkspaceTheme.radiusLg),
                onTap: () => _editVendorDialog(context, ref),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: WorkspaceTheme.gutterLg,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: WorkspaceTheme.warmBand,
                          borderRadius: BorderRadius.circular(
                            WorkspaceTheme.radiusMd,
                          ),
                        ),
                        child: const Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: WorkspaceTheme.primary,
                        ),
                      ),
                      const SizedBox(width: WorkspaceTheme.gutterMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Edit Profil Usaha',
                              style: WorkspaceTheme.titleMedium(
                                color: WorkspaceTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Perbarui nama, deskripsi, dan kontak',
                              style: WorkspaceTheme.bodySmall(
                                color: WorkspaceTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: WorkspaceTheme.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: WorkspaceTheme.gutterXl),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: WorkspaceTheme.danger,
              side: BorderSide(
                color: WorkspaceTheme.danger.withValues(alpha: 0.4),
              ),
            ),
            onPressed: () => _confirmLogout(context, ref),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }
}
