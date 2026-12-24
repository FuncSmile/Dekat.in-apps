import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dekatin_mobile/data/models/user_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

enum AppMode { customer, vendor }

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.onboardingCompleted = false,
    this.user,
    this.activeMode = AppMode.customer,
    this.isBusy = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final bool onboardingCompleted;
  final UserProfile? user;
  final AppMode activeMode;
  final bool isBusy;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    bool? onboardingCompleted,
    UserProfile? user,
    AppMode? activeMode,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      user: clearUser ? null : (user ?? this.user),
      activeMode: activeMode ?? this.activeMode,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    return const AuthState();
  }

  Future<void> bootstrap() async {
    final storage = ref.read(tokenStorageProvider);
    final onboardingDone = storage.onboardingCompleted;
    final savedMode = storage.activeMode == 'vendor'
        ? AppMode.vendor
        : AppMode.customer;

    final token = storage.accessToken;
    if (token == null || token.isEmpty) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: onboardingDone,
        activeMode: AppMode.customer,
      );
      return;
    }

    try {
      final user = await ref.read(authRepositoryProvider).getMe();
      final effectiveMode = savedMode == AppMode.vendor && user.isVendor
          ? AppMode.vendor
          : AppMode.customer;
      ref.read(wsClientProvider).connect();
      state = AuthState(
        status: AuthStatus.authenticated,
        onboardingCompleted: true,
        user: user,
        activeMode: effectiveMode,
      );
    } catch (_) {
      await storage.clearTokens();
      state = AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: onboardingDone,
        activeMode: AppMode.customer,
      );
    }
  }

  Future<void> completeOnboarding() async {
    await ref.read(tokenStorageProvider).setOnboardingCompleted(true);
    state = state.copyWith(onboardingCompleted: true);
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .login(email: email.trim(), password: password);
      await ref
          .read(tokenStorageProvider)
          .saveTokens(
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
          );
      await ref.read(tokenStorageProvider).setOnboardingCompleted(true);
      ref.read(wsClientProvider).connect();
      state = AuthState(
        status: AuthStatus.authenticated,
        onboardingCompleted: true,
        user: session.user,
        activeMode: AppMode.customer,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String? phoneNumber,
  }) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .register(
            name: name.trim(),
            email: email.trim(),
            password: password,
            phoneNumber: phoneNumber?.trim(),
          );
      await ref
          .read(tokenStorageProvider)
          .saveTokens(
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
          );
      await ref.read(tokenStorageProvider).setOnboardingCompleted(true);
      ref.read(wsClientProvider).connect();
      state = AuthState(
        status: AuthStatus.authenticated,
        onboardingCompleted: true,
        user: session.user,
        activeMode: AppMode.customer,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    final storage = ref.read(tokenStorageProvider);
    final refreshToken = storage.refreshToken;
    try {
      await ref.read(authRepositoryProvider).logout(refreshToken: refreshToken);
    } catch (_) {
      // Clear local session even if backend token was already expired.
    }
    ref.read(wsClientProvider).disconnect();
    await storage.clearTokens();
    await storage.setActiveMode('customer');
    state = AuthState(
      status: AuthStatus.unauthenticated,
      onboardingCompleted: true,
      activeMode: AppMode.customer,
    );
  }

  Future<void> refreshUser() async {
    if (!state.isAuthenticated) return;
    try {
      final user = await ref.read(authRepositoryProvider).getMe();
      state = state.copyWith(user: user);
    } catch (_) {
      // Keep cached user on transient error.
    }
  }

  Future<void> updateProfile({String? name, String? phoneNumber}) async {
    final updated = await ref
        .read(authRepositoryProvider)
        .updateProfile(name: name, phoneNumber: phoneNumber);
    state = state.copyWith(user: updated);
  }

  Future<void> uploadAvatar(String filePath) async {
    final updated = await ref
        .read(authRepositoryProvider)
        .uploadAvatar(filePath);
    state = state.copyWith(user: updated);
  }

  Future<void> switchMode(AppMode mode) async {
    await ref
        .read(tokenStorageProvider)
        .setActiveMode(mode == AppMode.vendor ? 'vendor' : 'customer');
    state = state.copyWith(activeMode: mode);
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
