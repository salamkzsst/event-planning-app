import 'package:cloud_firestore/cloud_firestore.dart';

class FavoriteService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final String _collection = 'favorites';

  Future<void> addToFavorites(
    String userId,
    String itemId,
    String itemType,
  ) async {
    try {
      String docId = '${userId}_$itemId';

      await _firestore.collection(_collection).doc(docId).set({
        'userId': userId,
        'itemId': itemId,
        'itemType': itemType,
        'createdAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to add to favorites: $e');
    }
  }

  Future<void> removeFromFavorites(String userId, String itemId) async {
    try {
      String docId = '${userId}_$itemId';

      await _firestore.collection(_collection).doc(docId).delete();
    } catch (e) {
      throw Exception('Failed to remove from favorites: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getUserFavorites(String userId) async {
    try {
      QuerySnapshot snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .get();

      return snapshot.docs
          .map((doc) => {'id': doc.id, ...(doc.data() as Map<String, dynamic>)})
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch user favorites: $e');
    }
  }

  Future<bool> isFavorite(String userId, String itemId) async {
    try {
      String docId = '${userId}_$itemId';

      DocumentSnapshot doc = await _firestore
          .collection(_collection)
          .doc(docId)
          .get();

      return doc.exists;
    } catch (e) {
      throw Exception('Failed to check favorite status: $e');
    }
  }
}
