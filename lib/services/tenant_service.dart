import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/tenant_model.dart';
import 'room_service.dart';

class TenantService {
  TenantService({FirebaseFirestore? firestore, RoomService? roomService})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomService = roomService ?? RoomService();

  final FirebaseFirestore _firestore;
  final RoomService _roomService;
  final String _collection = 'tenants';

  Stream<List<TenantModel>> getTenantsByLandlord(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: TenantStatus.active.toString())
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// All tenants for a landlord (any status), e.g. former tenants in Old documents.
  Stream<List<TenantModel>> getTenantsByLandlordAll(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<TenantModel>> getTenantsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .where('status', isEqualTo: TenantStatus.active.toString())
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// One-shot active tenants for reports (same filter as stream).
  /// All tenants for this landlord (any status). Uses only `landlordId` so rules
  /// allow the query; no `orderBy` to avoid extra composite indexes.
  Future<List<TenantModel>> getAllTenantsForLandlordOnce(String landlordId) async {
    if (landlordId.isEmpty) return [];
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .get();
      final list = snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      throw 'Error fetching tenants: $e';
    }
  }

  /// Resolve tenant by Auth uid scoped to [landlordId] so Firestore never has to
  /// consider other landlords' tenant rows in the same query (avoids permission-denied).
  Future<TenantModel?> getTenantByUserIdForLandlord(
    String userId,
    String landlordId,
  ) async {
    if (userId.isEmpty || landlordId.isEmpty) return null;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) return null;
      return TenantModel.fromMap(
        snapshot.docs.first.data(),
        snapshot.docs.first.id,
      );
    } catch (e) {
      throw 'Error fetching tenant by user: $e';
    }
  }

  Future<List<TenantModel>> getActiveTenantsForLandlordOnce(String landlordId) async {
    if (landlordId.isEmpty) return [];
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .where('status', isEqualTo: TenantStatus.active.toString())
          .get();
      final list = snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      throw 'Error fetching tenants: $e';
    }
  }

  /// Active tenants for a single property.
  ///
  /// When [landlordId] is set (landlord viewing reports / lists), the query uses
  /// `landlordId` + `propertyId` + `status` so Firestore security rules can
  /// allow it. A query filtered only by `propertyId` is **rejected** for
  /// landlords (`permission-denied`) because rules cannot prove every matching
  /// document belongs to that user.
  ///
  /// For **caretakers**, omit [landlordId] so the query stays
  /// `propertyId` + `status` (allowed for assigned property).
  Future<List<TenantModel>> getActiveTenantsForPropertyOnce(
    String propertyId, {
    String? landlordId,
  }) async {
    if (propertyId.isEmpty) return [];
    try {
      Query<Map<String, dynamic>> q = _firestore.collection(_collection);
      if (landlordId != null && landlordId.isNotEmpty) {
        q = q
            .where('landlordId', isEqualTo: landlordId)
            .where('propertyId', isEqualTo: propertyId)
            .where('status', isEqualTo: TenantStatus.active.toString());
      } else {
        q = q
            .where('propertyId', isEqualTo: propertyId)
            .where('status', isEqualTo: TenantStatus.active.toString());
      }
      final snapshot = await q.get();
      final list = snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      throw 'Error fetching tenants: $e';
    }
  }

  Future<TenantModel?> getTenantById(String tenantId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(tenantId).get();
      if (!doc.exists) return null;
      return TenantModel.fromMap(doc.data()!, doc.id);
    } catch (e) {
      throw 'Error fetching tenant: $e';
    }
  }

  Future<TenantModel?> getTenantByUserId(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) return null;
      return TenantModel.fromMap(
        snapshot.docs.first.data(),
        snapshot.docs.first.id,
      );
    } catch (e) {
      throw 'Error fetching tenant by user: $e';
    }
  }

  Stream<TenantModel?> streamActiveTenantByUserId(String userId) {
    if (userId.isEmpty) {
      return Stream.value(null);
    }
    return _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .limit(8)
        .snapshots()
        .map((snap) {
      for (final d in snap.docs) {
        final t = TenantModel.fromMap(d.data(), d.id);
        if (t.status == TenantStatus.active) return t;
      }
      return null;
    });
  }

  Future<TenantModel?> getTenantByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('tenantEmail', isEqualTo: normalized)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) return null;
      return TenantModel.fromMap(
        snapshot.docs.first.data(),
        snapshot.docs.first.id,
      );
    } catch (e) {
      throw 'Error fetching tenant by email: $e';
    }
  }

  Future<void> updateTenantUserId(String tenantId, String userId) async {
    try {
      await _firestore.collection(_collection).doc(tenantId).update({
        'userId': userId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw 'Error linking tenant to user: $e';
    }
  }

  Future<void> createTenant(TenantModel tenant) async {
    try {
      final docRef = await _firestore.collection(_collection).add(tenant.toMap());
      final name = tenant.additionalInfo?['fullName'] as String?;
      await _roomService.markRoomOccupied(
        propertyId: tenant.propertyId,
        roomName: tenant.unitNumber,
        tenantId: docRef.id,
        tenantName: name,
      );
    } catch (e) {
      throw 'Error creating tenant: $e';
    }
  }

  /// All tenant rows for this property (any status), for landlord property deletion.
  Future<List<TenantModel>> getTenantsForPropertyAllOnce(
    String propertyId,
    String landlordId,
  ) async {
    if (propertyId.isEmpty || landlordId.isEmpty) return [];
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .where('propertyId', isEqualTo: propertyId)
          .get();
      return snapshot.docs
          .map((doc) => TenantModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching tenants for property: $e';
    }
  }

  /// Mark every tenant on this property as moved out and preserve details for **Old documents**.
  Future<void> archiveTenantsForDeletedProperty({
    required String propertyId,
    required String landlordId,
    required String propertyName,
  }) async {
    final tenants = await getTenantsForPropertyAllOnce(propertyId, landlordId);
    if (tenants.isEmpty) return;
    const chunk = 400;
    for (var i = 0; i < tenants.length; i += chunk) {
      final batch = _firestore.batch();
      final slice = tenants.skip(i).take(chunk).toList();
      for (final t in slice) {
        batch.update(_firestore.collection(_collection).doc(t.id), {
          'status': TenantStatus.inactive.toString(),
          'moveOutDate': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'archivedPropertyName': propertyName,
          'propertyDeletedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  Future<void> deactivateTenant(String tenantId) async {
    try {
      final ref = _firestore.collection(_collection).doc(tenantId);
      final snap = await ref.get();
      if (!snap.exists) return;
      final t = TenantModel.fromMap(snap.data()!, snap.id);
      await _roomService.markRoomEmpty(
        propertyId: t.propertyId,
        roomName: t.unitNumber,
      );
      await ref.update({
        'status': TenantStatus.inactive.toString(),
        'moveOutDate': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw 'Error deactivating tenant: $e';
    }
  }
}
