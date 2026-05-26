import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/document_model.dart';

class DocumentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'documents';

  Stream<List<DocumentModel>> getDocumentsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .orderBy('issueDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => DocumentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Stream<List<DocumentModel>> getDocumentsByTenant(String tenantId) {
    return _firestore
        .collection(_collection)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('issueDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => DocumentModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  Future<DocumentModel?> getDocumentById(String documentId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(documentId).get();
      if (doc.exists) {
        return DocumentModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw 'Error fetching document: $e';
    }
  }

  Future<String> createDocument(DocumentModel document) async {
    try {
      final docRef = await _firestore.collection(_collection).add(document.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating document: $e';
    }
  }

  Future<void> updateDocument(DocumentModel document) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(document.id)
          .update(document.toMap());
    } catch (e) {
      throw 'Error updating document: $e';
    }
  }

  Future<void> signDocument(String documentId, String signedBy) async {
    try {
      await _firestore.collection(_collection).doc(documentId).update({
        'status': 'signed',
        'signedBy': signedBy,
        'signedDate': DateTime.now(),
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error signing document: $e';
    }
  }

  Future<void> deleteDocument(String documentId) async {
    try {
      await _firestore.collection(_collection).doc(documentId).delete();
    } catch (e) {
      throw 'Error deleting document: $e';
    }
  }
}









