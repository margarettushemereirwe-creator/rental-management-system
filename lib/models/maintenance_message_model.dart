/// Feedback/response on a maintenance request, or a general/targeted announcement.
class MaintenanceMessageModel {
  final String id;
  /// If set, this is a response to that request; if null, it's an announcement.
  final String? requestId;
  final String propertyId;
  final String landlordId;
  /// For targeted announcements: tenant who receives it; null = general to whole property.
  final String? targetTenantId;
  final String authorId;
  final String authorRole; // 'landlord' | 'caretaker'
  final String authorName;
  final String type; // 'response' | 'announcement'
  final String message;
  final DateTime createdAt;

  MaintenanceMessageModel({
    required this.id,
    this.requestId,
    required this.propertyId,
    required this.landlordId,
    this.targetTenantId,
    required this.authorId,
    required this.authorRole,
    required this.authorName,
    required this.type,
    required this.message,
    required this.createdAt,
  });

  factory MaintenanceMessageModel.fromMap(Map<String, dynamic> map, String id) {
    return MaintenanceMessageModel(
      id: id,
      requestId: map['requestId'],
      propertyId: map['propertyId'] ?? '',
      landlordId: map['landlordId'] ?? '',
      targetTenantId: map['targetTenantId'],
      authorId: map['authorId'] ?? '',
      authorRole: map['authorRole'] ?? 'landlord',
      authorName: map['authorName'] ?? 'Staff',
      type: map['type'] ?? 'response',
      message: map['message'] ?? '',
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'requestId': requestId,
      'propertyId': propertyId,
      'landlordId': landlordId,
      'targetTenantId': targetTenantId,
      'authorId': authorId,
      'authorRole': authorRole,
      'authorName': authorName,
      'type': type,
      'message': message,
      'createdAt': createdAt,
    };
  }

  bool get isResponse => type == 'response';
  bool get isAnnouncement => type == 'announcement';
  bool get isTargeted => targetTenantId != null && targetTenantId!.isNotEmpty;
}
