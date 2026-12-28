import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/auth_shell.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    final savedEmail = ref.read(tokenStorageProvider).rememberedEmail;
    if (savedEmail != null && savedEmail.trim().isNotEmpty) {
      _emailCtrl.text = savedEmail;
      _rememberMe = true;
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref
        .read(tokenStorageProvider)
        .setRememberedEmail(_rememberMe ? _emailCtrl.text : null);
    final ok = await ref
        .read(authProvider.notifier)
        .login(email: _emailCtrl.text, password: _passwordCtrl.text);
    if (ok && mounted) {
      context.go('/customer/home');
    }
  }

  void _showForgotPasswordSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AuthPalette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AuthPalette.divider,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AuthPalette.skyTop,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.lock_reset_rounded,
                    color: AuthPalette.iconGreen,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Bantuan Lupa Password',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AuthPalette.bodyFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AuthPalette.primaryInk,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Untuk saat ini pemulihan password belum tersedia langsung di aplikasi. '
                'Silakan hubungi tim dukungan atau admin Dekat.in dengan menyertakan email terdaftar Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AuthPalette.bodyFont,
                  fontSize: 14,
                  height: 1.45,
                  color: AuthPalette.mutedInk,
                ),
              ),
              const SizedBox(height: 20),
              AuthPrimaryButton(
                label: 'Mengerti',
                isBusy: false,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    return AuthShell(
      heroTitle: 'Selamat\nDatang',
      sheetTitle: 'Masuk ke Dekat.in',
      sheetSubtitle: 'Masuk dengan email terdaftar',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (auth.errorMessage != null) ...[
              AuthErrorBanner(message: auth.errorMessage!),
              const SizedBox(height: 16),
            ],
            AuthInputField(
              controller: _emailCtrl,
              labelText: 'Email',
              hintText: 'nama@email.com',
              prefixIcon: Icons.mail_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Email wajib diisi';
                }
                if (!v.contains('@')) return 'Format email tidak valid';
                return null;
              },
            ),
            const SizedBox(height: 16),
            AuthInputField(
              controller: _passwordCtrl,
              labelText: 'Password',
              hintText: 'Masukkan password',
              prefixIcon: Icons.lock_rounded,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AuthPalette.mutedInk,
                  size: 20,
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Password wajib diisi';
                return null;
              },
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _rememberMe = !_rememberMe),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: _rememberMe,
                              activeColor: AuthPalette.iconGreen,
                              side: const BorderSide(
                                color: AuthPalette.fieldBorder,
                                width: 1.4,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (v) =>
                                  setState(() => _rememberMe = v ?? false),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Ingat saya',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: AuthPalette.bodyFont,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AuthPalette.primaryInk,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: _showForgotPasswordSheet,
                    style: TextButton.styleFrom(
                      foregroundColor: AuthPalette.primaryInk,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Lupa password?',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AuthPalette.bodyFont,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            AuthPrimaryButton(
              label: 'Masuk',
              isBusy: auth.isBusy,
              onPressed: _submit,
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Divider(color: AuthPalette.divider, height: 1),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'atau',
                    style: TextStyle(
                      fontFamily: AuthPalette.bodyFont,
                      fontSize: 12.5,
                      color: AuthPalette.mutedInk.withValues(alpha: 0.9),
                    ),
                  ),
                ),
                const Expanded(
                  child: Divider(color: AuthPalette.divider, height: 1),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Belum punya akun?',
                  style: TextStyle(
                    fontFamily: AuthPalette.bodyFont,
                    fontSize: 13.5,
                    color: AuthPalette.mutedInk,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    ref.read(authProvider.notifier).clearError();
                    context.push('/register');
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AuthPalette.primaryInk,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Daftar',
                    style: TextStyle(
                      fontFamily: AuthPalette.bodyFont,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
