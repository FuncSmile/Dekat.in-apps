import 'package:flutter/foundation.dart';

/// Urgency level determined by comparing the running app version with backend policy.
enum AppUpdateUrgency { none, optional, forced }

/// Compares two SemVer strings (`major.minor.patch`), stripping optional leading
/// `v`/`V`, `+build` metadata, and `-prerelease` suffixes.
int compareSemVer(String a, String b) {
  final partsA = _parseVersionParts(a);
  final partsB = _parseVersionParts(b);

  for (var i = 0; i < 3; i++) {
    final diff = partsA[i].compareTo(partsB[i]);
    if (diff != 0) return diff;
  }
  return 0;
}

List<int> _parseVersionParts(String raw) {
  var cleaned = raw.trim();
  if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
    cleaned = cleaned.substring(1);
  }
  final plusIndex = cleaned.indexOf('+');
  if (plusIndex >= 0) cleaned = cleaned.substring(0, plusIndex);
  final dashIndex = cleaned.indexOf('-');
  if (dashIndex >= 0) cleaned = cleaned.substring(0, dashIndex);

  final segments = cleaned.split('.');
  return List<int>.generate(3, (index) {
    if (index >= segments.length) return 0;
    return int.tryParse(segments[index].trim()) ?? 0;
  });
}

/// Metadata returned from `GET /api/v1/app/version`.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.minSupportedVersion,
    required this.forceUpdate,
    required this.androidUrl,
    required this.iosUrl,
    required this.releaseNotes,
    this.buildNumber,
    this.apkSha256,
    this.apkSizeBytes,
  });

  final String latestVersion;
  final String minSupportedVersion;
  final bool forceUpdate;
  final String androidUrl;
  final String iosUrl;
  final String releaseNotes;
  final int? buildNumber;
  final String? apkSha256;
  final int? apkSizeBytes;

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawSha = json['apk_sha256']?.toString().trim();
    return AppUpdateInfo(
      latestVersion: json['latest_version']?.toString() ?? '1.0.0',
      minSupportedVersion:
          json['min_supported_version']?.toString() ?? '1.0.0',
      forceUpdate: json['force_update'] == true,
      androidUrl: json['android_url']?.toString() ?? '',
      iosUrl: json['ios_url']?.toString() ?? '',
      releaseNotes: json['release_notes']?.toString() ?? '',
      buildNumber: (json['build_number'] as num?)?.toInt(),
      apkSha256: (rawSha == null || rawSha.isEmpty) ? null : rawSha,
      apkSizeBytes: (json['apk_size_bytes'] as num?)?.toInt(),
    );
  }

  /// Formats [apkSizeBytes] into a readable MB/KB label when available.
  String? get formattedSize {
    final bytes = apkSizeBytes;
    if (bytes == null || bytes <= 0) return null;
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  /// Picks the appropriate download link for the given platform, falling back
  /// gracefully to whichever URL is configured.
  String downloadUrlForTargetPlatform(TargetPlatform platform) {
    final isIos =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    if (isIos) {
      return iosUrl.trim().isNotEmpty ? iosUrl.trim() : androidUrl.trim();
    }
    return androidUrl.trim().isNotEmpty ? androidUrl.trim() : iosUrl.trim();
  }

  /// Evaluates whether the running [currentVersion] requires an update.
  AppUpdateUrgency evaluate(String currentVersion) {
    if (compareSemVer(currentVersion, minSupportedVersion) < 0) {
      return AppUpdateUrgency.forced;
    }
    if (compareSemVer(currentVersion, latestVersion) < 0) {
      return forceUpdate ? AppUpdateUrgency.forced : AppUpdateUrgency.optional;
    }
    return AppUpdateUrgency.none;
  }
}
