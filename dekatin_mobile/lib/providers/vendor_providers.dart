import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dekatin_mobile/core/network/ws_client.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

class VendorDashboardState {
  const VendorDashboardState({
    this.vendor,
    this.sessions = const [],
    this.lastLocation,
    this.isLoading = false,
    this.isActionBusy = false,
    this.errorMessage,
    this.statusMessage,
  });

  final VendorProfile? vendor;
  final List<VendorSession> sessions;
  final VendorLocation? lastLocation;
  final bool isLoading;
  final bool isActionBusy;
  final String? errorMessage;
  final String? statusMessage;

  bool get hasProfile => vendor != null;

  VendorDashboardState copyWith({
    VendorProfile? vendor,
    bool clearVendor = false,
    List<VendorSession>? sessions,
    VendorLocation? lastLocation,
    bool clearLocation = false,
    bool? isLoading,
    bool? isActionBusy,
    String? errorMessage,
    bool clearError = false,
    String? statusMessage,
    bool clearStatus = false,
  }) {
    return VendorDashboardState(
      vendor: clearVendor ? null : (vendor ?? this.vendor),
      sessions: sessions ?? this.sessions,
      lastLocation: clearLocation ? null : (lastLocation ?? this.lastLocation),
      isLoading: isLoading ?? this.isLoading,
      isActionBusy: isActionBusy ?? this.isActionBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
    );
  }
}

class VendorDashboardController extends Notifier<VendorDashboardState> {
  Timer? _gpsTimer;

  @override
  VendorDashboardState build() {
    ref.onDispose(_stopGpsTimer);
    return const VendorDashboardState();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final vendor = await ref.read(vendorRepositoryProvider).getMyVendor();
      List<VendorSession> sessions = const [];
      if (vendor != null) {
        final sessionPage = await ref
            .read(vendorRepositoryProvider)
            .getMySessions(perPage: 10);
        sessions = sessionPage.items;
        if (vendor.isActive) {
          _startGpsTimer();
        } else {
          _stopGpsTimer();
        }
      } else {
        _stopGpsTimer();
      }
      state = state.copyWith(
        vendor: vendor,
        clearVendor: vendor == null,
        sessions: sessions,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<bool> createProfile({
    required String businessName,
    required String categoryId,
    String? description,
    String? phoneNumber,
  }) async {
    state = state.copyWith(isActionBusy: true, clearError: true);
    try {
      final vendor = await ref
          .read(vendorRepositoryProvider)
          .createVendor(
            businessName: businessName,
            categoryId: categoryId,
            description: description,
            phoneNumber: phoneNumber,
          );
      state = state.copyWith(vendor: vendor, isActionBusy: false);
      return true;
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<void> updateProfile({
    String? businessName,
    String? categoryId,
    String? description,
    String? phoneNumber,
  }) async {
    state = state.copyWith(isActionBusy: true, clearError: true);
    try {
      final updated = await ref
          .read(vendorRepositoryProvider)
          .updateMyVendor(
            businessName: businessName,
            categoryId: categoryId,
            description: description,
            phoneNumber: phoneNumber,
          );
      state = state.copyWith(
        vendor: updated,
        isActionBusy: false,
        statusMessage: 'Profil usaha berhasil diperbarui.',
      );
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
    }
  }

  Future<void> uploadAvatar(String filePath) async {
    state = state.copyWith(isActionBusy: true, clearError: true);
    try {
      final updated = await ref
          .read(vendorRepositoryProvider)
          .uploadVendorAvatar(filePath);
      state = state.copyWith(vendor: updated, isActionBusy: false);
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
    }
  }

  Future<void> startSelling() async {
    state = state.copyWith(
      isActionBusy: true,
      clearError: true,
      clearStatus: true,
    );
    try {
      await ref.read(vendorRepositoryProvider).startSelling();
      await loadDashboard();
      await sendCurrentLocation();
      _startGpsTimer();
      state = state.copyWith(
        isActionBusy: false,
        statusMessage: 'Mode berjualan aktif! Lokasi sedang dibagikan.',
      );
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
    }
  }

  Future<void> pauseSelling() async {
    state = state.copyWith(
      isActionBusy: true,
      clearError: true,
      clearStatus: true,
    );
    _stopGpsTimer();
    try {
      await ref.read(vendorRepositoryProvider).pauseSelling();
      await loadDashboard();
      state = state.copyWith(
        isActionBusy: false,
        statusMessage: 'Mode berjualan dijeda sementara.',
      );
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
    }
  }

  Future<void> stopSelling() async {
    state = state.copyWith(
      isActionBusy: true,
      clearError: true,
      clearStatus: true,
    );
    _stopGpsTimer();
    try {
      await ref.read(vendorRepositoryProvider).stopSelling();
      await loadDashboard();
      state = state.copyWith(
        isActionBusy: false,
        clearLocation: true,
        statusMessage:
            'Mode berjualan dihentikan. Lokasi Anda tidak lagi dibagikan.',
      );
    } catch (e) {
      state = state.copyWith(isActionBusy: false, errorMessage: e.toString());
    }
  }

  Future<void> sendCurrentLocation() async {
    final vendor = state.vendor;
    if (vendor == null || !vendor.isActive) return;

    try {
      final cfg = ref.read(appConfigProvider);
      final gps = await ref.read(locationServiceProvider).getCurrentPosition();
      final lat = gps?.latitude ?? cfg.defaultLatitude;
      final lng = gps?.longitude ?? cfg.defaultLongitude;
      final accuracy = gps?.accuracy ?? 12.0;

      final saved = await ref
          .read(locationRepositoryProvider)
          .updateMyLocation(
            latitude: lat,
            longitude: lng,
            accuracy: accuracy,
            speed: gps?.speed,
            heading: gps?.heading,
          );
      state = state.copyWith(lastLocation: saved, clearError: true);
    } catch (e) {
      state = state.copyWith(errorMessage: 'Gagal memperbarui lokasi: $e');
    }
  }

  void _startGpsTimer() {
    _gpsTimer?.cancel();
    final interval = ref.read(appConfigProvider).vendorLocationInterval;
    _gpsTimer = Timer.periodic(interval, (_) => sendCurrentLocation());
  }

  void _stopGpsTimer() {
    _gpsTimer?.cancel();
    _gpsTimer = null;
  }
}

final vendorDashboardProvider =
    NotifierProvider<VendorDashboardController, VendorDashboardState>(
      VendorDashboardController.new,
    );

class VendorRequestsController
    extends Notifier<AsyncValue<List<WaitRequestItem>>> {
  StreamSubscription<WsEvent>? _wsSub;

  @override
  AsyncValue<List<WaitRequestItem>> build() {
    _wsSub?.cancel();
    _wsSub = ref.read(wsClientProvider).events.listen((event) {
      if (event.type.startsWith('WAIT_REQUEST_')) {
        load();
      }
    });
    ref.onDispose(() => _wsSub?.cancel());
    Future.microtask(load);
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    try {
      final page = await ref
          .read(requestRepositoryProvider)
          .listMyRequests(role: 'vendor');
      state = AsyncValue.data(page.items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> accept(String id) async {
    await ref.read(requestRepositoryProvider).acceptRequest(id);
    await load();
  }

  Future<void> reject(String id) async {
    await ref.read(requestRepositoryProvider).rejectRequest(id);
    await load();
  }

  Future<void> complete(String id) async {
    await ref.read(requestRepositoryProvider).completeRequest(id);
    await load();
  }
}

final vendorRequestsProvider =
    NotifierProvider<
      VendorRequestsController,
      AsyncValue<List<WaitRequestItem>>
    >(VendorRequestsController.new);

class VendorSchedulesController
    extends Notifier<AsyncValue<List<VendorScheduleItem>>> {
  @override
  AsyncValue<List<VendorScheduleItem>> build() {
    Future.microtask(load);
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    try {
      final list = await ref.read(extraRepositoryProvider).getMySchedules();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> create({
    required int dayOfWeek,
    required String startTime,
    required String endTime,
  }) async {
    await ref
        .read(extraRepositoryProvider)
        .createSchedule(
          dayOfWeek: dayOfWeek,
          startTime: startTime,
          endTime: endTime,
        );
    await load();
  }

  Future<void> toggleActive(VendorScheduleItem item, bool isActive) async {
    await ref
        .read(extraRepositoryProvider)
        .updateSchedule(id: item.id, isActive: isActive);
    await load();
  }

  Future<void> remove(String id) async {
    await ref.read(extraRepositoryProvider).deleteSchedule(id);
    await load();
  }
}

final vendorSchedulesProvider =
    NotifierProvider<
      VendorSchedulesController,
      AsyncValue<List<VendorScheduleItem>>
    >(VendorSchedulesController.new);
