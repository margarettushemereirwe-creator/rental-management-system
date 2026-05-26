import 'package:cloud_firestore/cloud_firestore.dart';

/// Personal document uploads (IDs, certificates, letters) for caretakers and tenants.
class UserDocumentModel {
  final String id;
  final String userId;
  /// caretaker | tenant
  final String ownerRole;
  final UserDocumentType type;
  final String fileUrl;
  final String fileName;
  final DateTime uploadedAt;
  /// Cached uploader name for landlord display fallback.
  final String? ownerName;
  /// When the user submitted these documents to the landlord (null = not yet submitted).
  final DateTime? submittedToLandlordAt;
  /// Landlord who can read this document (set when tenant/caretaker uploads so landlord can view in Details).
  final String? landlordId;
  /// Property the uploader was linked to when the file was added (for landlord grouping).
  final String? propertyId;

  UserDocumentModel({
    required this.id,
    required this.userId,
    required this.ownerRole,
    required this.type,
    required this.fileUrl,
    required this.fileName,
    required this.uploadedAt,
    this.ownerName,
    this.submittedToLandlordAt,
    this.landlordId,
    this.propertyId,
  });

  factory UserDocumentModel.fromMap(Map<String, dynamic> map, String id) {
    return UserDocumentModel(
      id: id,
      userId: map['userId'] ?? '',
      ownerRole: map['ownerRole'] ?? 'tenant',
      type: UserDocumentType.fromString(map['type'] ?? 'other'),
      fileUrl: map['fileUrl'] ?? '',
      fileName: map['fileName'] ?? '',
      uploadedAt: _parseDate(map['uploadedAt']),
      ownerName: map['ownerName']?.toString(),
      submittedToLandlordAt: _parseDateNullable(map['submittedToLandlordAt']),
      landlordId: map['landlordId']?.toString(),
      propertyId: map['propertyId']?.toString(),
    );
  }

  static DateTime _parseDate(dynamic v) {
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    if (v is Timestamp) return v.toDate();
    return DateTime.now();
  }

  static DateTime? _parseDateNullable(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    if (v is Timestamp) return v.toDate();
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'ownerRole': ownerRole,
      'type': type.toString(),
      'fileUrl': fileUrl,
      'fileName': fileName,
      'uploadedAt': uploadedAt,
      if (ownerName != null && ownerName!.trim().isNotEmpty) 'ownerName': ownerName,
      if (submittedToLandlordAt != null) 'submittedToLandlordAt': submittedToLandlordAt,
      if (landlordId != null && landlordId!.isNotEmpty) 'landlordId': landlordId,
      if (propertyId != null && propertyId!.isNotEmpty) 'propertyId': propertyId,
    };
  }
}

/// Document types: caretaker (Passport photo, National ID front/back, UCE, UACE, other); tenant (Passport photo, National ID front/back, LC1 letter, other).
enum UserDocumentType {
  passportPhoto,
  nationalIdFront,
  nationalIdBack,
  uce,
  uace,
  lc1Letter,
  other;

  String get displayName {
    switch (this) {
      case UserDocumentType.passportPhoto:
        return 'Passport Photo';
      case UserDocumentType.nationalIdFront:
        return 'National ID (Front)';
      case UserDocumentType.nationalIdBack:
        return 'National ID (Back)';
      case UserDocumentType.uce:
        return 'UCE';
      case UserDocumentType.uace:
        return 'UACE';
      case UserDocumentType.lc1Letter:
        return 'Former LC1 Letter';
      case UserDocumentType.other:
        return 'Other relevant document';
    }
  }

  /// Types allowed for caretaker
  static const List<UserDocumentType> caretakerTypes = [
    UserDocumentType.passportPhoto,
    UserDocumentType.nationalIdFront,
    UserDocumentType.nationalIdBack,
    UserDocumentType.uce,
    UserDocumentType.uace,
    UserDocumentType.other,
  ];

  /// Types allowed for tenant
  static const List<UserDocumentType> tenantTypes = [
    UserDocumentType.passportPhoto,
    UserDocumentType.nationalIdFront,
    UserDocumentType.nationalIdBack,
    UserDocumentType.lc1Letter,
    UserDocumentType.other,
  ];

  static UserDocumentType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'passportphoto':
      case 'passport_photo':
        return UserDocumentType.passportPhoto;
      case 'nationalidfront':
      case 'national_id_front':
        return UserDocumentType.nationalIdFront;
      case 'nationalidback':
      case 'national_id_back':
        return UserDocumentType.nationalIdBack;
      case 'uce':
        return UserDocumentType.uce;
      case 'uace':
        return UserDocumentType.uace;
      case 'lc1letter':
      case 'lc1_letter':
        return UserDocumentType.lc1Letter;
      default:
        return UserDocumentType.other;
    }
  }

  @override
  String toString() {
    switch (this) {
      case UserDocumentType.passportPhoto:
        return 'passportPhoto';
      case UserDocumentType.nationalIdFront:
        return 'nationalIdFront';
      case UserDocumentType.nationalIdBack:
        return 'nationalIdBack';
      case UserDocumentType.uce:
        return 'uce';
      case UserDocumentType.uace:
        return 'uace';
      case UserDocumentType.lc1Letter:
        return 'lc1Letter';
      case UserDocumentType.other:
        return 'other';
    }
  }
}
