import 'package:flutter_test/flutter_test.dart';

import 'package:dekatin_mobile/core/config/app_config.dart';
import 'package:dekatin_mobile/core/update/app_update_models.dart';
import 'package:dekatin_mobile/core/utils/formatters.dart';
import 'package:dekatin_mobile/data/models/location_models.dart';
import 'package:dekatin_mobile/data/models/request_models.dart';
import 'package:dekatin_mobile/data/models/user_models.dart';

void main() {
  group('AppConfig', () {
    test('derives ws and wss URLs cleanly', () {
      const httpCfg = AppConfig(apiBaseUrl: 'http://10.0.2.2:8080');
      expect(httpCfg.restBaseUrl, 'http://10.0.2.2:8080/api/v1');
      expect(httpCfg.wsUrl, 'ws://10.0.2.2:8080/ws');

      const httpsCfg = AppConfig(apiBaseUrl: 'https://api.dekat.in');
      expect(httpsCfg.wsUrl, 'wss://api.dekat.in/ws');
    });
  });

  group('AppFormatters', () {
    test('formats distances, durations, days, and statuses', () {
      expect(AppFormatters.formatDistance(125.4), '125 m');
      expect(AppFormatters.formatDistance(1500), '1.5 km');
      expect(AppFormatters.formatDuration(3900), '1j 5m');
      expect(AppFormatters.formatDuration(300), '5 mnt');
      expect(AppFormatters.dayOfWeekLabel(1), 'Senin');
      expect(AppFormatters.requestStatusLabel('PENDING'), 'Menunggu');
      expect(AppFormatters.availabilityLabel('ACTIVE'), 'Sedang Berjualan');
    });
  });

  group('Models JSON parsing', () {
    test('parses AuthSession from backend contract', () {
      final session = AuthSession.fromJson({
        'user': {
          'id': 'u-1',
          'name': 'Budi',
          'email': 'budi@example.com',
          'roles': ['CUSTOMER', 'VENDOR'],
          'created_at': '2026-12-24T10:00:00Z',
          'updated_at': '2026-12-24T10:00:00Z',
        },
        'access_token': 'acc',
        'refresh_token': 'ref',
        'token_type': 'Bearer',
        'expires_in': 900,
      });
      expect(session.user.isCustomer, isTrue);
      expect(session.user.isVendor, isTrue);
      expect(session.accessToken, 'acc');
    });

    test('parses NearbyVendor and PaginatedResult<WaitRequestItem>', () {
      final nearby = NearbyVendor.fromJson({
        'vendor_id': 'v-1',
        'business_name': 'Bakso Pak Budi',
        'category_id': 'c-1',
        'category_name': 'Makanan',
        'category_slug': 'FOOD',
        'latitude': -6.201,
        'longitude': 106.817,
        'distance_meters': 125.0,
        'location_status': 'FRESH',
        'location_updated_at': '2026-12-24T10:00:00Z',
      });
      expect(nearby.businessName, 'Bakso Pak Budi');
      expect(nearby.locationStatus, 'FRESH');

      final page = PaginatedResult.fromJson({
        'items': [
          {
            'id': 'r-1',
            'buyer_id': 'u-1',
            'buyer_name': 'Siti',
            'vendor_id': 'v-1',
            'vendor_business_name': 'Bakso Pak Budi',
            'latitude': -6.2005,
            'longitude': 106.8168,
            'status': 'PENDING',
            'expires_at': '2026-12-24T10:10:00Z',
            'created_at': '2026-12-24T10:00:00Z',
          },
        ],
        'meta': {
          'page': 1,
          'per_page': 20,
          'total_items': 1,
          'total_pages': 1,
        },
      }, WaitRequestItem.fromJson);
      expect(page.items.length, 1);
      expect(page.items.first.isPending, isTrue);
      expect(page.totalItems, 1);
    });
  });

  group('AppUpdate', () {
    test('compareSemVer compares semantic versions numerically', () {
      expect(compareSemVer('1.0.0', '1.1.0'), lessThan(0));
      expect(compareSemVer('1.2.0', '1.10.0'), lessThan(0));
      expect(compareSemVer('v1.2.3+5', '1.2.3'), 0);
      expect(compareSemVer('2.0.0', '1.9.9'), greaterThan(0));
    });

    test('AppUpdateInfo evaluates none, optional, and forced states', () {
      const upToDateInfo = AppUpdateInfo(
        latestVersion: '1.0.0',
        minSupportedVersion: '1.0.0',
        forceUpdate: false,
        androidUrl: 'https://example.com/app.apk',
        iosUrl: '',
        releaseNotes: 'Up to date',
      );
      expect(upToDateInfo.evaluate('1.0.0'), AppUpdateUrgency.none);

      const optionalInfo = AppUpdateInfo(
        latestVersion: '1.2.0',
        minSupportedVersion: '1.0.0',
        forceUpdate: false,
        androidUrl: 'https://example.com/app.apk',
        iosUrl: '',
        releaseNotes: 'Fitur baru',
      );
      expect(optionalInfo.evaluate('1.0.0'), AppUpdateUrgency.optional);

      const forcedByFlagInfo = AppUpdateInfo(
        latestVersion: '1.2.0',
        minSupportedVersion: '1.0.0',
        forceUpdate: true,
        androidUrl: 'https://example.com/app.apk',
        iosUrl: '',
        releaseNotes: 'Perbaikan kritis',
      );
      expect(forcedByFlagInfo.evaluate('1.0.0'), AppUpdateUrgency.forced);

      const forcedByMinInfo = AppUpdateInfo(
        latestVersion: '1.5.0',
        minSupportedVersion: '1.2.0',
        forceUpdate: false,
        androidUrl: 'https://example.com/app.apk',
        iosUrl: '',
        releaseNotes: 'Versi lama tidak didukung',
      );
      expect(forcedByMinInfo.evaluate('1.1.0'), AppUpdateUrgency.forced);
      expect(forcedByMinInfo.evaluate('1.2.0'), AppUpdateUrgency.optional);
    });

    test('AppUpdateInfo.fromJson parses apk metadata and formats size', () {
      final info = AppUpdateInfo.fromJson({
        'latest_version': '1.3.0',
        'build_number': 7,
        'min_supported_version': '1.1.0',
        'force_update': false,
        'android_url': '/api/v1/app/download/android',
        'ios_url': '',
        'apk_sha256': '0123456789abcdef0123456789abcdef',
        'apk_size_bytes': 19293798,
        'release_notes': 'Unduhan langsung dari backend.',
      });
      expect(info.buildNumber, 7);
      expect(info.apkSha256, '0123456789abcdef0123456789abcdef');
      expect(info.formattedSize, '18.4 MB');
    });
  });
}
