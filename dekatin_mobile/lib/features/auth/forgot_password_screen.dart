import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/features/auth/auth_shell.dart';
import 'package:dekatin_mobile/providers/forgot_password_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialIdentifier});

  final String? initialIdentifier;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _identifierFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final TextEditingController _identifierCtrl;
  final _codeCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _identifierCtrl = TextEditingController(
      text: widget.initialIdentifier?.trim() ?? '',
    );
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _codeCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _navigateBack() {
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

  String _formatCountdown(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = (clamped ~/ 60).toString().padLeft(2, '0');
    final seconds = (clamped % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _handleSendOtp() async {
    if (!(_identifierFormKey.currentState?.validate() ?? false)) return;
    await ref.read(forgotPasswordProvider.notifier).sendOtp(
      _identifierCtrl.text,
    );
  }

  Future<void> _handleResetPassword() async {
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(forgotPasswordProvider.notifier)
        .submitReset(
          code: _codeCtrl.text,
          newPassword: _newPasswordCtrl.text,
        );
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Password berhasil diperbarui. Silakan masuk kembali.'),
      ),
    );
    _navigateBack();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(forgotPasswordProvider);
    final isStepTwo = state.step == ForgotPasswordStep.verifyAndReset;

    return AuthShell(
      heroTitle: 'Atur Ulang\nPassword',
      sheetTitle: isStepTwo ? 'Verifikasi Kode OTP' : 'Lupa Password',
      sheetSubtitle: isStepTwo
          ? 'Masukkan kode 6 digit dari WhatsApp untuk ${state.identifier}'
          : 'Kami kirim kode OTP 6 digit ke WhatsApp terdaftar (berlaku 1 menit)',
      showBackButton: true,
      onBack: isStepTwo
          ? () => ref.read(forgotPasswordProvider.notifier).backToIdentifier()
          : _navigateBack,
      child: isStepTwo ? _buildResetForm(state) : _buildRequestForm(state),
    );
  }

  Widget _buildRequestForm(ForgotPasswordState state) {
    return Form(
      key: _identifierFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.errorMessage != null) ...[
            AuthErrorBanner(message: state.errorMessage!),
            const SizedBox(height: 16),
          ],
          AuthInputField(
            controller: _identifierCtrl,
            labelText: 'Email atau Nomor WhatsApp',
            hintText: 'nama@email.com / 08xxxxxxxxxx',
            prefixIcon: Icons.chat_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleSendOtp(),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) {
                return 'Email atau nomor WhatsApp wajib diisi';
              }
              if (value.contains('@')) {
                if (value.length < 5) return 'Format email tidak valid';
                return null;
              }
              final digits = value.replaceAll(RegExp(r'\D'), '');
              if (digits.length < 9) {
                return 'Masukkan email atau nomor WhatsApp yang valid';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            label: 'Kirim Kode OTP',
            isBusy: state.isBusy,
            onPressed: _handleSendOtp,
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Ingat password Anda?',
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
                  'Kembali masuk',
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
    );
  }

  Widget _buildResetForm(ForgotPasswordState state) {
    final expired = state.isOtpExpired;
    final statusBg = expired
        ? AuthPalette.danger.withValues(alpha: 0.1)
        : AuthPalette.skyTop;
    final statusFg = expired ? AuthPalette.danger : AuthPalette.iconGreen;

    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                expired
                    ? 'Kode kedaluwarsa — kirim ulang'
                    : 'Berlaku ${_formatCountdown(state.remainingSeconds)}',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusFg,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (state.infoMessage != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AuthPalette.skyTop,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AuthPalette.cloud,
                ),
              ),
              child: Text(
                state.infoMessage!,
                style: const TextStyle(
                  fontFamily: AuthPalette.bodyFont,
                  fontSize: 12.5,
                  color: AuthPalette.primaryInk,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (state.errorMessage != null) ...[
            AuthErrorBanner(message: state.errorMessage!),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _codeCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 3,
              color: AuthPalette.primaryInk,
            ),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: AuthPalette.fieldFill,
              labelText: 'Kode OTP (6 digit)',
              hintText: '123456',
              prefixIcon: SizedBox(
                width: 56,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.pin_rounded,
                      size: 20,
                      color: AuthPalette.iconGreen,
                    ),
                    const SizedBox(width: 12),
                    Container(width: 1, height: 22, color: AuthPalette.divider),
                  ],
                ),
              ),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(
                  color: AuthPalette.fieldBorder,
                  width: 1.2,
                ),
              ),
              enabledBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(
                  color: AuthPalette.fieldBorder,
                  width: 1.2,
                ),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide(
                  color: AuthPalette.primaryInk,
                  width: 1.6,
                ),
              ),
            ),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.length != 6) {
                return 'Kode OTP harus 6 digit angka';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          AuthInputField(
            controller: _newPasswordCtrl,
            labelText: 'Password Baru (min. 8 karakter)',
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
                return 'Password baru minimal 8 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          AuthInputField(
            controller: _confirmCtrl,
            labelText: 'Konfirmasi Password Baru',
            hintText: 'Ulangi password baru',
            prefixIcon: Icons.lock_reset_rounded,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleResetPassword(),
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
              if (v != _newPasswordCtrl.text) {
                return 'Konfirmasi password tidak cocok';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          AuthPrimaryButton(
            label: 'Simpan Password Baru',
            isBusy: state.isBusy,
            onPressed: _handleResetPassword,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: state.canResend
                    ? () =>
                          ref.read(forgotPasswordProvider.notifier).resendOtp()
                    : null,
                style: TextButton.styleFrom(
                  foregroundColor: AuthPalette.iconGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                child: Text(
                  state.canResend
                      ? 'Kirim ulang kode'
                      : 'Kirim ulang (${state.cooldownSeconds}d)',
                  style: const TextStyle(
                    fontFamily: AuthPalette.bodyFont,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => ref
                    .read(forgotPasswordProvider.notifier)
                    .backToIdentifier(),
                style: TextButton.styleFrom(
                  foregroundColor: AuthPalette.mutedInk,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                child: const Text(
                  'Ganti akun',
                  style: TextStyle(
                    fontFamily: AuthPalette.bodyFont,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
