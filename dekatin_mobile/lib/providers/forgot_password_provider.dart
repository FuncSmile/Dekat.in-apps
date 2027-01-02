import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dekatin_mobile/providers/core_providers.dart';

enum ForgotPasswordStep { requestOtp, verifyAndReset }

class ForgotPasswordState {
  const ForgotPasswordState({
    this.step = ForgotPasswordStep.requestOtp,
    this.identifier = '',
    this.isBusy = false,
    this.errorMessage,
    this.infoMessage,
    this.otpTtlSeconds = 60,
    this.remainingSeconds = 0,
    this.cooldownSeconds = 0,
    this.completed = false,
  });

  final ForgotPasswordStep step;
  final String identifier;
  final bool isBusy;
  final String? errorMessage;
  final String? infoMessage;
  final int otpTtlSeconds;
  final int remainingSeconds;
  final int cooldownSeconds;
  final bool completed;

  bool get isOtpExpired =>
      step == ForgotPasswordStep.verifyAndReset && remainingSeconds <= 0;

  bool get canResend => !isBusy && cooldownSeconds <= 0;

  ForgotPasswordState copyWith({
    ForgotPasswordStep? step,
    String? identifier,
    bool? isBusy,
    String? errorMessage,
    String? infoMessage,
    int? otpTtlSeconds,
    int? remainingSeconds,
    int? cooldownSeconds,
    bool? completed,
    bool clearError = false,
    bool clearInfo = false,
  }) {
    return ForgotPasswordState(
      step: step ?? this.step,
      identifier: identifier ?? this.identifier,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
      otpTtlSeconds: otpTtlSeconds ?? this.otpTtlSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      completed: completed ?? this.completed,
    );
  }
}

class ForgotPasswordController extends Notifier<ForgotPasswordState> {
  Timer? _countdownTimer;

  @override
  ForgotPasswordState build() {
    ref.onDispose(_cancelTimer);
    return const ForgotPasswordState();
  }

  void _cancelTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void _startCountdown({required int ttl, required int cooldown}) {
    _cancelTimer();
    if (ttl <= 0 && cooldown <= 0) return;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final nextRemaining = state.remainingSeconds > 0
          ? state.remainingSeconds - 1
          : 0;
      final nextCooldown = state.cooldownSeconds > 0
          ? state.cooldownSeconds - 1
          : 0;
      state = state.copyWith(
        remainingSeconds: nextRemaining,
        cooldownSeconds: nextCooldown,
      );
      if (nextRemaining == 0 && nextCooldown == 0) {
        timer.cancel();
        _countdownTimer = null;
      }
    });
  }

  Future<bool> sendOtp(String identifier) async {
    final trimmed = identifier.trim();
    state = state.copyWith(
      identifier: trimmed,
      isBusy: true,
      clearError: true,
      clearInfo: true,
      completed: false,
    );

    try {
      final meta = await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(identifier: trimmed);
      state = state.copyWith(
        step: ForgotPasswordStep.verifyAndReset,
        identifier: trimmed,
        isBusy: false,
        otpTtlSeconds: meta.expiresInSeconds,
        remainingSeconds: meta.expiresInSeconds,
        cooldownSeconds: meta.cooldownSeconds,
        infoMessage:
            'Jika akun terdaftar dengan nomor WhatsApp aktif, kode OTP telah dikirim.',
      );
      _startCountdown(
        ttl: meta.expiresInSeconds,
        cooldown: meta.cooldownSeconds,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> resendOtp() async {
    if (!state.canResend || state.identifier.isEmpty) return false;
    return sendOtp(state.identifier);
  }

  Future<bool> submitReset({
    required String code,
    required String newPassword,
  }) async {
    state = state.copyWith(
      isBusy: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await ref
          .read(authRepositoryProvider)
          .resetPassword(
            identifier: state.identifier,
            code: code,
            newPassword: newPassword,
          );
      _cancelTimer();
      state = state.copyWith(
        isBusy: false,
        completed: true,
        remainingSeconds: 0,
        cooldownSeconds: 0,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  void backToIdentifier() {
    _cancelTimer();
    state = ForgotPasswordState(identifier: state.identifier);
  }
}

final forgotPasswordProvider =
    NotifierProvider.autoDispose<ForgotPasswordController, ForgotPasswordState>(
      ForgotPasswordController.new,
    );
