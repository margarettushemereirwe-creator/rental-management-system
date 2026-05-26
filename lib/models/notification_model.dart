class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String message;
  final String? tenantId;
  final String? propertyId;
  final String type; // e.g. 'rentReminder', 'maintenance', etc.
  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    this.tenantId,
    this.propertyId,
    required this.type,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      userId: map['userId'] ?? '',
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      tenantId: map['tenantId'],
      propertyId: map['propertyId'],
      type: map['type'] ?? 'general',
      isRead: map['isRead'] ?? false,
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'message': message,
      'tenantId': tenantId,
      'propertyId': propertyId,
      'type': type,
      'isRead': isRead,
      'createdAt': createdAt,
    };
  }
}

