import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dekatin_mobile/core/update/app_update_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

enum ManualCheckResult { updateAvailable, upToDate, failed }

class AppUpdateState {
  const AppUpdateState({
    this.isChecking = false,
    this.currentVersion = '1.0.0',
    this.info,
    this.urgency = AppUpdateUrgency.none,
    this.dismissedVersion,
  });

  final bool isChecking;
  final String currentVersion;
  final AppUpdateInfo? info;
  final AppUpdateUrgency urgency;
  final String? dismissedVersion;

  bool get shouldShowDialog {
    final currentInfo = info;
    if (currentInfo == null) return false;
    if (urgency == AppUpdateUrgency.forced) return true;
    if (urgency == AppUpdateUrgency.optional) {
      return dismissedVersion != currentInfo.latestVersion;
    }
    return false;
  }

  AppUpdateState copyWith({
    bool? isChecking,
    String? currentVersion,
    AppUpdateInfo? info,
    AppUpdateUrgency? urgency,
    String? dismissedVersion,
    bool clearDismissed = false,
  }) {
    return AppUpdateState(
      isChecking: isChecking ?? this.isChecking,
      currentVersion: currentVersion ?? this.currentVersion,
      info: info ?? this.info,
      urgency: urgency ?? this.urgency,
      dismissedVersion: clearDismissed
          ? null
          : (dismissedVersion ?? this.dismissedVersion),
    );
  }
}

class AppUpdateController extends Notifier<AppUpdateState> {
  @override
  AppUpdateState build() {
    final config = ref.read(appConfigProvider);
    final storage = ref.read(tokenStorageProvider);
    return AppUpdateState(
      currentVersion: config.appVersion,
      dismissedVersion: storage.dismissedUpdateVersion,
    );
  }

  Future<ManualCheckResult> checkForUpdate({bool manual = false}) async {
    if (state.isChecking) return ManualCheckResult.upToDate;
    final config = ref.read(appConfigProvider);
    final storage = ref.read(tokenStorageProvider);

    state = state.copyWith(isChecking: true, currentVersion: config.appVersion);

    try {
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>(
            '/app/version',
            options: Options(
              sendTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
            ),
          );
      final body = response.data;
      final data = body?['data'];
      if (data is! Map<String, dynamic>) {
        state = state.copyWith(isChecking: false);
        return ManualCheckResult.failed;
      }

      final info = AppUpdateInfo.fromJson(data);
      final urgency = info.evaluate(config.appVersion);
      final hasUpdate = urgency != AppUpdateUrgency.none;

      if (manual && hasUpdate) {
        await storage.setDismissedUpdateVersion(null);
      }

      state = AppUpdateState(
        isChecking: false,
        currentVersion: config.appVersion,
        info: info,
        urgency: urgency,
        dismissedVersion: (manual && hasUpdate)
            ? null
            : storage.dismissedUpdateVersion,
      );

      return hasUpdate
          ? ManualCheckResult.updateAvailable
          : ManualCheckResult.upToDate;
    } catch (_) {
      state = state.copyWith(isChecking: false);
      return ManualCheckResult.failed;
    }
  }

  Future<void> dismissOptionalUpdate() async {
    final currentInfo = state.info;
    if (currentInfo == null || state.urgency != AppUpdateUrgency.optional) {
      return;
    }
    await ref
        .read(tokenStorageProvider)
        .setDismissedUpdateVersion(currentInfo.latestVersion);
    state = state.copyWith(dismissedVersion: currentInfo.latestVersion);
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateController, AppUpdateState>(
  AppUpdateController.new,
);
