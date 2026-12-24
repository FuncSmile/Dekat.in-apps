class FavoriteVendor {
  const FavoriteVendor({
    required this.vendorId,
    required this.businessName,
    required this.categoryId,
    required this.categoryName,
    required this.categorySlug,
    required this.verificationStatus,
    required this.availabilityStatus,
    required this.favoritedAt,
    this.profileImage,
    this.averageRating,
  });

  final String vendorId;
  final String businessName;
  final String categoryId;
  final String categoryName;
  final String categorySlug;
  final String? profileImage;
  final String verificationStatus;
  final String availabilityStatus;
  final double? averageRating;
  final DateTime favoritedAt;

  bool get isActive => availabilityStatus == 'ACTIVE';

  factory FavoriteVendor.fromJson(Map<String, dynamic> json) {
    return FavoriteVendor(
      vendorId: json['vendor_id']?.toString() ?? '',
      businessName: json['business_name']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
      categorySlug: json['category_slug']?.toString() ?? '',
      profileImage: json['profile_image']?.toString(),
      verificationStatus: json['verification_status']?.toString() ?? 'PENDING',
      availabilityStatus: json['availability_status']?.toString() ?? 'OFFLINE',
      averageRating: (json['average_rating'] as num?)?.toDouble(),
      favoritedAt:
          DateTime.tryParse(json['favorited_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.referenceId,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final String? referenceId;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      referenceId: json['reference_id']?.toString(),
      isRead: json['is_read'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class VendorReview {
  const VendorReview({
    required this.id,
    required this.vendorId,
    required this.userId,
    required this.userName,
    required this.waitRequestId,
    required this.rating,
    required this.createdAt,
    this.comment,
  });

  final String id;
  final String vendorId;
  final String userId;
  final String userName;
  final String waitRequestId;
  final int rating;
  final String? comment;
  final DateTime createdAt;

  factory VendorReview.fromJson(Map<String, dynamic> json) {
    return VendorReview(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendor_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      userName: json['user_name']?.toString() ?? '',
      waitRequestId: json['wait_request_id']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: json['comment']?.toString(),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class UserReport {
  const UserReport({
    required this.id,
    required this.vendorId,
    required this.vendorBusinessName,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String vendorId;
  final String vendorBusinessName;
  final String category;
  final String description;
  final String status;
  final DateTime createdAt;

  factory UserReport.fromJson(Map<String, dynamic> json) {
    return UserReport(
      id: json['id']?.toString() ?? '',
      vendorId: json['vendor_id']?.toString() ?? '',
      vendorBusinessName: json['vendor_business_name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'OTHER',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'PENDING',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
