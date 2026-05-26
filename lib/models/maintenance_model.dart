class MaintenanceModel {
  final String id;
  final String propertyId;
  final String landlordId;
  final String? tenantId;
  final String? unitNumber;
  final String reportedBy;
  final String title;
  final String description;
  final MaintenancePriority priority;
  final MaintenanceStatus status;
  final String? assignedTo;
  final DateTime reportedDate;
  final DateTime? resolvedDate;
  final double? cost;
  final String? notes;
  final List<String> images;
  final DateTime createdAt;
  final DateTime? updatedAt;

  MaintenanceModel({
    required this.id,
    required this.propertyId,
    required this.landlordId,
    this.tenantId,
    this.unitNumber,
    required this.reportedBy,
    required this.title,
    required this.description,
    this.priority = MaintenancePriority.medium,
    this.status = MaintenanceStatus.pending,
    this.assignedTo,
    required this.reportedDate,
    this.resolvedDate,
    this.cost,
    this.notes,
    this.images = const [],
    required this.createdAt,
    this.updatedAt,
  });

  factory MaintenanceModel.fromMap(Map<String, dynamic> map, String id) {
    return MaintenanceModel(
      id: id,
      propertyId: map['propertyId'] ?? '',
      landlordId: map['landlordId'] ?? '',
      tenantId: map['tenantId'],
      unitNumber: map['unitNumber'],
      reportedBy: map['reportedBy'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      priority: MaintenancePriority.fromString(map['priority'] ?? 'medium'),
      status: MaintenanceStatus.fromString(map['status'] ?? 'pending'),
      assignedTo: map['assignedTo'],
      reportedDate: map['reportedDate']?.toDate() ?? DateTime.now(),
      resolvedDate: map['resolvedDate']?.toDate(),
      cost: map['cost']?.toDouble(),
      notes: map['notes'],
      images: List<String>.from(map['images'] ?? []),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'propertyId': propertyId,
      'landlordId': landlordId,
      'tenantId': tenantId,
      'unitNumber': unitNumber,
      'reportedBy': reportedBy,
      'title': title,
      'description': description,
      'priority': priority.toString(),
      'status': status.toString(),
      'assignedTo': assignedTo,
      'reportedDate': reportedDate,
      'resolvedDate': resolvedDate,
      'cost': cost,
      'notes': notes,
      'images': images,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
    };
  }
}

enum MaintenancePriority {
  low,
  medium,
  high,
  urgent;

  static MaintenancePriority fromString(String value) {
    switch (value.toLowerCase()) {
      case 'low':
        return MaintenancePriority.low;
      case 'medium':
        return MaintenancePriority.medium;
      case 'high':
        return MaintenancePriority.high;
      case 'urgent':
        return MaintenancePriority.urgent;
      default:
        return MaintenancePriority.medium;
    }
  }

  @override
  String toString() {
    switch (this) {
      case MaintenancePriority.low:
        return 'low';
      case MaintenancePriority.medium:
        return 'medium';
      case MaintenancePriority.high:
        return 'high';
      case MaintenancePriority.urgent:
        return 'urgent';
    }
  }
}

enum MaintenanceStatus {
  pending,
  inProgress,
  resolved,
  cancelled;

  static MaintenanceStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return MaintenanceStatus.pending;
      case 'inprogress':
      case 'in_progress':
        return MaintenanceStatus.inProgress;
      case 'resolved':
        return MaintenanceStatus.resolved;
      case 'cancelled':
        return MaintenanceStatus.cancelled;
      default:
        return MaintenanceStatus.pending;
    }
  }

  @override
  String toString() {
    switch (this) {
      case MaintenanceStatus.pending:
        return 'pending';
      case MaintenanceStatus.inProgress:
        return 'inProgress';
      case MaintenanceStatus.resolved:
        return 'resolved';
      case MaintenanceStatus.cancelled:
        return 'cancelled';
    }
  }
}









