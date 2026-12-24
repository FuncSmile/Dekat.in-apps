import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';

class RequestRepository {
  const RequestRepository(this._api);

  final ApiClient _api;

  Future<WaitRequestItem> createRequest({
    required String vendorId,
    required double latitude,
    required double longitude,
    String? note,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/requests',
        data: {
          'vendor_id': vendorId,
          'latitude': latitude,
          'longitude': longitude,
          if (note != null && note.isNotEmpty) 'note': note,
        },
      ),
    );
    return WaitRequestItem.fromJson(data as Map<String, dynamic>);
  }

  Future<PaginatedResult<WaitRequestItem>> listMyRequests({
    String? role,
    String? status,
    int page = 1,
    int perPage = 30,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>(
        '/requests/me',
        queryParameters: {
          'role': ?role,
          'status': ?status,
          'page': page,
          'per_page': perPage,
        },
      ),
    );
    return PaginatedResult.fromJson(
      data as Map<String, dynamic>,
      WaitRequestItem.fromJson,
    );
  }

  Future<WaitRequestItem> acceptRequest(String requestId) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/requests/$requestId/accept'),
    );
    return WaitRequestItem.fromJson(data as Map<String, dynamic>);
  }

  Future<WaitRequestItem> rejectRequest(String requestId) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/requests/$requestId/reject'),
    );
    return WaitRequestItem.fromJson(data as Map<String, dynamic>);
  }

  Future<WaitRequestItem> cancelRequest(String requestId) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/requests/$requestId/cancel'),
    );
    return WaitRequestItem.fromJson(data as Map<String, dynamic>);
  }

  Future<WaitRequestItem> completeRequest(String requestId) async {
    final data = await _api.requestData(
      () =>
          _api.dio.post<Map<String, dynamic>>('/requests/$requestId/complete'),
    );
    return WaitRequestItem.fromJson(data as Map<String, dynamic>);
  }
}
