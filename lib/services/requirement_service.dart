import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/requirement_model.dart';

class RequirementService {
  final FirebaseFirestore _firestore;

  RequirementService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _requirementsCollection =>
      _firestore.collection('requirements');

  Future<String> createRequirement(RequirementModel requirement) async {
    try {
      final DocumentReference<Map<String, dynamic>> document =
          _requirementsCollection.doc();

      final RequirementModel requirementToSave = requirement.copyWith(
        id: document.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await document.set(requirementToSave.toMap());

      return document.id;
    } catch (e) {
      throw Exception('Failed to create requirement: $e');
    }
  }

  Future<List<RequirementModel>> getRequirements(String eventId) async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot =
          await _requirementsCollection
              .where('eventId', isEqualTo: eventId)
              .get();

      return snapshot.docs
          .map((doc) => RequirementModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to get requirements: $e');
    }
  }

  Future<RequirementModel?> getRequirementById(String requirementId) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> document =
          await _requirementsCollection.doc(requirementId).get();

      if (!document.exists || document.data() == null) {
        return null;
      }

      return RequirementModel.fromMap(document.data()!, document.id);
    } catch (e) {
      throw Exception('Failed to get requirement: $e');
    }
  }

  Future<void> updateRequirement(RequirementModel requirement) async {
    try {
      final RequirementModel requirementToUpdate = requirement.copyWith(
        updatedAt: DateTime.now(),
      );

      await _requirementsCollection
          .doc(requirement.id)
          .update(requirementToUpdate.toMap());
    } catch (e) {
      throw Exception('Failed to update requirement: $e');
    }
  }

  Future<void> deleteRequirement(String requirementId) async {
    try {
      await _requirementsCollection.doc(requirementId).delete();
    } catch (e) {
      throw Exception('Failed to delete requirement: $e');
    }
  }
}
