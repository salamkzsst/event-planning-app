import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const int maxImageSize = 5 * 1024 * 1024;

  // Upload Service Image

  Future<String> uploadServiceImage({
    required XFile image,
    required String serviceId,
  }) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw Exception('يرجى تسجيل الدخول أولًا');
    }

    if (serviceId.trim().isEmpty || serviceId.contains('/')) {
      throw Exception('معرف الخدمة غير صحيح');
    }

    return _uploadImage(
      image: image,
      folder: 'services/$uid/$serviceId',
      expectedUid: uid,
    );
  }

  // Upload Vendor Business Profile Image

  Future<String> uploadVendorProfileImage({required XFile image}) async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw Exception('يرجى تسجيل الدخول أولًا');
    }

    return _uploadImage(
      image: image,
      folder: 'vendor_profiles/$uid',
      expectedUid: uid,
    );
  }

  // Shared Image Upload Method

  Future<String> _uploadImage({
    required XFile image,
    required String folder,
    required String expectedUid,
  }) async {
    final bytes = await image.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('ملف الصورة فارغ');
    }

    if (bytes.length > maxImageSize) {
      throw Exception('حجم الصورة يجب ألا يتجاوز 5 MB');
    }

    final name = image.name.toLowerCase();

    String extension;
    String contentType;

    if (name.endsWith('.png')) {
      extension = 'png';
      contentType = 'image/png';
    } else if (name.endsWith('.webp')) {
      extension = 'webp';
      contentType = 'image/webp';
    } else if (name.endsWith('.jpg') || name.endsWith('.jpeg')) {
      extension = 'jpg';
      contentType = 'image/jpeg';
    } else {
      throw Exception('صيغة الصورة غير مدعومة');
    }

    if (_auth.currentUser?.uid != expectedUid) {
      throw Exception('تغير حساب المستخدم');
    }

    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';

    final ref = _storage.ref().child('$folder/$fileName');

    await ref.putData(bytes, SettableMetadata(contentType: contentType));

    return await ref.getDownloadURL();
  }
}
