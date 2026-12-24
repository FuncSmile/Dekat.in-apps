import 'package:dio/dio.dart';

import 'package:dekatin_mobile/core/network/api_client.dart';
import 'package:dekatin_mobile/data/models/user_models.dart';

class AuthRepository {
  const AuthRepository(this._api);

  final ApiClient _api;

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
    String? phoneNumber,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'name': name,
          'email': email,
          'password': password,
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            'phone_number': phoneNumber,
        },
      ),
    );
    return AuthSession.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email, 'password': password},
      ),
    );
    return AuthSession.fromJson(data as Map<String, dynamic>);
  }

  Future<void> logout({String? refreshToken}) async {
    await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/auth/logout',
        data: {'refresh_token': ?refreshToken},
      ),
    );
  }

  Future<UserProfile> getMe() async {
    final data = await _api.requestData(
      () => _api.dio.get<Map<String, dynamic>>('/auth/me'),
    );
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> updateProfile({String? name, String? phoneNumber}) async {
    final data = await _api.requestData(
      () => _api.dio.patch<Map<String, dynamic>>(
        '/users/me',
        data: {'name': ?name, 'phone_number': ?phoneNumber},
      ),
    );
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> uploadAvatar(String filePath) async {
    final formData = FormData.fromMap({
      'avatar': await MultipartFile.fromFile(filePath),
    });
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/users/me/avatar',
        data: formData,
      ),
    );
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<List<RoleItem>> activateRole(String role) async {
    final data = await _api.requestData(
      () => _api.dio.post<Map<String, dynamic>>(
        '/users/me/roles',
        data: {'role': role},
      ),
    );
    final rawRoles =
        (data as Map<String, dynamic>)['roles'] as List<dynamic>? ?? const [];
    return rawRoles
        .map((e) => RoleItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
