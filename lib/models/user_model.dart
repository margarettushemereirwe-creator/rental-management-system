class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String phoneNumber;
  final UserRole role;
  final DateTime createdAt;
  final String? profileImageUrl;
  final bool isVerified;
  final Map<String, dynamic>? additionalInfo;

  UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phoneNumber,
    required this.role,
    required this.createdAt,
    this.profileImageUrl,
    this.isVerified = false,
    this.additionalInfo,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      email: map['email'] ?? '',
      fullName: map['fullName'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      role: UserRole.fromString(map['role'] ?? 'tenant'),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      profileImageUrl: map['profileImageUrl'],
      isVerified: map['isVerified'] ?? false,
      additionalInfo: map['additionalInfo'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'role': role.toString(),
      'createdAt': createdAt,
      'profileImageUrl': profileImageUrl,
      'isVerified': isVerified,
      'additionalInfo': additionalInfo,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    UserRole? role,
    DateTime? createdAt,
    String? profileImageUrl,
    bool? isVerified,
    Map<String, dynamic>? additionalInfo,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      isVerified: isVerified ?? this.isVerified,
      additionalInfo: additionalInfo ?? this.additionalInfo,
    );
  }
}

enum UserRole {
  landlord,
  tenant,
  caretaker;

  static UserRole fromString(String value) {
    switch (value.toLowerCase()) {
      case 'landlord':
        return UserRole.landlord;
      case 'tenant':
        return UserRole.tenant;
      case 'propertyagent':
      case 'property_agent':
        // Legacy Firestore values — treat as landlord.
        return UserRole.landlord;
      case 'caretaker':
        return UserRole.caretaker;
      default:
        return UserRole.tenant;
    }
  }

  @override
  String toString() {
    switch (this) {
      case UserRole.landlord:
        return 'landlord';
      case UserRole.tenant:
        return 'tenant';
      case UserRole.caretaker:
        return 'caretaker';
    }
  }

  String get displayName {
    switch (this) {
      case UserRole.landlord:
        return 'Landlord';
      case UserRole.tenant:
        return 'Tenant';
      case UserRole.caretaker:
        return 'Caretaker';
    }
  }
}









