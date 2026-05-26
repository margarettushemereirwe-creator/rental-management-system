import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/payment_model.dart';
import 'property_service.dart';

class PaymentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'payments';

  Stream<List<PaymentModel>> getPaymentsByTenant(String tenantId) {
    return _firestore
        .collection(_collection)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('dueDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<PaymentModel>> getPaymentsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .orderBy('dueDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<PaymentModel>> getOverduePayments(String landlordId) {
    final now = DateTime.now();
    return _firestore
        .collection(_collection)
        .where('status', isEqualTo: 'pending')
        .where('dueDate', isLessThan: now)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<List<PaymentModel>> getPaymentsByDateRange(
    String propertyId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('propertyId', isEqualTo: propertyId)
          .where('dueDate', isGreaterThanOrEqualTo: startDate)
          .where('dueDate', isLessThanOrEqualTo: endDate)
          .orderBy('dueDate')
          .get();

      return snapshot.docs
          .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching payments: $e';
    }
  }

  Future<PaymentModel?> getPaymentById(String paymentId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(paymentId).get();
      if (!doc.exists) return null;
      return PaymentModel.fromMap(doc.data()!, doc.id);
    } catch (e) {
      throw 'Error fetching payment: $e';
    }
  }

  /// Deletes all payment rows for a property (landlord deleting property).
  Future<void> deletePaymentsForProperty(String propertyId) async {
    if (propertyId.isEmpty) return;
    try {
      const chunk = 400;
      while (true) {
        final snapshot = await _firestore
            .collection(_collection)
            .where('propertyId', isEqualTo: propertyId)
            .limit(chunk)
            .get();
        if (snapshot.docs.isEmpty) break;
        final batch = _firestore.batch();
        for (final doc in snapshot.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      throw 'Error deleting payments for property: $e';
    }
  }

  Future<String> createPayment(PaymentModel payment) async {
    try {
      final docRef = await _firestore.collection(_collection).add(payment.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating payment: $e';
    }
  }

  Future<void> updatePayment(PaymentModel payment) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(payment.id)
          .update(payment.toMap());
    } catch (e) {
      throw 'Error updating payment: $e';
    }
  }

  Future<void> markPaymentAsPaid(
    String paymentId,
    String transactionId,
    String? receiptUrl,
  ) async {
    try {
      await _firestore.collection(_collection).doc(paymentId).update({
        'status': 'paid',
        'paidDate': DateTime.now(),
        'transactionId': transactionId,
        'receiptUrl': receiptUrl,
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error marking payment as paid: $e';
    }
  }

  /// Get all payments for a tenant as a one-time list (for balance/expiry calculations).
  Future<List<PaymentModel>> getTenantPaymentsOnce(String tenantId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('tenantId', isEqualTo: tenantId)
          .orderBy('dueDate', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching tenant payments: $e';
    }
  }

  /// Rent cycles on the calendar day of [tenantRentAnchorDate] (typically
  /// `tenant.createdAt`). The first payment's period starts on that date; later
  /// payments continue from the latest **paid** [periodEnd] (not from the pay date).
  ///
  /// Set [periodStartOverride] only for exceptional cases (skips anchor logic).
  Future<String> createRentPaymentForMonths({
    required String tenantId,
    required String propertyId,
    String? landlordId,
    required double monthlyRent,
    required int months,
    required PaymentMethod method,
    required DateTime tenantRentAnchorDate,
    DateTime? periodStartOverride,
  }) async {
    final anchor = DateTime(
      tenantRentAnchorDate.year,
      tenantRentAnchorDate.month,
      tenantRentAnchorDate.day,
    );

    final DateTime periodStart;
    if (periodStartOverride != null) {
      periodStart = DateTime(
        periodStartOverride.year,
        periodStartOverride.month,
        periodStartOverride.day,
      );
    } else {
      final prior = await getTenantPaymentsOnce(tenantId);
      final paidThrough = _latestPaidPeriodEnd(prior);
      periodStart = paidThrough ?? anchor;
    }

    final periodEnd = _addCalendarMonths(periodStart, months);

    final payment = PaymentModel(
      id: '',
      tenantId: tenantId,
      propertyId: propertyId,
      landlordId: landlordId,
      amount: monthlyRent * months,
      method: method,
      status: PaymentStatus.pending,
      dueDate: periodEnd,
      periodStart: periodStart,
      periodEnd: periodEnd,
      months: months,
      createdAt: DateTime.now(),
    );

    return createPayment(payment);
  }

  static DateTime _addCalendarMonths(DateTime from, int months) {
    return DateTime(from.year, from.month + months, from.day);
  }

  static DateTime? _latestPaidPeriodEnd(List<PaymentModel> payments) {
    DateTime? maxEnd;
    for (final p in payments) {
      if (p.status != PaymentStatus.paid) continue;
      final end = p.periodEnd;
      if (end == null) continue;
      if (maxEnd == null || end.isAfter(maxEnd)) {
        maxEnd = end;
      }
    }
    return maxEnd;
  }

  /// All payments for properties owned by this landlord.
  ///
  /// Uses [propertyId] (same dimension as Firestore read rules) instead of
  /// [PaymentModel.landlordId], which may be null on older or synced documents.
  Stream<List<PaymentModel>> getPaymentsByLandlord(String landlordId) {
    if (landlordId.isEmpty) return Stream.value([]);
    return PropertyService().getPropertiesByLandlord(landlordId).asyncExpand(
      (properties) {
        final ids =
            properties.map((p) => p.id).where((id) => id.isNotEmpty).toList();
        return _paymentsStreamForPropertyIds(ids);
      },
    );
  }

  /// Completed rent payments for a landlord's properties, most recently paid first.
  Stream<List<PaymentModel>> streamSuccessfulPaymentsByLandlord(String landlordId) {
    if (landlordId.isEmpty) return Stream.value([]);
    final status = PaymentStatus.paid.toString();
    return PropertyService().getPropertiesByLandlord(landlordId).asyncExpand(
      (properties) {
        final ids =
            properties.map((p) => p.id).where((id) => id.isNotEmpty).toList();
        return _successfulPaymentsStreamForPropertyIds(ids, status);
      },
    );
  }

  /// Completed rent payments for one property (caretaker view), most recent first.
  Stream<List<PaymentModel>> streamSuccessfulPaymentsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .where('status', isEqualTo: PaymentStatus.paid.toString())
        .snapshots()
        .map((snapshot) {
          final list =
              snapshot.docs.map((doc) => PaymentModel.fromMap(doc.data(), doc.id)).toList();
          list.sort(_comparePaymentsByRecency);
          return list;
        });
  }

  /// Completed rent payments for a tenant (tenant dashboard history), most recent first.
  Stream<List<PaymentModel>> streamSuccessfulPaymentsByTenant(String tenantId) {
    return _firestore
        .collection(_collection)
        .where('tenantId', isEqualTo: tenantId)
        .where('status', isEqualTo: PaymentStatus.paid.toString())
        .snapshots()
        .map((snapshot) {
          final list =
              snapshot.docs.map((doc) => PaymentModel.fromMap(doc.data(), doc.id)).toList();
          list.sort(_comparePaymentsByRecency);
          return list;
        });
  }

  /// Most recent activity first: paidDate, then updatedAt, then createdAt.
  static int _comparePaymentsByRecency(PaymentModel a, PaymentModel b) {
    return comparePaymentsByRecency(a, b);
  }

  /// Public sort order for payment history lists (landlord / caretaker / tenant).
  static int comparePaymentsByRecency(PaymentModel a, PaymentModel b) {
    final ad = a.paidDate ?? a.updatedAt ?? a.createdAt;
    final bd = b.paidDate ?? b.updatedAt ?? b.createdAt;
    return bd.compareTo(ad);
  }

  /// Stream upcoming rent expiries within [daysAhead] based on periodEnd.
  Stream<List<PaymentModel>> getUpcomingRentExpiries(int daysAhead) {
    final now = DateTime.now();
    final threshold = now.add(Duration(days: daysAhead));

    return _firestore
        .collection(_collection)
        .where('status', isEqualTo: PaymentStatus.paid.toString())
        .where('periodEnd', isLessThanOrEqualTo: threshold)
        .orderBy('periodEnd')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<Map<String, dynamic>> getPaymentStatistics(String propertyId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('propertyId', isEqualTo: propertyId)
          .get();

      double totalPaid = 0;
      double totalPending = 0;
      double totalOverdue = 0;
      int paidCount = 0;
      int pendingCount = 0;
      int overdueCount = 0;

      final now = DateTime.now();

      for (var doc in snapshot.docs) {
        final payment = PaymentModel.fromMap(doc.data(), doc.id);
        if (payment.status == PaymentStatus.paid) {
          totalPaid += payment.amount;
          paidCount++;
        } else if (payment.status == PaymentStatus.pending) {
          if (payment.dueDate.isBefore(now)) {
            totalOverdue += payment.amount;
            overdueCount++;
          } else {
            totalPending += payment.amount;
            pendingCount++;
          }
        }
      }

      return {
        'totalPaid': totalPaid,
        'totalPending': totalPending,
        'totalOverdue': totalOverdue,
        'paidCount': paidCount,
        'pendingCount': pendingCount,
        'overdueCount': overdueCount,
        'totalAmount': totalPaid + totalPending + totalOverdue,
      };
    } catch (e) {
      throw 'Error calculating statistics: $e';
    }
  }

  static List<List<String>> _propertyIdChunksForWhereIn(List<String> propertyIds) {
    if (propertyIds.isEmpty) return [];
    const max = 10;
    final chunks = <List<String>>[];
    for (var i = 0; i < propertyIds.length; i += max) {
      final end = i + max > propertyIds.length ? propertyIds.length : i + max;
      chunks.add(propertyIds.sublist(i, end));
    }
    return chunks;
  }

  Stream<List<PaymentModel>> _paymentsStreamForPropertyIds(List<String> propertyIds) {
    final chunks = _propertyIdChunksForWhereIn(propertyIds);
    if (chunks.isEmpty) return Stream.value([]);
    if (chunks.length == 1) {
      return _firestore
          .collection(_collection)
          .where('propertyId', whereIn: chunks.single)
          .orderBy('dueDate', descending: true)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
              .toList());
    }
    return _mergedPaymentsStreamForChunks(
      chunks,
      statusEqual: null,
      sortByRecency: false,
    );
  }

  Stream<List<PaymentModel>> _successfulPaymentsStreamForPropertyIds(
    List<String> propertyIds,
    String paidStatus,
  ) {
    final chunks = _propertyIdChunksForWhereIn(propertyIds);
    if (chunks.isEmpty) return Stream.value([]);
    if (chunks.length == 1) {
      return _firestore
          .collection(_collection)
          .where('propertyId', whereIn: chunks.single)
          .where('status', isEqualTo: paidStatus)
          .snapshots()
          .map((snapshot) {
            final list = snapshot.docs
                .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
                .toList();
            list.sort(_comparePaymentsByRecency);
            return list;
          });
    }
    return _mergedPaymentsStreamForChunks(
      chunks,
      statusEqual: paidStatus,
      sortByRecency: true,
    );
  }

  /// All payment documents for the given properties (any status). Used for reports.
  Future<List<PaymentModel>> getPaymentsForPropertyIdsOnce(
    List<String> propertyIds,
  ) async {
    if (propertyIds.isEmpty) return [];
    final chunks = _propertyIdChunksForWhereIn(propertyIds);
    final out = <PaymentModel>[];
    for (final chunk in chunks) {
      final snapshot = await _firestore
          .collection(_collection)
          .where('propertyId', whereIn: chunk)
          .get();
      out.addAll(
        snapshot.docs.map((doc) => PaymentModel.fromMap(doc.data(), doc.id)),
      );
    }
    return out;
  }

  Stream<List<PaymentModel>> _mergedPaymentsStreamForChunks(
    List<List<String>> chunks, {
    required String? statusEqual,
    required bool sortByRecency,
  }) {
    final controller = StreamController<List<PaymentModel>>();
    final latest = List.generate(chunks.length, (_) => <PaymentModel>[]);
    final subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];

    void emit() {
      final byId = <String, PaymentModel>{};
      for (final list in latest) {
        for (final p in list) {
          byId[p.id] = p;
        }
      }
      var out = byId.values.toList();
      if (sortByRecency) {
        out.sort(_comparePaymentsByRecency);
      } else {
        out.sort((a, b) => b.dueDate.compareTo(a.dueDate));
      }
      if (!controller.isClosed) {
        controller.add(out);
      }
    }

    for (var i = 0; i < chunks.length; i++) {
      final idx = i;
      Query<Map<String, dynamic>> q =
          _firestore.collection(_collection).where('propertyId', whereIn: chunks[idx]);
      if (statusEqual != null) {
        q = q.where('status', isEqualTo: statusEqual);
      }
      subs.add(
        q.snapshots().listen(
          (snap) {
            latest[idx] = snap.docs
                .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
                .toList();
            emit();
          },
          onError: (Object e, StackTrace st) {
            if (!controller.isClosed) {
              controller.addError(e, st);
            }
          },
        ),
      );
    }

    controller.onCancel = () {
      for (final sub in subs) {
        sub.cancel();
      }
    };

    return controller.stream;
  }
}









