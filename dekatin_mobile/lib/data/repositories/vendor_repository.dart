import 'package:dio/dio.dart';

import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';

class VendorRepository {
  const VendorRepository(this._api);

  final ApiClient _api;

  Future<List<VendorCategory>> getCategories() async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/categories'),
    );
    return (data as List<dynamic>? ?? const [])
        .map((e) => VendorCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<VendorProfile> createVendor({
    required String businessName,
    required String categoryId,
    String? description,
    String? phoneNumber,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/vendors',
        data: {
          'business_name': businessName,
          'category_id': categoryId,
          if (description != null && description.isNotEmpty)
            'description': description,
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            'phone_number': phoneNumber,
        },
      ),
    );
    return VendorProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorProfile?> getMyVendor() async {
    try {
      final data = await _api.requestData(
        () => _api.dio.get<Map<String, dynamic>>('/vendors/me'),
      );
      return VendorProfile.fromJson(data as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) {
        return null;
      }
      rethrow;
    }
  }

  Future<VendorProfile> updateMyVendor({
    String? businessName,
    String? categoryId,
    String? description,
    String? phoneNumber,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.patch<Map<String, dynamic>>(
        '/vendors/me',
        data: {
          'business_name': ?businessName,
          'category_id': ?categoryId,
          'description': ?description,
          'phone_number': ?phoneNumber,
        },
      ),
    );
    return VendorProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorProfile> uploadVendorAvatar(String filePath) async {
    final formData = FormData.fromMap({
      'avatar': await MultipartFile.fromFile(filePath),
    });
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/vendors/me/avatar',
        data: formData,
      ),
    );
    return VendorProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorDetail> getVendorDetail(String vendorId) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/vendors/$vendorId'),
    );
    return VendorDetail.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorAvailability> startSelling() async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/vendors/me/start'),
    );
    return VendorAvailability.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorAvailability> pauseSelling() async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/vendors/me/pause'),
    );
    return VendorAvailability.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorAvailability> stopSelling() async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/vendors/me/stop'),
    );
    return VendorAvailability.fromJson(data as Map<String, dynamic>);
  }

  Future<PaginatedResult<VendorSession>> getMySessions({
    int page = 1,
    int perPage = 10,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>(
        '/vendors/me/sessions',
        queryParameters: {'page': page, 'per_page': perPage},
      ),
    );
    return PaginatedResult.fromJson(
      data as Map<String, dynamic>,
      VendorSession.fromJson,
    );
  }
}
