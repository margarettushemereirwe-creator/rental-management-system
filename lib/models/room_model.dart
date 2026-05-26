class RoomModel {
  final String id;
  final String propertyId;
  final String name; // e.g. Room 1, A-01
  final RoomStatus status;
  final String? tenantId;
  final String? tenantName;
  final DateTime createdAt;
  final DateTime? updatedAt;

  RoomModel({
    required this.id,
    required this.propertyId,
    required this.name,
    this.status = RoomStatus.empty,
    this.tenantId,
    this.tenantName,
    required this.createdAt,
    this.updatedAt,
  });

  factory RoomModel.fromMap(Map<String, dynamic> map, String id) {
    return RoomModel(
      id: id,
      propertyId: map['propertyId'] ?? '',
      name: map['name'] ?? '',
      status: RoomStatus.fromString(map['status'] ?? 'empty'),
      tenantId: map['tenantId'],
      tenantName: map['tenantName'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'propertyId': propertyId,
      'name': name,
      'status': status.toString(),
      'tenantId': tenantId,
      'tenantName': tenantName,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
    };
  }
}

enum RoomStatus {
  empty,
  occupied,
  maintenance;

  static RoomStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'empty':
        return RoomStatus.empty;
      case 'occupied':
        return RoomStatus.occupied;
      case 'maintenance':
        return RoomStatus.maintenance;
      default:
        return RoomStatus.empty;
    }
  }

  @override
  String toString() {
    switch (this) {
      case RoomStatus.empty:
        return 'empty';
      case RoomStatus.occupied:
        return 'occupied';
      case RoomStatus.maintenance:
        return 'maintenance';
    }
  }
}

