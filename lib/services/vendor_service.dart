import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/vendor_model.dart';

class VendorService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final String _collection = 'vendors';

  // Create Vendor

  Future<void> createVendor(VendorModel vendor) async {
    try {
      await _firestore
          .collection(_collection)
          .doc(vendor.id)
          .set(vendor.toMap());
    } catch (e) {
      throw Exception('Failed to create vendor: $e');
    }
  }

  // Get All Vendors

  Future<List<VendorModel>> getVendors() async {
    try {
      final snapshot = await _firestore.collection(_collection).get();

      return snapshot.docs
          .map((doc) => VendorModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch vendors: $e');
    }
  }

  // Get Vendor By ID

  Future<VendorModel?> getVendorById(String vendorId) async {
    final id = vendorId.trim();

    if (id.isEmpty) return null;

    try {
      final doc = await _firestore.collection(_collection).doc(id).get();

      if (doc.exists && doc.data() != null) {
        return VendorModel.fromMap(doc.data()!, doc.id);
      }

      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: id)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final vendorDoc = snapshot.docs.first;

        return VendorModel.fromMap(vendorDoc.data(), vendorDoc.id);
      }

      return null;
    } catch (e) {
      throw Exception('Failed to fetch vendor by id: $e');
    }
  }

  // Get Vendor By User ID

  Future<VendorModel?> getVendorByUserId(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;

        return VendorModel.fromMap(doc.data(), doc.id);
      }

      return null;
    } catch (e) {
      throw Exception('Failed to fetch vendor by user id: $e');
    }
  }

  // Get Current Vendor Business Profile

  Future<VendorModel?> getMyVendorProfile() async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw Exception('يرجى تسجيل الدخول أولًا');
    }

    final userDoc = await _firestore.collection('users').doc(uid).get();

    if (userDoc.data()?['userType'] != 'vendor') {
      throw Exception('هذه الخاصية متاحة لمزودي الخدمات فقط');
    }

    final vendor = await getVendorById(uid);

    if (_auth.currentUser?.uid != uid) {
      throw Exception('تغير حساب المستخدم');
    }

    if (vendor == null) {
      return null;
    }

    if (vendor.userId != uid) {
      throw Exception('لا تملك صلاحية الوصول إلى هذا الملف');
    }

    return vendor;
  }

  // Update Business Profile Only

  Future<void> updateBusinessProfile({
    required String vendorId,
    required String businessName,
    required String category,
    required String location,
    required String description,
    required String phone,
    required String email,
    String? profileImageUrl,
  }) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw Exception('يرجى تسجيل الدخول أولًا');
    }

    final id = vendorId.trim();
    final name = businessName.trim();
    final vendorCategory = category.trim();
    final city = location.trim();
    final about = description.trim();
    final contactPhone = phone.trim();
    final contactEmail = email.trim();

    if (id.isEmpty || id.contains('/')) {
      throw Exception('معرف مزود الخدمة غير صحيح');
    }

    if (name.isEmpty) {
      throw Exception('يرجى إدخال اسم النشاط التجاري');
    }

    if (vendorCategory.isEmpty) {
      throw Exception('يرجى اختيار تصنيف النشاط');
    }

    if (city.isEmpty) {
      throw Exception('يرجى إدخال المدينة');
    }

    if (contactEmail.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(contactEmail)) {
      throw Exception('البريد الإلكتروني غير صحيح');
    }

    if (contactPhone.isNotEmpty &&
        !RegExp(r'^(05[0-9]{8}|\+9665[0-9]{8})$').hasMatch(contactPhone)) {
      throw Exception('رقم التواصل التجاري غير صحيح');
    }

    final userRef = _firestore.collection('users').doc(uid);

    final vendorRef = _firestore.collection(_collection).doc(id);

    await _firestore.runTransaction<void>((transaction) async {
      if (_auth.currentUser?.uid != uid) {
        throw Exception('تغير حساب المستخدم');
      }

      final userDoc = await transaction.get(userRef);

      if (userDoc.data()?['userType'] != 'vendor') {
        throw Exception('هذه الخاصية متاحة لمزودي الخدمات فقط');
      }

      final vendorDoc = await transaction.get(vendorRef);

      if (!vendorDoc.exists || vendorDoc.data() == null) {
        throw Exception('لم يتم العثور على الملف التجاري');
      }

      if (vendorDoc.data()?['userId'] != uid) {
        throw Exception('لا تملك صلاحية تعديل هذا الملف');
      }

      final Map<String, dynamic> updatedData = {
        'businessName': name,
        'category': vendorCategory,
        'location': city,
        'description': about,
        'phone': contactPhone,
        'email': contactEmail,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (profileImageUrl != null) {
        updatedData['profileImageUrl'] = profileImageUrl.trim();
      }

      if (_auth.currentUser?.uid != uid) {
        throw Exception('تغير حساب المستخدم');
      }

      transaction.update(vendorRef, updatedData);
    });
  }

  // Existing Vendor Update Method

  Future<void> updateVendor(VendorModel vendor) async {
    try {
      final updatedData = vendor.copyWith(updatedAt: DateTime.now()).toMap();

      await _firestore
          .collection(_collection)
          .doc(vendor.id)
          .update(updatedData);
    } catch (e) {
      throw Exception('Failed to update vendor: $e');
    }
  }

  // Delete Vendor

  Future<void> deleteVendor(String vendorId) async {
    try {
      await _firestore.collection(_collection).doc(vendorId).delete();
    } catch (e) {
      throw Exception('Failed to delete vendor: $e');
    }
  }

  // Search Vendors

  Future<List<VendorModel>> searchVendors({
    String? query,
    String? category,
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

      final snapshot = await ref.get();

      var vendors = snapshot.docs
          .map((doc) => VendorModel.fromMap(doc.data(), doc.id))
          .toList();

      if (query != null && query.isNotEmpty) {
        final lowerQuery = query.toLowerCase();

        vendors = vendors
            .where(
              (v) =>
                  v.businessName.toLowerCase().contains(lowerQuery) ||
                  v.description.toLowerCase().contains(lowerQuery),
            )
            .toList();
      }

      return vendors;
    } catch (e) {
      throw Exception('Failed to search vendors: $e');
    }
  }
}
