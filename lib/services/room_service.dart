import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/room_model.dart';

class RoomService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'rooms';

  Stream<List<RoomModel>> getRoomsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => RoomModel.fromMap(doc.data(), doc.id)).toList());
  }

  Stream<List<RoomModel>> getFreeRoomsByProperty(String propertyId) {
    return _firestore
        .collection(_collection)
        .where('propertyId', isEqualTo: propertyId)
        .where('status', isEqualTo: RoomStatus.empty.toString())
        .orderBy('name')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => RoomModel.fromMap(doc.data(), doc.id)).toList());
  }

  Future<String> createRoom(RoomModel room) async {
    try {
      final docRef = await _firestore.collection(_collection).add(room.toMap());
      return docRef.id;
    } catch (e) {
      throw 'Error creating room: $e';
    }
  }

  Future<void> createRoomsForProperty(
    String propertyId,
    List<String> roomNames,
  ) async {
    final batch = _firestore.batch();
    final now = DateTime.now();

    for (final rawName in roomNames) {
      final name = rawName.trim();
      if (name.isEmpty) continue;

      final docRef = _firestore.collection(_collection).doc();
      final room = RoomModel(
        id: docRef.id,
        propertyId: propertyId,
        name: name,
        status: RoomStatus.empty,
        createdAt: now,
      );
      batch.set(docRef, room.toMap());
    }

    try {
      await batch.commit();
    } catch (e) {
      throw 'Error creating rooms: $e';
    }
  }

  Future<void> markRoomOccupied({
    required String propertyId,
    required String roomName,
    required String tenantId,
    String? tenantName,
  }) async {
    try {
      final trimmedName = roomName.trim();
      if (trimmedName.isEmpty) return;

      final query = await _firestore
          .collection(_collection)
          .where('propertyId', isEqualTo: propertyId)
          .where('name', isEqualTo: trimmedName)
          .limit(1)
          .get();

      if (query.docs.isEmpty) return;

      final doc = query.docs.first.reference;
      await doc.update({
        'status': RoomStatus.occupied.toString(),
        'tenantId': tenantId,
        'tenantName': tenantName,
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error marking room as occupied: $e';
    }
  }

  Future<void> markRoomEmpty({
    required String propertyId,
    required String roomName,
  }) async {
    try {
      final query = await _firestore
          .collection(_collection)
          .where('propertyId', isEqualTo: propertyId)
          .where('name', isEqualTo: roomName)
          .limit(1)
          .get();

      if (query.docs.isEmpty) return;

      final doc = query.docs.first.reference;
      await doc.update({
        'status': RoomStatus.empty.toString(),
        'tenantId': null,
        'tenantName': null,
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw 'Error marking room as empty: $e';
    }
  }

  /// Remove all room documents for a property (when landlord deletes the property).
  Future<void> deleteAllRoomsForProperty(String propertyId) async {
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
      throw 'Error deleting rooms for property: $e';
    }
  }
}

