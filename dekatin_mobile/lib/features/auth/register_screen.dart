import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/auth_shell.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _navigateBack() {
    ref.read(authProvider.notifier).clearError();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/login');
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(authProvider.notifier)
        .register(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          phoneNumber: _phoneCtrl.text,
        );
    if (ok && mounted) {
      context.go('/customer/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final compact = MediaQuery.sizeOf(context).height < 680;
    final fieldGap = compact ? 10.0 : 14.0;

    return AuthShell(
      heroTitle: 'Mulai\nSekarang!',
      sheetTitle: 'Buat Akun Dekat.in',
      sheetSubtitle: 'Daftar dengan email untuk mulai melacak',
      showBackButton: true,
      onBack: _navigateBack,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (auth.errorMessage != null) ...[
              AuthErrorBanner(message: auth.errorMessage!),
              SizedBox(height: fieldGap),
            ],
            AuthInputField(
              controller: _nameCtrl,
              labelText: 'Nama Lengkap',
              hintText: 'Masukkan nama lengkap',
              prefixIcon: Icons.person_rounded,
              textInputAction: TextInputAction.next,
              validator: (v) {
                if (v == null || v.trim().length < 2) {
                  return 'Nama minimal 2 karakter';
                }
                return null;
              },
            ),
            SizedBox(height: fieldGap),
            AuthInputField(
              controller: _emailCtrl,
              labelText: 'Email',
              hintText: 'nama@email.com',
              prefixIcon: Icons.mail_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (v) {
                if (v == null || !v.contains('@')) {
                  return 'Masukkan email yang valid';
                }
                return null;
              },
            ),
            SizedBox(height: fieldGap),
            AuthInputField(
              controller: _phoneCtrl,
              labelText: 'Nomor WhatsApp',
              hintText: '08xxxxxxxxxx',
              prefixIcon: Icons.chat_rounded,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.length < 10 || digits.length > 15) {
                  return 'Masukkan nomor WhatsApp aktif (min. 10 digit)';
                }
                return null;
              },
            ),
            SizedBox(height: fieldGap),
            AuthInputField(
              controller: _passwordCtrl,
              labelText: 'Password (min. 8 karakter)',
              hintText: 'Minimal 8 karakter',
              prefixIcon: Icons.lock_rounded,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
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
                if (v == null || v.length < 8) {
                  return 'Password minimal 8 karakter';
                }
                return null;
              },
            ),
            SizedBox(height: fieldGap),
            AuthInputField(
              controller: _confirmCtrl,
              labelText: 'Konfirmasi Password',
              hintText: 'Ulangi password',
              prefixIcon: Icons.lock_reset_rounded,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AuthPalette.mutedInk,
                  size: 20,
                ),
              ),
              validator: (v) {
                if (v != _passwordCtrl.text) {
                  return 'Konfirmasi password tidak cocok';
                }
                return null;
              },
            ),
            SizedBox(height: compact ? 16 : 24),
            AuthPrimaryButton(
              label: 'Daftar',
              isBusy: auth.isBusy,
              onPressed: _submit,
            ),
            SizedBox(height: compact ? 12 : 18),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Sudah punya akun?',
                  style: TextStyle(
                    fontFamily: AuthPalette.bodyFont,
                    fontSize: 13.5,
                    color: AuthPalette.mutedInk,
                  ),
                ),
                TextButton(
                  onPressed: _navigateBack,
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
                    'Masuk',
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
