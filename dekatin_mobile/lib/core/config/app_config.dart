import 'package:flutter/foundation.dart';

/// Centralized runtime configuration for Dekat.in mobile/web app.
/// Override backend host at build/run time with:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080`
class AppConfig {
  const AppConfig({
    this.apiBaseUrl = const String.fromEnvironment('API_BASE_URL') != ''
        ? const String.fromEnvironment('API_BASE_URL')
        : (kIsWeb ? 'http://localhost:8080' : 'http://10.0.2.2:8080'),
    this.appVersion = const String.fromEnvironment(
      'APP_VERSION',
      defaultValue: '1.0.0',
    ),
    this.defaultLatitude = -6.200000,
    this.defaultLongitude = 106.816666,
    this.defaultRadiusMeters = 500,
    this.vendorLocationInterval = const Duration(seconds: 12),
  });

  final String apiBaseUrl;
  final String appVersion;
  final double defaultLatitude;
  final double defaultLongitude;
  final double defaultRadiusMeters;
  final Duration vendorLocationInterval;

  String get restBaseUrl => '$apiBaseUrl/api/v1';

  String get wsUrl {
    final uri = Uri.parse(apiBaseUrl);
    final wsScheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri.replace(scheme: wsScheme, path: '/ws', query: null).toString();
  }

  String resolveMediaUrl(String? pathOrUrl) {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return '';
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    return '$apiBaseUrl$pathOrUrl';
  }
}
