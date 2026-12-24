import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'package:dekatin_mobile/core/network/ws_client.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';
import 'package:dekatin_mobile/providers/core_providers.dart';

final categoriesProvider = FutureProvider<List<VendorCategory>>((ref) async {
  return ref.read(vendorRepositoryProvider).getCategories();
});

class NearbyDiscoveryState {
  const NearbyDiscoveryState({
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 500,
    this.selectedCategoryId,
    this.searchQuery = '',
    this.vendors = const [],
    this.isLoading = false,
    this.errorMessage,
    this.usingFallbackLocation = false,
  });

  final double latitude;
  final double longitude;
  final double radiusMeters;
  final String? selectedCategoryId;
  final String searchQuery;
  final List<NearbyVendor> vendors;
  final bool isLoading;
  final String? errorMessage;
  final bool usingFallbackLocation;

  LatLng get center => LatLng(latitude, longitude);

  List<NearbyVendor> get filteredVendors {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) return vendors;
    return vendors.where((v) {
      return v.businessName.toLowerCase().contains(q) ||
          v.categoryName.toLowerCase().contains(q);
    }).toList();
  }

  NearbyDiscoveryState copyWith({
    double? latitude,
    double? longitude,
    double? radiusMeters,
    String? selectedCategoryId,
    bool clearCategory = false,
    String? searchQuery,
    List<NearbyVendor>? vendors,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? usingFallbackLocation,
  }) {
    return NearbyDiscoveryState(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      selectedCategoryId: clearCategory
          ? null
          : (selectedCategoryId ?? this.selectedCategoryId),
      searchQuery: searchQuery ?? this.searchQuery,
      vendors: vendors ?? this.vendors,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      usingFallbackLocation:
          usingFallbackLocation ?? this.usingFallbackLocation,
    );
  }
}

class NearbyDiscoveryController extends Notifier<NearbyDiscoveryState> {
  StreamSubscription<WsEvent>? _wsSub;
  final Distance _distance = const Distance();

  @override
  NearbyDiscoveryState build() {
    final cfg = ref.read(appConfigProvider);
    final ws = ref.read(wsClientProvider);

    _wsSub?.cancel();
    _wsSub = ws.events.listen(_handleWsEvent);
    ws.onReconnected = () => loadNearby();

    ref.onDispose(() {
      _wsSub?.cancel();
    });

    return NearbyDiscoveryState(
      latitude: cfg.defaultLatitude,
      longitude: cfg.defaultLongitude,
      radiusMeters: cfg.defaultRadiusMeters,
    );
  }

  Future<void> locateAndLoad() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final gps = await ref.read(locationServiceProvider).getCurrentPosition();
      if (gps != null) {
        state = state.copyWith(
          latitude: gps.latitude,
          longitude: gps.longitude,
          usingFallbackLocation: false,
        );
      } else {
        state = state.copyWith(usingFallbackLocation: true);
      }
    } catch (_) {
      state = state.copyWith(usingFallbackLocation: true);
    }
    await loadNearby();
  }

  Future<void> loadNearby() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await ref
          .read(locationRepositoryProvider)
          .findNearbyVendors(
            latitude: state.latitude,
            longitude: state.longitude,
            radius: state.radiusMeters,
            categoryId: state.selectedCategoryId,
          );
      ref
          .read(wsClientProvider)
          .subscribeNearby(
            latitude: state.latitude,
            longitude: state.longitude,
            radius: state.radiusMeters,
            categoryId: state.selectedCategoryId,
          );
      state = state.copyWith(vendors: items, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> setRadius(double radiusMeters) async {
    if (state.radiusMeters == radiusMeters) return;
    state = state.copyWith(radiusMeters: radiusMeters);
    await loadNearby();
  }

  Future<void> setCategory(String? categoryId) async {
    if (state.selectedCategoryId == categoryId) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(
        selectedCategoryId: categoryId,
        clearCategory: categoryId == null,
      );
    }
    await loadNearby();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void _handleWsEvent(WsEvent event) {
    if (event.type == 'VENDOR_LOCATION_UPDATED') {
      final p = event.payload;
      final vendorId = p['vendor_id']?.toString();
      final lat = (p['latitude'] as num?)?.toDouble();
      final lng = (p['longitude'] as num?)?.toDouble();
      final catId = p['category_id']?.toString();
      if (vendorId == null || lat == null || lng == null) return;

      final dist = _distance.as(
        LengthUnit.Meter,
        state.center,
        LatLng(lat, lng),
      );
      if (dist > state.radiusMeters) {
        state = state.copyWith(
          vendors: state.vendors.where((v) => v.vendorId != vendorId).toList(),
        );
        return;
      }

      if (state.selectedCategoryId != null &&
          catId != state.selectedCategoryId) {
        return;
      }

      final updatedAt =
          DateTime.tryParse(p['updated_at']?.toString() ?? '') ??
          DateTime.now().toUtc();
      final existingIdx = state.vendors.indexWhere(
        (v) => v.vendorId == vendorId,
      );
      final updatedList = [...state.vendors];
      if (existingIdx >= 0) {
        updatedList[existingIdx] = updatedList[existingIdx].copyWith(
          latitude: lat,
          longitude: lng,
          accuracy: (p['accuracy'] as num?)?.toDouble(),
          distanceMeters: dist,
          locationStatus: 'FRESH',
          locationUpdatedAt: updatedAt,
        );
      } else {
        updatedList.add(
          NearbyVendor(
            vendorId: vendorId,
            businessName: p['business_name']?.toString() ?? 'Pedagang',
            categoryId: catId ?? '',
            categoryName: '',
            categorySlug: '',
            latitude: lat,
            longitude: lng,
            accuracy: (p['accuracy'] as num?)?.toDouble(),
            distanceMeters: dist,
            locationStatus: 'FRESH',
            locationUpdatedAt: updatedAt,
          ),
        );
      }
      updatedList.sort(
        (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
      );
      state = state.copyWith(vendors: updatedList);
    } else if (event.type == 'VENDOR_STATUS_CHANGED') {
      final vendorId = event.payload['vendor_id']?.toString();
      final status = event.payload['availability_status']?.toString();
      if (vendorId != null && status != 'ACTIVE') {
        state = state.copyWith(
          vendors: state.vendors.where((v) => v.vendorId != vendorId).toList(),
        );
      }
    }
  }
}

final nearbyDiscoveryProvider =
    NotifierProvider<NearbyDiscoveryController, NearbyDiscoveryState>(
      NearbyDiscoveryController.new,
    );

class FavoritesController extends Notifier<AsyncValue<List<FavoriteVendor>>> {
  @override
  AsyncValue<List<FavoriteVendor>> build() {
    Future.microtask(load);
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    try {
      final items = await ref.read(extraRepositoryProvider).getFavorites();
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> toggle(String vendorId) async {
    final current = state.value ?? const <FavoriteVendor>[];
    final exists = current.any((f) => f.vendorId == vendorId);
    final repo = ref.read(extraRepositoryProvider);
    if (exists) {
      await repo.removeFavorite(vendorId);
    } else {
      await repo.addFavorite(vendorId);
    }
    await load();
  }
}

final favoritesProvider =
    NotifierProvider<FavoritesController, AsyncValue<List<FavoriteVendor>>>(
      FavoritesController.new,
    );

class BuyerRequestsController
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
          .listMyRequests(role: 'buyer');
      state = AsyncValue.data(page.items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> cancel(String requestId) async {
    await ref.read(requestRepositoryProvider).cancelRequest(requestId);
    await load();
  }

  Future<void> complete(String requestId) async {
    await ref.read(requestRepositoryProvider).completeRequest(requestId);
    await load();
  }
}

final buyerRequestsProvider =
    NotifierProvider<
      BuyerRequestsController,
      AsyncValue<List<WaitRequestItem>>
    >(BuyerRequestsController.new);

class NotificationsController
    extends Notifier<AsyncValue<List<AppNotification>>> {
  @override
  AsyncValue<List<AppNotification>> build() {
    Future.microtask(load);
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    try {
      final page = await ref.read(extraRepositoryProvider).getNotifications();
      state = AsyncValue.data(page.items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> markRead(String id) async {
    await ref.read(extraRepositoryProvider).markNotificationRead(id);
    await load();
  }
}

final notificationsProvider =
    NotifierProvider<
      NotificationsController,
      AsyncValue<List<AppNotification>>
    >(NotificationsController.new);
