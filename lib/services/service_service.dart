import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service_model.dart';

class ServiceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final String _collection = 'services';

  Future<void> createService(ServiceModel service) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(service.id)
          .set(service.toMap());
    } catch (e) {
      throw Exception('Failed to create service: $e');
    }
  }

  Future<List<ServiceModel>> getServices() async {
    try {
      QuerySnapshot snapshot = await _firestore.collection(_collection).get();

      return snapshot.docs
          .map(
            (doc) => ServiceModel.fromMap(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch services: $e');
    }
  }

  Future<ServiceModel?> getServiceById(String serviceId) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection(_collection)
          .doc(serviceId)
          .get();

      if (doc.exists) {
        return ServiceModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }

      return null;
    } catch (e) {
      throw Exception('Failed to fetch service by id: $e');
    }
  }

  Future<List<ServiceModel>> getServicesByVendorId(String vendorId) async {
    try {
      QuerySnapshot snapshot = await _firestore
          .collection(_collection)
          .where('vendorId', isEqualTo: vendorId)
          .get();

      return snapshot.docs
          .map(
            (doc) => ServiceModel.fromMap(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch services by vendor id: $e');
    }
  }

  Future<void> updateService(ServiceModel service) async {
    try {
      final updatedData = service.copyWith(updatedAt: DateTime.now()).toMap();

      await _firestore
          .collection(_collection)
          .doc(service.id)
          .update(updatedData);
    } catch (e) {
      throw Exception('Failed to update service: $e');
    }
  }

  Future<void> deleteService(String serviceId) async {
    try {
      await _firestore.collection(_collection).doc(serviceId).delete();
    } catch (e) {
      throw Exception('Failed to delete service: $e');
    }
  }

  Future<List<ServiceModel>> searchServices({
    String? query,
    String? category,
    double? maxPrice,
    String? location,
  }) async {
    try {
      Query<Map<String, dynamic>> ref = _firestore.collection(_collection);

      if (category != null && category.isNotEmpty) {
        ref = ref.where('category', isEqualTo: category);
      }

      if (location != null && location.isNotEmpty) {
        ref = ref.where('location', isEqualTo: location);
      }

      if (maxPrice != null) {
        ref = ref.where('price', isLessThanOrEqualTo: maxPrice);
      }

      QuerySnapshot snapshot = await ref.get();

      var services = snapshot.docs
          .map(
            (doc) => ServiceModel.fromMap(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();

      if (query != null && query.isNotEmpty) {
        var lowerQuery = query.toLowerCase();

        services = services
            .where(
              (s) =>
                  s.name.toLowerCase().contains(lowerQuery) ||
                  s.description.toLowerCase().contains(lowerQuery),
            )
            .toList();
      }

      return services;
    } catch (e) {
      throw Exception('Failed to search services: $e');
    }
  }
}
