import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/user_document_model.dart';

class UserDocumentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'user_documents';
  final _storagePath = 'user_documents';

  /// Fetches documents by userId. Uses only a single-field filter so no composite index is required;
  /// results are sorted by uploadedAt descending in memory.
  Stream<List<UserDocumentModel>> getDocumentsByUser(String userId) {
    return _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => UserDocumentModel.fromMap(doc.data(), doc.id))
              .toList();
          list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
          return list;
        });
  }

  Future<String> _uploadFile(File file, String userId, UserDocumentType type) async {
    final ref = FirebaseStorage.instance
        .ref()
        .child(_storagePath)
        .child(userId)
        .child('${type.toString()}-${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<UserDocumentModel> addDocument({
    required String userId,
    required String ownerRole,
    required UserDocumentType type,
    required File imageFile,
    String? ownerName,
    String? landlordId,
    String? propertyId,
  }) async {
    final fileUrl = await _uploadFile(imageFile, userId, type);
    final fileName = imageFile.path.split(RegExp(r'[/\\]')).last;
    final model = UserDocumentModel(
      id: '',
      userId: userId,
      ownerRole: ownerRole,
      type: type,
      fileUrl: fileUrl,
      fileName: fileName,
      uploadedAt: DateTime.now(),
      ownerName: ownerName,
      landlordId: landlordId,
      propertyId: propertyId,
    );
    final docRef = await _firestore.collection(_collection).add(model.toMap());
    return UserDocumentModel(
      id: docRef.id,
      userId: model.userId,
      ownerRole: model.ownerRole,
      type: model.type,
      fileUrl: model.fileUrl,
      fileName: model.fileName,
      uploadedAt: model.uploadedAt,
      ownerName: model.ownerName,
      landlordId: model.landlordId,
      propertyId: model.propertyId,
    );
  }

  Future<void> deleteDocument(String documentId) async {
    await _firestore.collection(_collection).doc(documentId).delete();
  }

  /// Mark all documents for this user as submitted to landlord.
  /// If [landlordId] is set, also backfills landlordId on each doc so the landlord can read them in Details.
  /// If [revokeResubmit] is true (default), clears any landlord-allowed resubmit for this user.
  Future<void> submitDocumentsToLandlord(String userId, {String? landlordId, bool revokeResubmit = true}) async {
    final snapshot = await _firestore
        .collection(_collection)
        .where('userId', isEqualTo: userId)
        .get();
    final now = DateTime.now();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      final updates = <String, dynamic>{'submittedToLandlordAt': Timestamp.fromDate(now)};
      if (landlordId != null && landlordId.isNotEmpty) {
        final data = doc.data();
        if (data['landlordId'] == null || (data['landlordId'] as String).isEmpty) {
          updates['landlordId'] = landlordId;
        }
      }
      batch.update(doc.reference, updates);
    }
    await batch.commit();
    if (revokeResubmit) {
      await _firestore.collection(_resubmitCollection).doc(userId).delete();
    }
  }

  static const String _resubmitCollection = 'document_resubmit_allowed';

  /// Landlord allows this tenant/caretaker to resubmit documents one more time.
  Future<void> allowResubmit(String targetUserId, String landlordId) async {
    await _firestore.collection(_resubmitCollection).doc(targetUserId).set({
      'allowed': true,
      'landlordId': landlordId,
      'allowedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Whether the landlord has allowed this user to resubmit documents.
  Stream<bool> isResubmitAllowedStream(String userId) {
    return _firestore
        .collection(_resubmitCollection)
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists && (doc.data()?['allowed'] == true));
  }

  /// Stream of count of documents shared with this landlord (for dashboard stat).
  Stream<int> getDocumentCountByLandlord(String landlordId) {
    if (landlordId.isEmpty) return Stream.value(0);
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// All tenant/caretaker documents visible to this landlord (`landlordId` set on upload).
  /// Sorted by [UserDocumentModel.uploadedAt] descending in memory.
  Stream<List<UserDocumentModel>> getDocumentsByLandlord(String landlordId) {
    if (landlordId.isEmpty) return Stream.value([]);
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => UserDocumentModel.fromMap(doc.data(), doc.id))
              .toList();
          list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
          return list;
        });
  }

  /// Backfill landlordId on all documents for this user that don't have it.
  /// Call when tenant/caretaker opens Documents so the landlord can see docs in Details.
  Future<void> ensureLandlordIdOnDocuments(String userId, String landlordId) async {
    if (landlordId.isEmpty) return;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .get();
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['landlordId'] == null || (data['landlordId'] as String).isEmpty) {
          batch.update(doc.reference, {'landlordId': landlordId});
        }
      }
      await batch.commit();
    } catch (_) {
      // Ignore; backfill is best-effort
    }
  }

  /// Backfills missing `ownerName` on landlord-visible documents from users/{uid}.fullName.
  /// Returns number of documents updated.
  Future<int> backfillOwnerNamesForLandlord(String landlordId) async {
    if (landlordId.isEmpty) return 0;
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .get();
      if (snapshot.docs.isEmpty) return 0;

      final cache = <String, String?>{};
      final toUpdate = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final existing = (data['ownerName'] ?? '').toString().trim();
        if (existing.isNotEmpty) continue;
        toUpdate.add(doc);
      }
      if (toUpdate.isEmpty) return 0;

      for (final doc in toUpdate) {
        final uid = (doc.data()['userId'] ?? '').toString().trim();
        if (uid.isEmpty) continue;
        if (!cache.containsKey(uid)) {
          try {
            final userDoc = await _firestore.collection('users').doc(uid).get();
            final fullName = (userDoc.data()?['fullName'] as String?)?.trim();
            cache[uid] = (fullName != null && fullName.isNotEmpty) ? fullName : null;
          } catch (_) {
            cache[uid] = null;
          }
        }
      }

      const chunk = 400;
      var updated = 0;
      for (var i = 0; i < toUpdate.length; i += chunk) {
        final batch = _firestore.batch();
        final slice = toUpdate.skip(i).take(chunk);
        for (final doc in slice) {
          final uid = (doc.data()['userId'] ?? '').toString().trim();
          final name = cache[uid];
          if (name == null || name.isEmpty) continue;
          batch.update(doc.reference, {'ownerName': name});
          updated++;
        }
        await batch.commit();
      }
      return updated;
    } catch (e) {
      throw 'Error backfilling owner names: $e';
    }
  }
}
