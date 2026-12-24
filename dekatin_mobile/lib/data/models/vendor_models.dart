class VendorCategory {
  const VendorCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    this.icon,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final String? icon;
  final bool isActive;

  factory VendorCategory.fromJson(Map<String, dynamic> json) {
    return VendorCategory(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      description: json['description']?.toString(),
      icon: json['icon']?.toString(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class VendorScheduleItem {
  const VendorScheduleItem({
    required this.id,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.isActive,
    this.vendorId,
  });

  final String id;
  final String? vendorId;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final bool isActive;

  factory VendorScheduleItem.fromJson(Map<String, dynamic> json) {
    return VendorScheduleItem(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendor_id']?.toString(),
      dayOfWeek: (json['day_of_week'] as num?)?.toInt() ?? 0,
      startTime: json['start_time']?.toString() ?? '06:00',
      endTime: json['end_time']?.toString() ?? '11:00',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class VendorLocationSummary {
  const VendorLocationSummary({
    required this.latitude,
    required this.longitude,
    required this.locationStatus,
    required this.locationUpdatedAt,
    this.accuracy,
  });

  final double latitude;
  final double longitude;
  final double? accuracy;
  final String locationStatus;
  final DateTime locationUpdatedAt;

  factory VendorLocationSummary.fromJson(Map<String, dynamic> json) {
    return VendorLocationSummary(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      locationStatus: json['location_status']?.toString() ?? 'FRESH',
      locationUpdatedAt:
          DateTime.tryParse(json['location_updated_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class VendorProfile {
  const VendorProfile({
    required this.id,
    required this.userId,
    required this.businessName,
    required this.category,
    required this.verificationStatus,
    required this.availabilityStatus,
    required this.reviewCount,
    this.description,
    this.profileImage,
    this.phoneNumber,
    this.averageRating,
    this.activeSince,
    this.activeDurationSeconds,
  });

  final String id;
  final String userId;
  final String businessName;
  final String? description;
  final String? profileImage;
  final String? phoneNumber;
  final VendorCategory category;
  final String verificationStatus;
  final String availabilityStatus;
  final double? averageRating;
  final int reviewCount;
  final DateTime? activeSince;
  final int? activeDurationSeconds;

  bool get isActive => availabilityStatus == 'ACTIVE';
  bool get isPaused => availabilityStatus == 'PAUSED';
  bool get isOffline => availabilityStatus == 'OFFLINE';

  factory VendorProfile.fromJson(Map<String, dynamic> json) {
    return VendorProfile(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      businessName: json['business_name']?.toString() ?? '',
      description: json['description']?.toString(),
      profileImage: json['profile_image']?.toString(),
      phoneNumber: json['phone_number']?.toString(),
      category: VendorCategory.fromJson(
        json['category'] as Map<String, dynamic>,
      ),
      verificationStatus: json['verification_status']?.toString() ?? 'PENDING',
      availabilityStatus: json['availability_status']?.toString() ?? 'OFFLINE',
      averageRating: (json['average_rating'] as num?)?.toDouble(),
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      activeSince: DateTime.tryParse(json['active_since']?.toString() ?? ''),
      activeDurationSeconds: (json['active_duration_seconds'] as num?)?.toInt(),
    );
  }
}

class VendorDetail {
  const VendorDetail({
    required this.id,
    required this.businessName,
    required this.category,
    required this.verificationStatus,
    required this.availabilityStatus,
    required this.reviewCount,
    required this.schedules,
    this.description,
    this.profileImage,
    this.phoneNumber,
    this.averageRating,
    this.activeSince,
    this.activeDurationSeconds,
    this.latestLocation,
  });

  final String id;
  final String businessName;
  final String? description;
  final String? profileImage;
  final String? phoneNumber;
  final VendorCategory category;
  final String verificationStatus;
  final String availabilityStatus;
  final double? averageRating;
  final int reviewCount;
  final DateTime? activeSince;
  final int? activeDurationSeconds;
  final List<VendorScheduleItem> schedules;
  final VendorLocationSummary? latestLocation;

  bool get isActive => availabilityStatus == 'ACTIVE';

  factory VendorDetail.fromJson(Map<String, dynamic> json) {
    final rawLoc = json['latest_location'];
    return VendorDetail(
      id: json['id']?.toString() ?? '',
      businessName: json['business_name']?.toString() ?? '',
      description: json['description']?.toString(),
      profileImage: json['profile_image']?.toString(),
      phoneNumber: json['phone_number']?.toString(),
      category: VendorCategory.fromJson(
        json['category'] as Map<String, dynamic>,
      ),
      verificationStatus: json['verification_status']?.toString() ?? 'PENDING',
      availabilityStatus: json['availability_status']?.toString() ?? 'OFFLINE',
      averageRating: (json['average_rating'] as num?)?.toDouble(),
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      activeSince: DateTime.tryParse(json['active_since']?.toString() ?? ''),
      activeDurationSeconds: (json['active_duration_seconds'] as num?)?.toInt(),
      schedules: (json['schedules'] as List<dynamic>? ?? const [])
          .map((e) => VendorScheduleItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      latestLocation: rawLoc is Map<String, dynamic>
          ? VendorLocationSummary.fromJson(rawLoc)
          : null,
    );
  }
}

class VendorAvailability {
  const VendorAvailability({
    required this.vendorId,
    required this.availabilityStatus,
    this.activeSince,
    this.activeDurationSeconds,
  });

  final String vendorId;
  final String availabilityStatus;
  final DateTime? activeSince;
  final int? activeDurationSeconds;

  factory VendorAvailability.fromJson(Map<String, dynamic> json) {
    return VendorAvailability(
      vendorId: json['vendor_id']?.toString() ?? '',
      availabilityStatus: json['availability_status']?.toString() ?? 'OFFLINE',
      activeSince: DateTime.tryParse(json['active_since']?.toString() ?? ''),
      activeDurationSeconds: (json['active_duration_seconds'] as num?)?.toInt(),
    );
  }
}

class VendorSession {
  const VendorSession({
    required this.id,
    required this.startedAt,
    required this.status,
    required this.durationSeconds,
    this.endedAt,
  });

  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String status;
  final int durationSeconds;

  factory VendorSession.fromJson(Map<String, dynamic> json) {
    return VendorSession(
      id: json['id']?.toString() ?? '',
      startedAt:
          DateTime.tryParse(json['started_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      endedAt: DateTime.tryParse(json['ended_at']?.toString() ?? ''),
      status: json['status']?.toString() ?? 'ENDED',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
    );
  }
}
