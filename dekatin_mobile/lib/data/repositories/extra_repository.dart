import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/data/models/extra_models.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/data/models/vendor_models.dart';

class ExtraRepository {
  const ExtraRepository(this._api);

  final ApiClient _api;

  // Schedules
  Future<List<VendorScheduleItem>> getMySchedules() async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/vendors/me/schedules'),
    );
    return (data as List<dynamic>? ?? const [])
        .map((e) => VendorScheduleItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<VendorScheduleItem> createSchedule({
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    bool isActive = true,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/vendors/me/schedules',
        data: {
          'day_of_week': dayOfWeek,
          'start_time': startTime,
          'end_time': endTime,
          'is_active': isActive,
        },
      ),
    );
    return VendorScheduleItem.fromJson(data as Map<String, dynamic>);
  }

  Future<VendorScheduleItem> updateSchedule({
    required String id,
    int? dayOfWeek,
    String? startTime,
    String? endTime,
    bool? isActive,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.patch<Map<String, dynamic>>(
        '/vendors/me/schedules/$id',
        data: {
          'day_of_week': ?dayOfWeek,
          'start_time': ?startTime,
          'end_time': ?endTime,
          'is_active': ?isActive,
        },
      ),
    );
    return VendorScheduleItem.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteSchedule(String id) async {
    await _api.requestData(
      () => _api.dio.delete<Map<String, dynamic>>('/vendors/me/schedules/$id'),
    );
  }

  // Favorites
  Future<List<FavoriteVendor>> getFavorites() async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/favorites'),
    );
    return (data as List<dynamic>? ?? const [])
        .map((e) => FavoriteVendor.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addFavorite(String vendorId) async {
    await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>('/favorites/$vendorId'),
    );
  }

  Future<void> removeFavorite(String vendorId) async {
    await _api.requestData(
      () => _api.dio.delete<Map<String, dynamic>>('/favorites/$vendorId'),
    );
  }

  // Notifications
  Future<PaginatedResult<AppNotification>> getNotifications({
    bool unreadOnly = false,
    int page = 1,
    int perPage = 30,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>(
        '/notifications',
        queryParameters: {
          'unread_only': unreadOnly,
          'page': page,
          'per_page': perPage,
        },
      ),
    );
    return PaginatedResult.fromJson(
      data as Map<String, dynamic>,
      AppNotification.fromJson,
    );
  }

  Future<AppNotification> markNotificationRead(String id) async {
    final data = await _api.requestData(
      () => _api.dio.patch<Map<String, dynamic>>('/notifications/$id/read'),
    );
    return AppNotification.fromJson(data as Map<String, dynamic>);
  }

  // Reviews
  Future<PaginatedResult<VendorReview>> getVendorReviews(
    String vendorId,
  ) async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/vendors/$vendorId/reviews'),
    );
    return PaginatedResult.fromJson(
      data as Map<String, dynamic>,
      VendorReview.fromJson,
    );
  }

  Future<VendorReview> createReview({
    required String vendorId,
    required String waitRequestId,
    required int rating,
    String? comment,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/vendors/$vendorId/reviews',
        data: {
          'wait_request_id': waitRequestId,
          'rating': rating,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        },
      ),
    );
    return VendorReview.fromJson(data as Map<String, dynamic>);
  }

  // Reports
  Future<UserReport> createReport({
    required String vendorId,
    required String category,
    required String description,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/reports',
        data: {
          'vendor_id': vendorId,
          'category': category,
          'description': description,
        },
      ),
    );
    return UserReport.fromJson(data as Map<String, dynamic>);
  }

  Future<PaginatedResult<UserReport>> getMyReports() async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/reports/me'),
    );
    return PaginatedResult.fromJson(
      data as Map<String, dynamic>,
      UserReport.fromJson,
    );
  }
}
