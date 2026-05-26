import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/maintenance_model.dart';
import '../models/maintenance_message_model.dart';

class MaintenanceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'maintenance';
  final String _messagesCollection = 'maintenance_messages';

  Stream<List<MaintenanceModel>> getMaintenanceByLandlord(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('reportedDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<MaintenanceModel>> getMaintenanceByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .orderBy('reportedDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<MaintenanceModel>> getMaintenanceByTenant(String tenantId) {
    return _firestore
        .collection(_collection)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('reportedDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<MaintenanceModel>> getPendingMaintenance(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .where('status', isEqualTo: 'pending')
        .orderBy('reportedDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// Count of issues still in `pending` status (dashboard stat — excludes inProgress/resolved/cancelled).
  Stream<int> getPendingMaintenanceCountByLandlord(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Stream<int> getPendingMaintenanceCountByProperty(String propertyId) {
    return getPendingMaintenance(propertyId).map((list) => list.length);
  }

  Stream<int> getPendingMaintenanceCountByTenant(String tenantId) {
    return _firestore
        .collection(_collection)
        .where('tenantId', isEqualTo: tenantId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Future<MaintenanceModel?> getMaintenanceById(String maintenanceId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(maintenanceId).get();
      if (doc.exists) {
        return MaintenanceModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw 'Error fetching maintenance: $e';
    }
  }

  Future<String> createMaintenance(MaintenanceModel maintenance) async {
    try {
      final docRef = await _firestore.collection(_collection).add(maintenance.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating maintenance request: $e';
    }
  }

  Future<void> updateMaintenance(MaintenanceModel maintenance) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(maintenance.id)
          .update(maintenance.toMap());
    } catch (e) {
      throw 'Error updating maintenance: $e';
    }
  }

  Future<void> assignMaintenance(String maintenanceId, String assignedTo) async {
    try {
      await _firestore.collection(_collection).doc(maintenanceId).update({
        'assignedTo': assignedTo,
        'status': 'inProgress',
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error assigning maintenance: $e';
    }
  }

  Future<void> resolveMaintenance(
    String maintenanceId, {
    double? cost,
    String? notes,
  }) async {
    try {
      final updates = <String, dynamic>{
        'status': 'resolved',
        'resolvedDate': DateTime.now(),
        'updatedAt': DateTime.now(),
      };
      if (cost != null) updates['cost'] = cost;
      if (notes != null) updates['notes'] = notes;

      await _firestore.collection(_collection).doc(maintenanceId).update(updates);
    } catch (e) {
      throw 'Error resolving maintenance: $e';
    }
  }

  // ——— Maintenance messages (feedback & announcements) ———

  Future<String> addResponse({
    required String requestId,
    required String propertyId,
    required String landlordId,
    required String authorId,
    required String authorRole,
    required String authorName,
    required String message,
  }) async {
    try {
      final ref = await _firestore.collection(_messagesCollection).add({
        'requestId': requestId,
        'propertyId': propertyId,
        'landlordId': landlordId,
        'targetTenantId': null,
        'authorId': authorId,
        'authorRole': authorRole,
        'authorName': authorName,
        'type': 'response',
        'message': message,
        'createdAt': DateTime.now(),
      });
      return ref.id;
    } catch (e) {
      throw 'Error adding response: $e';
    }
  }

  Future<String> addAnnouncement({
    required String propertyId,
    required String landlordId,
    String? targetTenantId,
    required String authorId,
    required String authorRole,
    required String authorName,
    required String message,
  }) async {
    try {
      final ref = await _firestore.collection(_messagesCollection).add({
        'requestId': null,
        'propertyId': propertyId,
        'landlordId': landlordId,
        'targetTenantId': targetTenantId,
        'authorId': authorId,
        'authorRole': authorRole,
        'authorName': authorName,
        'type': 'announcement',
        'message': message,
        'createdAt': DateTime.now(),
      });
      return ref.id;
    } catch (e) {
      throw 'Error adding announcement: $e';
    }
  }

  Stream<List<MaintenanceMessageModel>> getMessagesByRequest(String requestId) {
    return _firestore
        .collection(_messagesCollection)
        .where('requestId', isEqualTo: requestId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceMessageModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// Announcements for a tenant: general (targetTenantId null) for this property + targeted to this tenant.
  Stream<List<MaintenanceMessageModel>> getAnnouncementsForTenant({
    required String tenantId,
    required String propertyId,
  }) {
    return _firestore
        .collection(_messagesCollection)
        .where('propertyId', isEqualTo: propertyId)
        .where('type', isEqualTo: 'announcement')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => MaintenanceMessageModel.fromMap(doc.data(), doc.id))
          .where((m) {
        final target = m.targetTenantId;
        final isGeneral = target == null || target.toString().trim().isEmpty;
        return isGeneral || target == tenantId;
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// All announcements for a property (caretaker/landlord view).
  Stream<List<MaintenanceMessageModel>> getAnnouncementsByProperty(
      String propertyId) {
    return _firestore
        .collection(_messagesCollection)
        .where('propertyId', isEqualTo: propertyId)
        .where('type', isEqualTo: 'announcement')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MaintenanceMessageModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// Deletes maintenance requests and related messages for this landlord property.
  /// Uses landlordId + propertyId filters so Firestore rules can authorize the query.
  Future<void> deleteAllMaintenanceForProperty({
    required String propertyId,
    required String landlordId,
  }) async {
    if (propertyId.isEmpty || landlordId.isEmpty) return;
    try {
      const chunk = 400;
      final maintenanceSnapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .get();
      final maintenanceDocs = maintenanceSnapshot.docs
          .where((d) => (d.data()['propertyId'] ?? '').toString() == propertyId)
          .toList();
      for (var i = 0; i < maintenanceDocs.length; i += chunk) {
        final batch = _firestore.batch();
        final slice = maintenanceDocs.skip(i).take(chunk);
        for (final doc in slice) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      final messagesSnapshot = await _firestore
          .collection(_messagesCollection)
          .where('landlordId', isEqualTo: landlordId)
          .get();
      final messageDocs = messagesSnapshot.docs
          .where((d) => (d.data()['propertyId'] ?? '').toString() == propertyId)
          .toList();
      for (var i = 0; i < messageDocs.length; i += chunk) {
        final batch = _firestore.batch();
        final slice = messageDocs.skip(i).take(chunk);
        for (final doc in slice) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      throw 'Error deleting maintenance for property: $e';
    }
  }
}









