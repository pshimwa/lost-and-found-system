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
    );
  }
}
