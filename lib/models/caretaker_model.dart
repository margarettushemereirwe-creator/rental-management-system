class CaretakerModel {
  final String id;
  final String landlordId;
  final String propertyId;
  final String fullName;
  final String phoneNumber;
  final String email;
  final String nin;
  final String? idImageUrl;
  final String? gender;
  final DateTime? dateOfBirth;
  final String? disabilities;
  final String? healthComplications;
  final String? nextOfKinName;
  final String? nextOfKinPhone;
  final String? nextOfKinAddress;
  final DateTime createdAt;
  final DateTime? updatedAt;
  /// When set, caretaker has left this assignment (for old documents).
  final DateTime? leftAt;
  /// Links to Firebase Auth user after caretaker activates account (first login).
  final String? userId;
  /// Lowercase email for login lookup (same as email, normalized).
  final String? caretakerEmail;
  /// When the assigned property was deleted, name is kept for Old documents / details.
  final String? archivedPropertyName;
  final DateTime? propertyDeletedAt;

  CaretakerModel({
    required this.id,
    required this.landlordId,
    required this.propertyId,
    required this.fullName,
    required this.phoneNumber,
    required this.email,
    required this.nin,
    this.idImageUrl,
    this.gender,
    this.dateOfBirth,
    this.disabilities,
    this.healthComplications,
    this.nextOfKinName,
    this.nextOfKinPhone,
    this.nextOfKinAddress,
    required this.createdAt,
    this.updatedAt,
    this.leftAt,
    this.userId,
    this.caretakerEmail,
    this.archivedPropertyName,
    this.propertyDeletedAt,
  });

  factory CaretakerModel.fromMap(Map<String, dynamic> map, String id) {
    return CaretakerModel(
      id: id,
      landlordId: map['landlordId'] ?? '',
      propertyId: map['propertyId'] ?? '',
      fullName: map['fullName'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      email: map['email'] ?? '',
      nin: map['nin'] ?? '',
      idImageUrl: map['idImageUrl'],
      gender: map['gender'],
      dateOfBirth: map['dateOfBirth']?.toDate(),
      disabilities: map['disabilities'],
      healthComplications: map['healthComplications'],
      nextOfKinName: map['nextOfKinName'],
      nextOfKinPhone: map['nextOfKinPhone'],
      nextOfKinAddress: map['nextOfKinAddress'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
      leftAt: map['leftAt']?.toDate(),
      userId: map['userId'],
      caretakerEmail: map['caretakerEmail'],
      archivedPropertyName: map['archivedPropertyName'] as String?,
      propertyDeletedAt: map['propertyDeletedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'landlordId': landlordId,
      'propertyId': propertyId,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'email': email,
      'nin': nin,
      'idImageUrl': idImageUrl,
      'gender': gender,
      'dateOfBirth': dateOfBirth,
      'disabilities': disabilities,
      'healthComplications': healthComplications,
      'nextOfKinName': nextOfKinName,
      'nextOfKinPhone': nextOfKinPhone,
      'nextOfKinAddress': nextOfKinAddress,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
      if (leftAt != null) 'leftAt': leftAt,
      if (userId != null && userId!.isNotEmpty) 'userId': userId,
      if (caretakerEmail != null && caretakerEmail!.isNotEmpty) 'caretakerEmail': caretakerEmail,
      if (archivedPropertyName != null && archivedPropertyName!.isNotEmpty)
        'archivedPropertyName': archivedPropertyName,
      if (propertyDeletedAt != null) 'propertyDeletedAt': propertyDeletedAt,
    };
  }
}

