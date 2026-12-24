import 'dart:async';

import 'package:dio/dio.dart';

import 'package:dekatin_mobile/core/config/app_config.dart';
import 'package:dekatin_mobile/core/network/token_storage.dart';

/// Structured error mapped from PRD Section 11.1 backend error envelope.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.code = 'UNKNOWN_ERROR',
    this.statusCode,
    this.details = const [],
  });

  final String message;
  final String code;
  final int? statusCode;
  final List<String> details;

  factory ApiException.fromDio(DioException err) {
    final status = err.response?.statusCode;
    final data = err.response?.data;
    if (data is Map<String, dynamic>) {
      final message = data['message']?.toString() ?? 'Permintaan gagal';
      final errorObj = data['error'];
      String code = 'API_ERROR';
      final detailMessages = <String>[];
      if (errorObj is Map<String, dynamic>) {
        code = errorObj['code']?.toString() ?? code;
        final rawDetails = errorObj['details'];
        if (rawDetails is List) {
          for (final item in rawDetails) {
            if (item is Map<String, dynamic> && item['message'] != null) {
              detailMessages.add(item['message'].toString());
            }
          }
        }
      }
      return ApiException(
        message: detailMessages.isNotEmpty ? detailMessages.first : message,
        code: code,
        statusCode: status,
        details: detailMessages,
      );
    }

    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        message: 'Koneksi ke server timeout. Silakan coba lagi.',
        code: 'TIMEOUT',
      );
    }

    if (err.type == DioExceptionType.connectionError) {
      return const ApiException(
        message: 'Tidak dapat terhubung ke server Dekat.in.',
        code: 'NETWORK_ERROR',
      );
    }

    return ApiException(
      message: err.message ?? 'Terjadi kesalahan jaringan',
      code: 'NETWORK_ERROR',
      statusCode: status,
    );
  }

  @override
  String toString() => message;
}

/// Dio HTTP client with automatic Bearer token injection and single-flight JWT refresh.
class ApiClient {
  ApiClient({required this.config, required this.tokenStorage}) {
    dio = Dio(
      BaseOptions(
        baseUrl: config.restBaseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Accept': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final isAuthPublic =
              options.path.endsWith('/auth/login') ||
              options.path.endsWith('/auth/register') ||
              options.path.endsWith('/auth/refresh');
          final token = tokenStorage.accessToken;
          if (!isAuthPublic && token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final req = error.requestOptions;
          final isRetry = req.extra['_retried'] == true;
          final isAuthPath =
              req.path.endsWith('/auth/login') ||
              req.path.endsWith('/auth/register') ||
              req.path.endsWith('/auth/refresh');

          if (status == 401 && !isRetry && !isAuthPath) {
            final refreshed = await _refreshTokensOnce();
            if (refreshed) {
              req.extra['_retried'] = true;
              req.headers['Authorization'] =
                  'Bearer ${tokenStorage.accessToken}';
              try {
                final response = await dio.fetch<dynamic>(req);
                handler.resolve(response);
                return;
              } on DioException catch (retryErr) {
                handler.next(retryErr);
                return;
              }
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final AppConfig config;
  final TokenStorage tokenStorage;
  late final Dio dio;

  Completer<bool>? _refreshCompleter;

  Future<bool> _refreshTokensOnce() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final refreshToken = tokenStorage.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshDio = Dio(BaseOptions(baseUrl: config.restBaseUrl));
      final resp = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = resp.data?['data'];
      if (data is Map<String, dynamic>) {
        final newAccess = data['access_token']?.toString();
        final newRefresh = data['refresh_token']?.toString();
        if (newAccess != null && newRefresh != null) {
          await tokenStorage.saveTokens(
            accessToken: newAccess,
            refreshToken: newRefresh,
          );
          completer.complete(true);
          return true;
        }
      }
      await tokenStorage.clearTokens();
      completer.complete(false);
      return false;
    } catch (_) {
      await tokenStorage.clearTokens();
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  /// Execute request and unwrap the standard `{ success, message, data }` envelope.
  Future<dynamic> requestData(
    Future<Response<Map<String, dynamic>>> Function() fn,
  ) async {
    try {
      final response = await fn();
      return response.data?['data'];
    } on DioException catch (err) {
      throw ApiException.fromDio(err);
    }
  }
}
