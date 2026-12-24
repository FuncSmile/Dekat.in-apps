class NearbyVendor {
  const NearbyVendor({
    required this.vendorId,
    required this.businessName,
    required this.categoryId,
    required this.categoryName,
    required this.categorySlug,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.locationStatus,
    required this.locationUpdatedAt,
    this.profileImage,
    this.accuracy,
  });

  final String vendorId;
  final String businessName;
  final String categoryId;
  final String categoryName;
  final String categorySlug;
  final String? profileImage;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double distanceMeters;
  final String locationStatus;
  final DateTime locationUpdatedAt;

  NearbyVendor copyWith({
    double? latitude,
    double? longitude,
    double? accuracy,
    double? distanceMeters,
    String? locationStatus,
    DateTime? locationUpdatedAt,
  }) {
    return NearbyVendor(
      vendorId: vendorId,
      businessName: businessName,
      categoryId: categoryId,
      categoryName: categoryName,
      categorySlug: categorySlug,
      profileImage: profileImage,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      locationStatus: locationStatus ?? this.locationStatus,
      locationUpdatedAt: locationUpdatedAt ?? this.locationUpdatedAt,
    );
  }

  factory NearbyVendor.fromJson(Map<String, dynamic> json) {
    return NearbyVendor(
      vendorId: json['vendor_id']?.toString() ?? '',
      businessName: json['business_name']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
      categorySlug: json['category_slug']?.toString() ?? '',
      profileImage: json['profile_image']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      distanceMeters: (json['distance_meters'] as num?)?.toDouble() ?? 0,
      locationStatus: json['location_status']?.toString() ?? 'FRESH',
      locationUpdatedAt:
          DateTime.tryParse(json['location_updated_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class VendorLocation {
  const VendorLocation({
    required this.vendorId,
    required this.latitude,
    required this.longitude,
    required this.locationStatus,
    required this.locationUpdatedAt,
    required this.receivedAt,
    this.accuracy,
    this.speed,
    this.heading,
  });

  final String vendorId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final String locationStatus;
  final DateTime locationUpdatedAt;
  final DateTime receivedAt;

  factory VendorLocation.fromJson(Map<String, dynamic> json) {
    return VendorLocation(
      vendorId: json['vendor_id']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      speed: (json['speed'] as num?)?.toDouble(),
      heading: (json['heading'] as num?)?.toDouble(),
      locationStatus: json['location_status']?.toString() ?? 'FRESH',
      locationUpdatedAt:
          DateTime.tryParse(json['location_updated_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      receivedAt:
          DateTime.tryParse(json['received_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
