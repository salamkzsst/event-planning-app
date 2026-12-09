import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserService {
  static const String _collectionName = 'users';

  final FirebaseFirestore _firestore;

  UserService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(_collectionName);

  Future<void> createUser(UserModel user) async {
    try {
      await _users.doc(user.id).set(user.toMap());
    } on FirebaseException catch (e) {
      throw Exception('Failed to create user profile: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to create user profile: $e');
    }
  }

  Future<List<UserModel>> getUsers() async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot = await _users
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final Map<String, dynamic> data = doc.data();

        return UserModel.fromMap(data, documentId: doc.id);
      }).toList();
    } on FirebaseException catch (e) {
      throw Exception('Failed to get users: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to get users: $e');
    }
  }

  Future<UserModel?> getUserById(String userId) async {
    try {
      if (userId.trim().isEmpty) {
        throw ArgumentError('userId cannot be empty.');
      }

      final DocumentSnapshot<Map<String, dynamic>> doc = await _users
          .doc(userId)
          .get();

      if (!doc.exists) {
        return null;
      }

      final Map<String, dynamic>? data = doc.data();

      if (data == null) {
        return null;
      }

      return UserModel.fromMap(data, documentId: doc.id);
    } on FirebaseException catch (e) {
      throw Exception('Failed to get user: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to get user: $e');
    }
  }

  Stream<UserModel?> watchUser(String userId) {
    if (userId.trim().isEmpty) {
      throw ArgumentError('userId cannot be empty.');
    }

    return _users.doc(userId).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }

      final Map<String, dynamic>? data = doc.data();

      if (data == null) {
        return null;
      }

      return UserModel.fromMap(data, documentId: doc.id);
    });
  }

  Future<void> updateUser(UserModel user) async {
    try {
      final UserModel updatedUser = user.copyWith(
        updatedAt: DateTime.now().toUtc(),
      );

      await _users.doc(user.id).update(updatedUser.toMap());
    } on FirebaseException catch (e) {
      throw Exception('Failed to update user: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to update user: $e');
    }
  }

  Future<void> deleteUser(String userId) async {
    try {
      if (userId.trim().isEmpty) {
        throw ArgumentError('userId cannot be empty.');
      }

      await _users.doc(userId).delete();
    } on FirebaseException catch (e) {
      throw Exception('Failed to delete user: ${e.message ?? e.code}');
    } catch (e) {
      throw Exception('Failed to delete user: $e');
    }
  }
}
