import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PhoneAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Normalize Saudi phone numbers.

  static String normalizePhoneNumber(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    String phone = value.trim();

    for (int i = 0; i < 10; i++) {
      phone = phone.replaceAll(arabic[i], '$i');
      phone = phone.replaceAll(persian[i], '$i');
    }

    phone = phone.replaceAll(RegExp(r'[\s\-()]'), '');

    if (phone.startsWith('00966')) {
      phone = '+${phone.substring(2)}';
    } else if (phone.startsWith('966')) {
      phone = '+$phone';
    } else if (phone.startsWith('05')) {
      phone = '+966${phone.substring(1)}';
    } else if (phone.startsWith('5')) {
      phone = '+966$phone';
    }

    if (!RegExp(r'^\+9665[0-9]{8}$').hasMatch(phone)) {
      throw const FormatException('يرجى إدخال رقم جوال سعودي صحيح');
    }

    return phone;
  }

  // Send OTP.

  Future<void> sendOtp({
    required String phoneNumber,

    required void Function(PhoneAuthCredential credential)
    onVerificationCompleted,

    required void Function(String message) onVerificationFailed,

    required void Function(String verificationId, int? resendToken) onCodeSent,

    required void Function(String verificationId) onTimeout,

    int? resendToken,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phoneNumber);

    await _auth.verifyPhoneNumber(
      phoneNumber: normalizedPhone,

      timeout: const Duration(seconds: 60),

      forceResendingToken: resendToken,

      verificationCompleted: onVerificationCompleted,

      verificationFailed: (error) {
        onVerificationFailed(getErrorMessage(error));
      },

      codeSent: onCodeSent,

      codeAutoRetrievalTimeout: onTimeout,
    );
  }

  // Create OTP credential.

  PhoneAuthCredential createCredential({
    required String verificationId,
    required String smsCode,
  }) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    String code = smsCode.trim();

    for (int i = 0; i < 10; i++) {
      code = code.replaceAll(arabic[i], '$i');
      code = code.replaceAll(persian[i], '$i');
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const FormatException('رمز التحقق يجب أن يتكون من 6 أرقام');
    }

    if (verificationId.trim().isEmpty) {
      throw const FormatException('جلسة التحقق غير صالحة');
    }

    return PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: code,
    );
  }

  // Sign in using phone credentials.

  Future<UserCredential> signInWithPhone({
    required PhoneAuthCredential credential,
  }) async {
    return await _auth.signInWithCredential(credential);
  }

  // Check whether the user profile exists.

  Future<bool> hasUserProfile(String uid) async {
    if (uid.trim().isEmpty) return false;

    final document = await _firestore
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    return document.exists;
  }

  // Create a new phone-based account profile.

  Future<void> createPhoneProfile({
    required String name,
    required String userType,
    String businessName = '',
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('يرجى تسجيل الدخول أولًا');
    }

    final uid = user.uid;

    await user.reload();

    final refreshedUser = _auth.currentUser;

    if (refreshedUser == null || refreshedUser.uid != uid) {
      throw StateError('تغير الحساب الحالي');
    }

    final phone = refreshedUser.phoneNumber;

    if (phone == null || phone.isEmpty) {
      throw StateError('لم يتم التحقق من رقم الجوال');
    }

    final normalizedName = name.trim();

    final normalizedBusinessName = businessName.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('يرجى إدخال الاسم الكامل');
    }

    if (userType != 'customer' && userType != 'vendor') {
      throw ArgumentError('نوع الحساب غير صالح');
    }

    if (userType == 'vendor' && normalizedBusinessName.isEmpty) {
      throw ArgumentError('يرجى إدخال اسم النشاط التجاري');
    }

    await refreshedUser.getIdToken(true);

    final userRef = _firestore.collection('users').doc(uid);

    final vendorRef = _firestore.collection('vendors').doc(uid);

    final timestamp = FieldValue.serverTimestamp();

    await _firestore.runTransaction<void>((transaction) async {
      if (_auth.currentUser?.uid != uid) {
        throw StateError('تغير الحساب الحالي');
      }

      final existingUser = await transaction.get(userRef);

      if (existingUser.exists) {
        throw StateError('الحساب مسجل مسبقًا');
      }

      // Protect existing vendor data.

      if (userType == 'vendor') {
        final existingVendor = await transaction.get(vendorRef);

        if (existingVendor.exists) {
          throw StateError(
            'توجد بيانات سابقة لمزود الخدمة. '
            'يرجى مراجعة إدارة النظام.',
          );
        }
      }

      // Create the private user profile.

      transaction.set(userRef, {
        'id': uid,
        'name': normalizedName,
        'email': refreshedUser.email ?? '',
        'phone': phone,
        'userType': userType,
        'profileImageUrl': null,
        'createdAt': timestamp,
        'updatedAt': timestamp,
      });

      // Create the public vendor profile.

      if (userType == 'vendor') {
        transaction.set(vendorRef, {
          'userId': uid,
          'businessName': normalizedBusinessName,
          'email': refreshedUser.email ?? '',
          'category': '',
          'description': '',
          'location': '',

          // Business contact number is separate
          // from the verified login number.
          'phone': '',

          'profileImageUrl': '',
          'rating': 0,
          'createdAt': timestamp,
          'updatedAt': timestamp,
        });
      }
    });
  }

  // Link a phone number to an existing account.

  Future<void> linkPhoneNumber({
    required PhoneAuthCredential credential,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('يرجى تسجيل الدخول أولًا');
    }

    final uid = user.uid;

    await user.reload();

    final refreshedUser = _auth.currentUser;

    if (refreshedUser == null || refreshedUser.uid != uid) {
      throw StateError('تغير الحساب الحالي');
    }

    if (refreshedUser.phoneNumber?.isNotEmpty == true) {
      throw StateError('يوجد رقم جوال مرتبط بهذا الحساب بالفعل');
    }

    if (!await hasUserProfile(uid)) {
      throw StateError('بيانات الحساب غير مكتملة');
    }

    if (_auth.currentUser?.uid != uid) {
      throw StateError('تغير الحساب الحالي');
    }

    // Link credentials without creating a new UID.

    final result = await refreshedUser.linkWithCredential(credential);

    final linkedUser = result.user;

    if (linkedUser == null ||
        linkedUser.uid != uid ||
        linkedUser.phoneNumber?.isNotEmpty != true) {
      throw StateError('تعذر التحقق من ربط رقم الجوال');
    }

    if (_auth.currentUser?.uid != uid) {
      throw StateError('تغير الحساب الحالي');
    }

    await syncVerifiedPhone();
  }

  // Sync the verified phone with the private
  // user profile only.

  Future<void> syncVerifiedPhone() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('يرجى تسجيل الدخول أولًا');
    }

    final uid = user.uid;

    await user.reload();

    final refreshedUser = _auth.currentUser;

    if (refreshedUser == null || refreshedUser.uid != uid) {
      throw StateError('تغير الحساب الحالي');
    }

    final phone = refreshedUser.phoneNumber;

    if (phone == null || phone.isEmpty) {
      throw StateError('لا يوجد رقم جوال موثق');
    }

    await refreshedUser.getIdToken(true);

    final userRef = _firestore.collection('users').doc(uid);

    await _firestore.runTransaction<void>((transaction) async {
      if (_auth.currentUser?.uid != uid) {
        throw StateError('تغير الحساب الحالي');
      }

      final userDoc = await transaction.get(userRef);

      if (!userDoc.exists) {
        throw StateError('بيانات الحساب غير موجودة');
      }

      final data = userDoc.data();

      final role = data?['userType'];

      if (role != 'customer' && role != 'vendor') {
        throw StateError('نوع الحساب غير صالح');
      }

      // No update is required if already synced.

      if (data?['phone'] == phone) {
        return;
      }

      transaction.update(userRef, {
        'phone': phone,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // IMPORTANT:
      // Do not update vendors.phone.
      // It is the business contact number.
    });
  }

  // Sign out.

  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Current authenticated user.

  User? get currentUser => _auth.currentUser;

  // Arabic error messages.

  static String getErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-phone-number':
        return 'رقم الجوال غير صحيح';

      case 'missing-phone-number':
        return 'يرجى إدخال رقم الجوال';

      case 'invalid-verification-code':
        return 'رمز التحقق غير صحيح';

      case 'invalid-verification-id':
        return 'جلسة التحقق غير صالحة';

      case 'missing-verification-code':
        return 'يرجى إدخال رمز التحقق';

      case 'session-expired':
        return 'انتهت صلاحية الرمز، اطلب رمزًا جديدًا';

      case 'code-expired':
        return 'انتهت صلاحية رمز التحقق';

      case 'too-many-requests':
        return 'محاولات كثيرة، حاول لاحقًا';

      case 'quota-exceeded':
        return 'تم تجاوز الحد المسموح لإرسال الرموز';

      case 'network-request-failed':
        return 'تحقق من الاتصال بالإنترنت';

      case 'credential-already-in-use':
        return 'رقم الجوال مرتبط بحساب آخر';

      case 'phone-number-already-exists':
        return 'رقم الجوال مستخدم في حساب آخر';

      case 'account-exists-with-different-credential':
        return 'يوجد حساب مرتبط بطريقة تسجيل أخرى';

      case 'provider-already-linked':
        return 'رقم الجوال مرتبط بالحساب مسبقًا';

      case 'requires-recent-login':
        return 'سجل الدخول مجددًا لإتمام العملية';

      case 'operation-not-allowed':
        return 'تسجيل الدخول بالجوال غير مفعّل';

      case 'user-disabled':
        return 'هذا الحساب معطل';

      case 'user-not-found':
        return 'لم يتم العثور على الحساب';

      case 'invalid-credential':
        return 'بيانات التحقق غير صالحة';

      case 'invalid-app-credential':
        return 'تعذر التحقق من التطبيق';

      case 'app-not-authorized':
        return 'التطبيق غير مصرح له بالتحقق';

      default:
        return 'تعذر إتمام العملية: ${error.code}';
    }
  }
}
