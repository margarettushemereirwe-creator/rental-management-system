class DocumentModel {
  final String id;
  final String propertyId;
  final String? tenantId;
  final DocumentType type;
  final String title;
  final String content;
  final String? fileUrl;
  final DateTime issueDate;
  final DateTime? expiryDate;
  final DocumentStatus status;
  final String? signedBy;
  final DateTime? signedDate;
  final DateTime createdAt;
  final DateTime? updatedAt;

  DocumentModel({
    required this.id,
    required this.propertyId,
    this.tenantId,
    required this.type,
    required this.title,
    required this.content,
    this.fileUrl,
    required this.issueDate,
    this.expiryDate,
    this.status = DocumentStatus.draft,
    this.signedBy,
    this.signedDate,
    required this.createdAt,
    this.updatedAt,
  });

  factory DocumentModel.fromMap(Map<String, dynamic> map, String id) {
    return DocumentModel(
      id: id,
      propertyId: map['propertyId'] ?? '',
      tenantId: map['tenantId'],
      type: DocumentType.fromString(map['type'] ?? 'tenancyAgreement'),
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      fileUrl: map['fileUrl'],
      issueDate: map['issueDate']?.toDate() ?? DateTime.now(),
      expiryDate: map['expiryDate']?.toDate(),
      status: DocumentStatus.fromString(map['status'] ?? 'draft'),
      signedBy: map['signedBy'],
      signedDate: map['signedDate']?.toDate(),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'propertyId': propertyId,
      'tenantId': tenantId,
      'type': type.toString(),
      'title': title,
      'content': content,
      'fileUrl': fileUrl,
      'issueDate': issueDate,
      'expiryDate': expiryDate,
      'status': status.toString(),
      'signedBy': signedBy,
      'signedDate': signedDate,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
    };
  }
}

enum DocumentType {
  tenancyAgreement,
  evictionNotice,
  receipt,
  invoice,
  notice,
  other;

  static DocumentType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'tenancyagreement':
      case 'tenancy_agreement':
        return DocumentType.tenancyAgreement;
      case 'evictionnotice':
      case 'eviction_notice':
        return DocumentType.evictionNotice;
      case 'receipt':
        return DocumentType.receipt;
      case 'invoice':
        return DocumentType.invoice;
      case 'notice':
        return DocumentType.notice;
      case 'other':
        return DocumentType.other;
      default:
        return DocumentType.tenancyAgreement;
    }
  }

  @override
  String toString() {
    switch (this) {
      case DocumentType.tenancyAgreement:
        return 'tenancyAgreement';
      case DocumentType.evictionNotice:
        return 'evictionNotice';
      case DocumentType.receipt:
        return 'receipt';
      case DocumentType.invoice:
        return 'invoice';
      case DocumentType.notice:
        return 'notice';
      case DocumentType.other:
        return 'other';
    }
  }

  String get displayName {
    switch (this) {
      case DocumentType.tenancyAgreement:
        return 'Tenancy Agreement';
      case DocumentType.evictionNotice:
        return 'Eviction Notice';
      case DocumentType.receipt:
        return 'Receipt';
      case DocumentType.invoice:
        return 'Invoice';
      case DocumentType.notice:
        return 'Notice';
      case DocumentType.other:
        return 'Other';
    }
  }
}

enum DocumentStatus {
  draft,
  issued,
  signed,
  expired,
  cancelled;

  static DocumentStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'draft':
        return DocumentStatus.draft;
      case 'issued':
        return DocumentStatus.issued;
      case 'signed':
        return DocumentStatus.signed;
      case 'expired':
        return DocumentStatus.expired;
      case 'cancelled':
        return DocumentStatus.cancelled;
      default:
        return DocumentStatus.draft;
    }
  }

  @override
  String toString() {
    switch (this) {
      case DocumentStatus.draft:
        return 'draft';
      case DocumentStatus.issued:
        return 'issued';
      case DocumentStatus.signed:
        return 'signed';
      case DocumentStatus.expired:
        return 'expired';
      case DocumentStatus.cancelled:
        return 'cancelled';
    }
  }
}









