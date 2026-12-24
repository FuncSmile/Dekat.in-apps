import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dekatin_mobile/core/config/app_config.dart';
import 'package:dekatin_mobile/core/location/location_service.dart';
import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/core/network/token_storage.dart';
import 'package:dekatin_mobile/core/network/ws_client.dart';
import 'package:dekatin_mobile/data/repositories/auth_repository.dart';
import 'package:dekatin_mobile/data/repositories/extra_repository.dart';
import 'package:dekatin_mobile/data/repositories/location_repository.dart';
import 'package:dekatin_mobile/data/repositories/request_repository.dart';
import 'package:dekatin_mobile/data/repositories/vendor_repository.dart';

final appConfigProvider = Provider<AppConfig>((ref) => const AppConfig());

/// Must be overridden in `main()` with an initialized [TokenStorage] instance.
final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => throw UnimplementedError('tokenStorageProvider must be overridden'),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    config: ref.watch(appConfigProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final wsClientProvider = Provider<DekatinWsClient>((ref) {
  final client = DekatinWsClient(
    config: ref.watch(appConfigProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});

final locationServiceProvider = Provider<LocationService>(
  (ref) => LocationService(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final vendorRepositoryProvider = Provider<VendorRepository>(
  (ref) => VendorRepository(ref.watch(apiClientProvider)),
);

final locationRepositoryProvider = Provider<LocationRepository>(
  (ref) => LocationRepository(ref.watch(apiClientProvider)),
);

final requestRepositoryProvider = Provider<RequestRepository>(
  (ref) => RequestRepository(ref.watch(apiClientProvider)),
);

final extraRepositoryProvider = Provider<ExtraRepository>(
  (ref) => ExtraRepository(ref.watch(apiClientProvider)),
);
