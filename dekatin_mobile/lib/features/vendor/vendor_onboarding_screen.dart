import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/workspace_theme.dart';
import 'package:dekatin_mobile/core/widgets/dekat_card.dart';
import 'package:dekatin_mobile/core/widgets/state_views.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/customer_providers.dart';
import 'package:dekatin_mobile/providers/vendor_providers.dart';

class VendorOnboardingScreen extends ConsumerStatefulWidget {
  const VendorOnboardingScreen({super.key});

  @override
  ConsumerState<VendorOnboardingScreen> createState() =>
      _VendorOnboardingScreenState();
}

class _VendorOnboardingScreenState
    extends ConsumerState<VendorOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String? _selectedCategoryId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) return;

    final ok = await ref
        .read(vendorDashboardProvider.notifier)
        .createProfile(
          businessName: _nameCtrl.text.trim(),
          categoryId: _selectedCategoryId!,
          description: _descCtrl.text.trim(),
          phoneNumber: _phoneCtrl.text.trim(),
        );
    if (ok && mounted) {
      await ref.read(authProvider.notifier).refreshUser();
      await ref.read(authProvider.notifier).switchMode(AppMode.vendor);
      if (mounted) {
        context.go('/vendor/dashboard');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final dashboard = ref.watch(vendorDashboardProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Mode Pedagang')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterSm,
          WorkspaceTheme.pageMargin,
          WorkspaceTheme.gutterXl,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _VendorOnboardingHero(),
              if (dashboard.errorMessage != null) ...[
                const SizedBox(height: WorkspaceTheme.gutterMd),
                InfoBanner(
                  message: dashboard.errorMessage!,
                  tone: InfoBannerTone.danger,
                ),
              ],
              const SizedBox(height: WorkspaceTheme.gutterLg),
              DekatCard(
                padding: const EdgeInsets.all(WorkspaceTheme.gutterLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Informasi usaha',
                      style: WorkspaceTheme.titleMedium(
                        color: WorkspaceTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    TextFormField(
                      controller: _nameCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama Usaha',
                        hintText: 'Contoh: Bakso Keliling Pak Budi',
                        prefixIcon: Icon(Icons.storefront_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Nama usaha minimal 2 karakter'
                          : null,
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    categoriesAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: LinearProgressIndicator(),
                      ),
                      error: (err, _) => const InfoBanner(
                        message: 'Kategori dagangan belum bisa dimuat.',
                        tone: InfoBannerTone.warning,
                      ),
                      data: (categories) => DropdownButtonFormField<String>(
                        initialValue: _selectedCategoryId,
                        decoration: const InputDecoration(
                          labelText: 'Kategori Dagangan',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: categories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedCategoryId = v),
                        validator: (v) =>
                            v == null ? 'Pilih kategori usaha' : null,
                      ),
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi Singkat (opsional)',
                        hintText: 'Ceritakan dagangan khas kamu',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: WorkspaceTheme.gutterMd),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Kontak (opsional)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterXl),
              FilledButton.icon(
                onPressed: dashboard.isActionBusy ? null : _submit,
                icon: const Icon(Icons.storefront_rounded, size: 18),
                label: Text(
                  dashboard.isActionBusy
                      ? 'Menyimpan...'
                      : 'Simpan & Buka Dashboard',
                ),
              ),
              const SizedBox(height: WorkspaceTheme.gutterMd),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.swap_horiz_rounded,
                    size: 16,
                    color: WorkspaceTheme.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Kamu bisa kembali ke mode pembeli kapan saja.',
                      textAlign: TextAlign.center,
                      style: WorkspaceTheme.bodySmall(
                        color: WorkspaceTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VendorOnboardingHero extends StatelessWidget {
  const _VendorOnboardingHero();

  @override
  Widget build(BuildContext context) {
    return DekatCard(
      backgroundColor: WorkspaceTheme.warmBand,
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: WorkspaceTheme.primary,
              borderRadius: BorderRadius.circular(WorkspaceTheme.radiusMd),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: WorkspaceTheme.onPrimary,
            ),
          ),
          const SizedBox(width: WorkspaceTheme.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mulai berjualan di sekitar',
                  style: WorkspaceTheme.headlineMd(
                    color: WorkspaceTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: WorkspaceTheme.gutterXs),
                Text(
                  'Lengkapi profil usaha agar pembeli mudah mengenali daganganmu saat kamu aktif.',
                  style: WorkspaceTheme.bodyMedium(
                    color: WorkspaceTheme.textSecondary,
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
