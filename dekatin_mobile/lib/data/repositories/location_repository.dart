import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';

class LocationRepository {
  const LocationRepository(this._api);

  final ApiClient _api;

  Future<VendorLocation> updateMyLocation({
    required double latitude,
    required double longitude,
    required double accuracy,
    double? speed,
    double? heading,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/locations/me',
        data: {
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'speed': ?speed,
          'heading': ?heading,
          'recorded_at': DateTime.now().toUtc().toIso8601String(),
        },
      ),
    );
    return VendorLocation.fromJson(data as Map<String, dynamic>);
  }

  Future<List<NearbyVendor>> findNearbyVendors({
    required double latitude,
    required double longitude,
    double radius = 500,
    String? categoryId,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>(
        '/locations/nearby',
        queryParameters: {
          'latitude': latitude,
          'longitude': longitude,
          'radius': radius,
          'category_id': ?categoryId,
        },
      ),
    );
    return (data as List<dynamic>? ?? const [])
        .map((e) => NearbyVendor.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
