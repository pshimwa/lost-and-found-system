class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.district,
  });

  final int id;
  final String fullName;
  final String email;
  final String role;
  final String? district;

  AppUser copyWith({
    int? id,
    String? fullName,
    String? email,
    String? role,
    String? district,
  }) {
    return AppUser(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      district: district ?? this.district,
    );
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as int,
      fullName: (json['full_name'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      role: (json['role'] ?? 'STAFF') as String,
      district: json['district'] as String?,
    );
  }
}

class FoundCase {
  const FoundCase({
    required this.id,
    required this.referenceCode,
    required this.category,
    required this.itemType,
    required this.status,
    required this.district,
    required this.sector,
    required this.title,
    this.documentNumber,
    this.pickupPointName,
    this.holderLocationText,
    this.postedByClientId,
    this.postedByClientName,
    this.finderDetails,
    this.lastNotifiedDetails,
    this.resolutionDetails,
    this.latestClaimDetails,
    this.matchedLostNameWarning,
  });

  final int id;
  final String referenceCode;
  final String category;
  final String itemType;
  final String status;
  final String district;
  final String sector;
  final String title;
  final String? documentNumber;
  final String? pickupPointName;
  final String? holderLocationText;
  final int? postedByClientId;
  final String? postedByClientName;
  final Map<String, dynamic>? finderDetails;
  final Map<String, dynamic>? lastNotifiedDetails;
  final Map<String, dynamic>? resolutionDetails;
  final Map<String, dynamic>? latestClaimDetails;
  final String? matchedLostNameWarning;

  factory FoundCase.fromJson(Map<String, dynamic> json) {
    return FoundCase(
      id: json['id'] as int,
      referenceCode: (json['reference_code'] ?? '-') as String,
      category: (json['category'] ?? '') as String,
      itemType: (json['item_type'] ?? '') as String,
      status: (json['status'] ?? '') as String,
      district: (json['district'] ?? '') as String,
      sector: (json['sector'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      documentNumber: json['document_number'] as String?,
      pickupPointName: json['pickup_point_name'] as String?,
      holderLocationText: json['holder_location_text'] as String?,
      postedByClientId: json['posted_by_client_id'] is num
          ? (json['posted_by_client_id'] as num).toInt()
          : int.tryParse('${json['posted_by_client_id'] ?? ''}'),
      postedByClientName: json['posted_by_client_name'] as String?,
      finderDetails: json['finder_details'] is Map<String, dynamic>
          ? json['finder_details'] as Map<String, dynamic>
          : null,
      lastNotifiedDetails: json['last_notified_details'] is Map<String, dynamic>
          ? json['last_notified_details'] as Map<String, dynamic>
          : null,
      resolutionDetails: json['resolution_details'] is Map<String, dynamic>
          ? json['resolution_details'] as Map<String, dynamic>
          : null,
      latestClaimDetails: json['latest_claim_details'] is Map<String, dynamic>
          ? json['latest_claim_details'] as Map<String, dynamic>
          : null,
      matchedLostNameWarning: json['matched_lost_name_warning'] as String?,
    );
  }
}
