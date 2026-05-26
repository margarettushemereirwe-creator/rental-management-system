class TenantModel {
  final String id;
  final String userId;
  final String propertyId;
  final String landlordId;
  final String unitNumber;
  final DateTime moveInDate;
  final DateTime? moveOutDate;
  final double monthlyRent;
  final String currency;
  final TenantStatus status;
  final String? nationalId;
  final String? niraVerificationStatus;
  final String? emergencyContact;
  final String? emergencyContactPhone;
  final String? gender;
  final DateTime? dateOfBirth;
  final String? disabilities;
  final String? healthComplications;
  final String? nextOfKinName;
  final String? nextOfKinPhone;
  final String? nextOfKinAddress;
  final Map<String, dynamic>? additionalInfo;
  final DateTime createdAt;
  final DateTime? updatedAt;
  /// Email used for tenant login lookup (same as in additionalInfo['email'])
  final String? tenantEmail;
  /// When the property was deleted by the landlord, name is stored for Old documents / details.
  final String? archivedPropertyName;
  /// When the property document was removed (tenant record kept for history).
  final DateTime? propertyDeletedAt;

  TenantModel({
    required this.id,
    required this.userId,
    required this.propertyId,
    required this.landlordId,
    required this.unitNumber,
    required this.moveInDate,
    this.moveOutDate,
    required this.monthlyRent,
    this.currency = 'UGX',
    this.status = TenantStatus.active,
    this.nationalId,
    this.niraVerificationStatus,
    this.emergencyContact,
    this.emergencyContactPhone,
    this.gender,
    this.dateOfBirth,
    this.disabilities,
    this.healthComplications,
    this.nextOfKinName,
    this.nextOfKinPhone,
    this.nextOfKinAddress,
    this.additionalInfo,
    required this.createdAt,
    this.updatedAt,
    this.tenantEmail,
    this.archivedPropertyName,
    this.propertyDeletedAt,
  });

  factory TenantModel.fromMap(Map<String, dynamic> map, String id) {
    return TenantModel(
      id: id,
      userId: map['userId'] ?? '',
      propertyId: map['propertyId'] ?? '',
      landlordId: map['landlordId'] ?? '',
      unitNumber: map['unitNumber'] ?? '',
      moveInDate: map['moveInDate']?.toDate() ?? DateTime.now(),
      moveOutDate: map['moveOutDate']?.toDate(),
      monthlyRent: (map['monthlyRent'] ?? 0).toDouble(),
      currency: map['currency'] ?? 'UGX',
      status: TenantStatus.fromString(map['status'] ?? 'active'),
      nationalId: map['nationalId'],
      niraVerificationStatus: map['niraVerificationStatus'],
      emergencyContact: map['emergencyContact'],
      emergencyContactPhone: map['emergencyContactPhone'],
      gender: map['gender'],
      dateOfBirth: map['dateOfBirth']?.toDate(),
      disabilities: map['disabilities'],
      healthComplications: map['healthComplications'],
      nextOfKinName: map['nextOfKinName'],
      nextOfKinPhone: map['nextOfKinPhone'],
      nextOfKinAddress: map['nextOfKinAddress'],
      additionalInfo: map['additionalInfo'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
      tenantEmail: map['tenantEmail'],
      archivedPropertyName: map['archivedPropertyName'] as String?,
      propertyDeletedAt: map['propertyDeletedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'propertyId': propertyId,
      'landlordId': landlordId,
      'unitNumber': unitNumber,
      'moveInDate': moveInDate,
      'moveOutDate': moveOutDate,
      'monthlyRent': monthlyRent,
      'currency': currency,
      'status': status.toString(),
      'nationalId': nationalId,
      'niraVerificationStatus': niraVerificationStatus,
      'emergencyContact': emergencyContact,
      'emergencyContactPhone': emergencyContactPhone,
      'gender': gender,
      'dateOfBirth': dateOfBirth,
      'disabilities': disabilities,
      'healthComplications': healthComplications,
      'nextOfKinName': nextOfKinName,
      'nextOfKinPhone': nextOfKinPhone,
      'nextOfKinAddress': nextOfKinAddress,
      'additionalInfo': additionalInfo,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
      if (tenantEmail != null && tenantEmail!.isNotEmpty) 'tenantEmail': tenantEmail,
      if (archivedPropertyName != null && archivedPropertyName!.isNotEmpty)
        'archivedPropertyName': archivedPropertyName,
      if (propertyDeletedAt != null) 'propertyDeletedAt': propertyDeletedAt,
    };
  }
}

enum TenantStatus {
  active,
  inactive,
  pending,
  evicted;

  static TenantStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'active':
        return TenantStatus.active;
      case 'inactive':
        return TenantStatus.inactive;
      case 'pending':
        return TenantStatus.pending;
      case 'evicted':
        return TenantStatus.evicted;
      default:
        return TenantStatus.pending;
    }
  }

  @override
  String toString() {
    switch (this) {
      case TenantStatus.active:
        return 'active';
      case TenantStatus.inactive:
        return 'inactive';
      case TenantStatus.pending:
        return 'pending';
      case TenantStatus.evicted:
        return 'evicted';
    }
  }
}









