import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/property_model.dart';

class PropertyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'properties';

  Stream<List<PropertyModel>> getPropertiesByLandlord(String landlordId) {
    return _firestore
        .collection(_collection)
        .where('landlordId', isEqualTo: landlordId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PropertyModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  /// One-shot list for reports and exports (same ordering as stream).
  Future<List<PropertyModel>> getPropertiesByLandlordOnce(String landlordId) async {
    if (landlordId.isEmpty) return [];
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('landlordId', isEqualTo: landlordId)
          .orderBy('createdAt', descending: true)
          .get();
      return snapshot.docs
          .map((doc) => PropertyModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching properties: $e';
    }
  }

  Future<List<PropertyModel>> getAllProperties() async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .orderBy('createdAt', descending: true)
          .get();
      return snapshot.docs
          .map((doc) => PropertyModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw 'Error fetching properties: $e';
    }
  }

  Future<PropertyModel?> getPropertyById(String propertyId) async {
    try {
      final doc = await _firestore.collection(_collection).doc(propertyId).get();
      if (doc.exists) {
        return PropertyModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      throw 'Error fetching property: $e';
    }
  }

  Future<String> createProperty(PropertyModel property) async {
    try {
      final docRef = await _firestore.collection(_collection).add(property.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating property: $e';
    }
  }

  Future<void> updateProperty(PropertyModel property) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(property.id)
          .update(property.toMap());
    } catch (e) {
      throw 'Error updating property: $e';
    }
  }

  Future<void> deleteProperty(String propertyId) async {
    try {
      await _firestore.collection(_collection).doc(propertyId).delete();
    } catch (e) {
      throw 'Error deleting property: $e';
    }
  }

  Stream<List<PropertyModel>> searchProperties(String query) {
    return _firestore
        .collection(_collection)
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThanOrEqualTo: '$query\uf8ff')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PropertyModel.fromMap(doc.data(), doc.id))
            .toList());
  }
}









