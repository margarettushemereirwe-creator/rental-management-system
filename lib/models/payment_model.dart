class PaymentModel {
  final String id;
  final String tenantId;
  final String propertyId;
  final String? landlordId;
  final double amount;
  final String currency;
  final PaymentMethod method;
  final PaymentStatus status;
  final DateTime dueDate;
  final DateTime? paidDate;
  final String? transactionId;
  final String? receiptUrl;
  final String? notes;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final int months;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PaymentModel({
    required this.id,
    required this.tenantId,
    required this.propertyId,
    this.landlordId,
    required this.amount,
    this.currency = 'UGX',
    required this.method,
    this.status = PaymentStatus.pending,
    required this.dueDate,
    this.paidDate,
    this.transactionId,
    this.receiptUrl,
    this.notes,
    this.periodStart,
    this.periodEnd,
    this.months = 1,
    required this.createdAt,
    this.updatedAt,
  });

  factory PaymentModel.fromMap(Map<String, dynamic> map, String id) {
    return PaymentModel(
      id: id,
      tenantId: map['tenantId'] ?? '',
      propertyId: map['propertyId'] ?? '',
      landlordId: map['landlordId'],
      amount: (map['amount'] ?? 0).toDouble(),
      currency: map['currency'] ?? 'UGX',
      method: PaymentMethod.fromString(map['method'] ?? 'mobileMoney'),
      status: PaymentStatus.fromString(map['status'] ?? 'pending'),
      dueDate: map['dueDate']?.toDate() ?? DateTime.now(),
      paidDate: map['paidDate']?.toDate(),
      transactionId: map['transactionId'],
      receiptUrl: map['receiptUrl'],
      notes: map['notes'],
      periodStart: map['periodStart']?.toDate(),
      periodEnd: map['periodEnd']?.toDate(),
      months: map['months'] ?? 1,
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'propertyId': propertyId,
      'landlordId': landlordId,
      'amount': amount,
      'currency': currency,
      'method': method.toString(),
      'status': status.toString(),
      'dueDate': dueDate,
      'paidDate': paidDate,
      'transactionId': transactionId,
      'receiptUrl': receiptUrl,
      'notes': notes,
      'periodStart': periodStart,
      'periodEnd': periodEnd,
      'months': months,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
    };
  }

  bool get isOverdue {
    return status == PaymentStatus.pending && DateTime.now().isAfter(dueDate);
  }

  int get daysOverdue {
    if (!isOverdue) return 0;
    return DateTime.now().difference(dueDate).inDays;
  }
}

enum PaymentMethod {
  mobileMoney,
  pesaPal,
  cash,
  bankTransfer,
  other;

  static PaymentMethod fromString(String value) {
    switch (value.toLowerCase()) {
      case 'mobilemoney':
      case 'mobile_money':
        return PaymentMethod.mobileMoney;
      case 'pesapal':
      case 'pesa_pal':
        return PaymentMethod.pesaPal;
      case 'cash':
        return PaymentMethod.cash;
      case 'banktransfer':
      case 'bank_transfer':
        return PaymentMethod.bankTransfer;
      case 'other':
        return PaymentMethod.other;
      default:
        return PaymentMethod.mobileMoney;
    }
  }

  @override
  String toString() {
    switch (this) {
      case PaymentMethod.mobileMoney:
        return 'mobileMoney';
      case PaymentMethod.pesaPal:
        return 'pesaPal';
      case PaymentMethod.cash:
        return 'cash';
      case PaymentMethod.bankTransfer:
        return 'bankTransfer';
      case PaymentMethod.other:
        return 'other';
    }
  }

  String get displayName {
    switch (this) {
      case PaymentMethod.mobileMoney:
        return 'Mobile Money';
      case PaymentMethod.pesaPal:
        return 'PesaPal';
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.bankTransfer:
        return 'Bank Transfer';
      case PaymentMethod.other:
        return 'Other';
    }
  }
}

enum PaymentStatus {
  pending,
  paid,
  failed,
  cancelled,
  overdue;

  static PaymentStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return PaymentStatus.pending;
      case 'paid':
        return PaymentStatus.paid;
      case 'failed':
        return PaymentStatus.failed;
      case 'cancelled':
        return PaymentStatus.cancelled;
      case 'overdue':
        return PaymentStatus.overdue;
      default:
        return PaymentStatus.pending;
    }
  }

  @override
  String toString() {
    switch (this) {
      case PaymentStatus.pending:
        return 'pending';
      case PaymentStatus.paid:
        return 'paid';
      case PaymentStatus.failed:
        return 'failed';
      case PaymentStatus.cancelled:
        return 'cancelled';
      case PaymentStatus.overdue:
        return 'overdue';
    }
  }
}









