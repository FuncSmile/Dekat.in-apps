import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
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
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Lengkapi profil usaha Anda untuk mulai membagikan lokasi saat berjualan.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              if (dashboard.errorMessage != null) ...[
                Text(
                  dashboard.errorMessage!,
                  style: const TextStyle(color: AppTheme.danger),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Usaha',
                  hintText: 'Contoh: Bakso Keliling Pak Budi',
                ),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Nama usaha minimal 2 karakter'
                    : null,
              ),
              const SizedBox(height: 14),
              categoriesAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (err, _) => Text('Gagal memuat kategori: $err'),
                data: (categories) => DropdownButtonFormField<String>(
                  initialValue: _selectedCategoryId,
                  decoration: const InputDecoration(
                    labelText: 'Kategori Dagangan',
                  ),
                  items: categories
                      .map(
                        (c) =>
                            DropdownMenuItem(value: c.id, child: Text(c.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedCategoryId = v),
                  validator: (v) => v == null ? 'Pilih kategori usaha' : null,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi Singkat (opsional)',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor Kontak (opsional)',
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: dashboard.isActionBusy ? null : _submit,
                child: Text(
                  dashboard.isActionBusy
                      ? 'Menyimpan...'
                      : 'Simpan & Buka Dashboard',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
