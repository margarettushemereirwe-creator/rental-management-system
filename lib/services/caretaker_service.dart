import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/caretaker_model.dart';

class CaretakerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'caretakers';

  /// Get a single caretaker by id.
  Future<CaretakerModel?> getCaretakerById(String caretakerId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(caretakerId).get();
      if (doc.exists) {
        return CaretakerModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw 'Error fetching caretaker: $e';
    }
  }

  Stream<List<CaretakerModel>> getCaretakersByLandlord(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CaretakerModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// One-shot list for a landlord (no orderBy — single-field query on landlordId).
  Future<List<CaretakerModel>> getCaretakersByLandlordOnce(String landlordId) async {
    if (landlordId.isEmpty) return [];
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .get();
      final list = snapshot.docs
          .map((doc) => CaretakerModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      throw 'Error fetching caretakers: $e';
    }
  }

  /// Landlord-safe: only matches caretakers under [landlordId] (see [getCaretakerByUserId]).
  Future<CaretakerModel?> getCaretakerByUserIdForLandlord(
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
      return CaretakerModel.fromMap(
        snapshot.docs.first.data(),
        snapshot.docs.first.id,
      );
    } catch (e) {
      throw 'Error fetching caretaker: $e';
    }
  }

  /// Get the caretaker record for the current user (by Firebase Auth uid).
  /// Also updates users/{userId}/caretaker_property/current so Firestore rules can allow tenant/room read for this property.
  Future<CaretakerModel?> getCaretakerByUserId(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();
      if (snapshot.docs.isNotEmpty) {
        final caretaker = CaretakerModel.fromMap(
            snapshot.docs.first.data(), snapshot.docs.first.id);
        if (caretaker.propertyId.isNotEmpty) {
          _firestore
              .collection('users')
              .doc(userId)
              .collection('caretaker_property')
              .doc('current')
              .set({'propertyId': caretaker.propertyId});
        }
        return caretaker;
      }
      return null;
    } catch (e) {
      throw 'Error fetching caretaker: $e';
    }
  }

  /// Find a caretaker by email (for first-time activation / login).
  Future<CaretakerModel?> getCaretakerByEmail(String email) async {
    if (email.trim().isEmpty) return null;
    try {
      final normalized = email.trim().toLowerCase();
      var snapshot = await _firestore
          .collection(_collection)
          .where('caretakerEmail', isEqualTo: normalized)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) {
        snapshot = await _firestore
            .collection(_collection)
            .where('email', isEqualTo: normalized)
            .limit(1)
            .get();
      }
      if (snapshot.docs.isNotEmpty) {
        return CaretakerModel.fromMap(snapshot.docs.first.data(), snapshot.docs.first.id);
      }
      return null;
    } catch (e) {
      throw 'Error fetching caretaker by email: $e';
    }
  }

  Future<void> updateCaretakerUserId(String caretakerId, String userId) async {
    try {
      await _firestore.collection(_collection).doc(caretakerId).update({
        'userId': userId,
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error linking caretaker to user: $e';
    }
  }

  Future<String> createCaretaker(CaretakerModel caretaker) async {
    try {
      final docRef =
          await _firestore.collection(_collection).add(caretaker.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating caretaker: $e';
    }
  }

  Future<void> deleteCaretaker(String caretakerId) async {
    try {
      await _firestore.collection(_collection).doc(caretakerId).delete();
    } catch (e) {
      throw 'Error deleting caretaker: $e';
    }
  }

  Future<List<CaretakerModel>> getCaretakersForPropertyOnce(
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
          .map((doc) => CaretakerModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching caretakers for property: $e';
    }
  }

  /// When property is deleted: former caretakers appear under Old documents; clears caretaker_property cache.
  Future<void> archiveCaretakersForDeletedProperty({
    required String propertyId,
    required String landlordId,
    required String propertyName,
  }) async {
    final list = await getCaretakersForPropertyOnce(propertyId, landlordId);
    for (final c in list) {
      await _firestore.collection(_collection).doc(c.id).update({
        'leftAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'archivedPropertyName': propertyName,
        'propertyDeletedAt': FieldValue.serverTimestamp(),
      });
      final uid = c.userId?.trim();
      if (uid != null && uid.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('caretaker_property')
            .doc('current')
            .delete();
      }
    }
  }

  /// Mark caretaker as left (for old documents / records).
  Future<void> endCaretakerAssignment(String caretakerId) async {
    try {
      await _firestore.collection(_collection).doc(caretakerId).update({
        'leftAt': DateTime.now(),
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error ending caretaker assignment: $e';
    }
  }
}
