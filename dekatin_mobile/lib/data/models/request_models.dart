class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.page,
    required this.perPage,
    required this.totalItems,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int perPage;
  final int totalItems;
  final int totalPages;

  factory PaginatedResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    final meta = json['meta'] as Map<String, dynamic>? ?? const {};
    return PaginatedResult(
      items: rawItems
          .map((e) => itemParser(e as Map<String, dynamic>))
          .toList(),
      page: (meta['page'] as num?)?.toInt() ?? 1,
      perPage: (meta['per_page'] as num?)?.toInt() ?? 20,
      totalItems: (meta['total_items'] as num?)?.toInt() ?? rawItems.length,
      totalPages: (meta['total_pages'] as num?)?.toInt() ?? 1,
    );
  }
}

class WaitRequestItem {
  const WaitRequestItem({
    required this.id,
    required this.buyerId,
    required this.buyerName,
    required this.vendorId,
    required this.vendorBusinessName,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.expiresAt,
    required this.createdAt,
    this.distanceMeters,
    this.note,
    this.respondedAt,
    this.completedAt,
  });

  final String id;
  final String buyerId;
  final String buyerName;
  final String vendorId;
  final String vendorBusinessName;
  final double latitude;
  final double longitude;
  final double? distanceMeters;
  final String? note;
  final String status;
  final DateTime expiresAt;
  final DateTime? respondedAt;
  final DateTime? completedAt;
  final DateTime createdAt;

  bool get isPending => status == 'PENDING';
  bool get isAccepted => status == 'ACCEPTED';
  bool get isCompleted => status == 'COMPLETED';

  factory WaitRequestItem.fromJson(Map<String, dynamic> json) {
    return WaitRequestItem(
      id: json['id']?.toString() ?? '',
      buyerId: json['buyer_id']?.toString() ?? '',
      buyerName: json['buyer_name']?.toString() ?? '',
      vendorId: json['vendor_id']?.toString() ?? '',
      vendorBusinessName: json['vendor_business_name']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
      note: json['note']?.toString(),
      status: json['status']?.toString() ?? 'PENDING',
      expiresAt:
          DateTime.tryParse(json['expires_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      respondedAt: DateTime.tryParse(json['responded_at']?.toString() ?? ''),
      completedAt: DateTime.tryParse(json['completed_at']?.toString() ?? ''),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
