import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/section_header.dart';
import 'package:dekatin_mobile/core/widgets/status_pill.dart';
import 'package:dekatin_mobile/core/widgets/workspace_avatar.dart';
import 'package:dekatin_mobile/providers/app_update_provider.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class CustomerProfileScreen extends ConsumerWidget {
  const CustomerProfileScreen({super.key});

  Future<void> _switchToVendor(BuildContext context, WidgetRef ref) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;

    await ref.read(vendorDashboardProvider.notifier).loadDashboard();
    final vendor = ref.read(vendorDashboardProvider).vendor;

    if (!context.mounted) return;
    if (vendor == null) {
      context.push('/vendor/onboarding');
    } else {
      await ref.read(authProvider.notifier).switchMode(AppMode.vendor);
      if (context.mounted) {
        context.go('/vendor/dashboard');
      }
    }
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phoneNumber ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Edit Profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Lengkap'),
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
          .read(authProvider.notifier)
          .updateProfile(
            name: nameCtrl.text.trim(),
            phoneNumber: phoneCtrl.text.trim(),
          );
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _pickAvatar(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    try {
      await ref.read(authProvider.notifier).uploadAvatar(picked.path);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal upload foto: $e')));
      }
    }
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Kamu perlu masuk lagi untuk melihat pedagang di sekitarmu.',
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

  String _roleLabel(String role) {
    return switch (role) {
      'VENDOR' => 'Pedagang',
      'CUSTOMER' => 'Pembeli',
      'ADMIN' => 'Admin',
      _ => role,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final config = ref.watch(appConfigProvider);
    final roles = user?.roles ?? const ['CUSTOMER'];
    final avatarUrl = user?.profileImage == null || user!.profileImage!.isEmpty
        ? null
        : config.resolveMediaUrl(user.profileImage);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Saya')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterSm,
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterXl,
        ),
        children: [
          DekatCard(
            backgroundColor: WorkspaceTheme.warmBand,
            borderColor: WorkspaceTheme.outlineVariant,
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Ganti foto profil',
                  child: GestureDetector(
                    onTap: () => _pickAvatar(context, ref),
                    child: WorkspaceAvatar(
                      radius: 34,
                      imageUrl: avatarUrl,
                      icon: Icons.person_rounded,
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
                        user?.name ?? '-',
                        style: WorkspaceTheme.headlineMobile(
                          color: WorkspaceTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email ?? '-',
                        style: WorkspaceTheme.bodySmall(
                          color: WorkspaceTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: WorkspaceTheme.gutterSm),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: roles
                            .map(
                              (role) => StatusPill(
                                label: _roleLabel(role),
                                tone: role == 'VENDOR'
                                    ? StatusTone.accent
                                    : StatusTone.info,
                                showDot: false,
                                icon: role == 'VENDOR'
                                    ? Icons.storefront_rounded
                                    : Icons.person_rounded,
                                compact: true,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: WorkspaceTheme.gutterXl),
          const SectionHeader(title: 'Mode & pengaturan'),
          const SizedBox(height: WorkspaceTheme.gutterMd),
          DekatCard(
            onTap: () => _switchToVendor(context, ref),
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
                    Icons.storefront_rounded,
                    color: WorkspaceTheme.primary,
                  ),
                ),
                const SizedBox(width: WorkspaceTheme.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.isVendor == true
                            ? 'Beralih ke Mode Pedagang'
                            : 'Aktifkan Mode Pedagang',
                        style: WorkspaceTheme.titleMedium(
                          color: WorkspaceTheme.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tidak perlu logout atau membuat akun baru',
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
          DekatCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _ProfileMenuTile(
                  icon: Icons.edit_outlined,
                  title: 'Edit Profil',
                  subtitle: 'Perbarui nama dan nomor telepon',
                  onTap: () => _showEditProfileDialog(context, ref),
                ),
                const Divider(height: 1),
                _ProfileMenuTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifikasi',
                  subtitle: 'Lihat kabar permintaan dan pedagang',
                  onTap: () => context.push('/notifications'),
                ),
                const Divider(height: 1),
                _ProfileMenuTile(
                  icon: Icons.system_update_outlined,
                  title: 'Cek Pembaruan',
                  subtitle: 'Versi saat ini v${config.appVersion}',
                  onTap: () async {
                    final result = await ref
                        .read(appUpdateProvider.notifier)
                        .checkForUpdate(manual: true);
                    if (!context.mounted) return;
                    if (result == ManualCheckResult.upToDate) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Aplikasi sudah versi terbaru (v${config.appVersion}).',
                          ),
                        ),
                      );
                    } else if (result == ManualCheckResult.failed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Gagal memeriksa pembaruan. Coba lagi nanti.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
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

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(WorkspaceTheme.radiusLg),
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
                borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
              ),
              child: Icon(icon, size: 20, color: WorkspaceTheme.primary),
            ),
            const SizedBox(width: WorkspaceTheme.gutterMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: WorkspaceTheme.titleMedium(
                      color: WorkspaceTheme.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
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
    );
  }
}
