import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Firestore CRUD service for managing documents in the `items` collection.
class CrudService {
  CrudService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get items =>
      _firestore.collection('items');

  /// CREATE: Adds a new item document to Firestore.
  Future<DocumentReference<Map<String, dynamic>>> addItem(
    String name,
    int quantity,
  ) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    if (quantity < 0) {
      throw ArgumentError('Quantity cannot be negative.');
    }

    try {
      return await items.add({
        'name': trimmedName,
        'quantity': quantity,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      debugPrint('Firestore addItem failed (${e.code}): ${e.message}');
      rethrow;
    }
  }

  /// READ: Streams all item documents ordered by creation time (newest first).
  Stream<QuerySnapshot<Map<String, dynamic>>> getItemsStream() {
    return items.orderBy('createdAt', descending: true).snapshots();
  }

  /// READ (one-time): Fetches all item documents once.
  Future<QuerySnapshot<Map<String, dynamic>>> getItems() async {
    try {
      return await items.orderBy('createdAt', descending: true).get();
    } on FirebaseException catch (e) {
      debugPrint('Firestore getItems failed (${e.code}): ${e.message}');
      rethrow;
    }
  }

  /// UPDATE: Updates an existing item document's `name` and `quantity`.
  Future<void> updateItem(
    String docId,
    String newName,
    int newQuantity,
  ) async {
    final trimmedId = docId.trim();
    final trimmedName = newName.trim();
    if (trimmedId.isEmpty) {
      throw ArgumentError('Document ID cannot be empty.');
    }
    if (trimmedName.isEmpty) {
      throw ArgumentError('Item name cannot be empty.');
    }
    if (newQuantity < 0) {
      throw ArgumentError('Quantity cannot be negative.');
    }

    try {
      await items.doc(trimmedId).update({
        'name': trimmedName,
        'quantity': newQuantity,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      debugPrint('Firestore updateItem failed (${e.code}): ${e.message}');
      rethrow;
    }
  }

  /// DELETE: Removes an item document by its Firestore document ID.
  Future<void> deleteItem(String docId) async {
    final trimmedId = docId.trim();
    if (trimmedId.isEmpty) {
      throw ArgumentError('Document ID cannot be empty.');
    }

    try {
      await items.doc(trimmedId).delete();
    } on FirebaseException catch (e) {
      debugPrint('Firestore deleteItem failed (${e.code}): ${e.message}');
      rethrow;
    }
  }
}
