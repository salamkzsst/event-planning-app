import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/payment_model.dart';
import '../models/payment_request_model.dart';

class PaymentServiceException implements Exception {
  final String code;
  final String message;
  final String userMessage;
  final bool retryable;

  const PaymentServiceException(
    this.code,
    this.message, {
    this.userMessage = 'حدث خطأ أثناء الدفع. حاولي مرة أخرى.',
    this.retryable = false,
  });

  @override
  String toString() => 'PaymentServiceException($code): $message';
}

class PaymentService {
  static const String _region = 'us-central1';
  static const String _paymentsCollection = 'payments';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  final int maxRetries;
  final Duration retryDelay;

  PaymentService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.maxRetries = 2,
    this.retryDelay = const Duration(seconds: 1),
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instanceFor(region: _region);

  // ==========================================
  // Authentication
  // ==========================================

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const PaymentServiceException(
        'unauthenticated',
        'No signed-in user.',
        userMessage: 'يجب تسجيل الدخول أولًا.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const PaymentServiceException(
        'auth_changed',
        'The authenticated user has changed.',
        userMessage: 'تغير الحساب الحالي. يرجى تسجيل الدخول مجددًا.',
      );
    }
  }

  // ==========================================
  // Idempotency Key
  // ==========================================

  static String generateIdempotencyKey() {
    final random = Random.secure();

    final randomPart = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();

    final timestamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);

    return 'REQ-$timestamp-$randomPart';
  }

  // ==========================================
  // Request Validation
  // ==========================================

  Map<String, dynamic> _validatedRequestMap(PaymentRequestModel request) {
    final map = request.toMap();

    final key = map['idempotencyKey'];
    final items = map['items'];

    if (key is! String || !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(key)) {
      throw const PaymentServiceException(
        'invalid_request',
        'Invalid idempotency key.',
        userMessage: 'معرف عملية الدفع غير صالح.',
      );
    }

    if (items is! List || items.isEmpty) {
      throw const PaymentServiceException(
        'invalid_request',
        'At least one booking is required.',
        userMessage: 'اختاري حجزًا واحدًا على الأقل.',
      );
    }

    if (items.length > 50) {
      throw const PaymentServiceException(
        'invalid_request',
        'Too many bookings.',
        userMessage: 'الحد الأقصى هو 50 حجزًا لكل عملية دفع.',
      );
    }

    final seen = <String>{};

    for (final item in items) {
      if (item is! Map) {
        throw const PaymentServiceException(
          'invalid_request',
          'Each item must be a map.',
        );
      }

      final bookingId = item['bookingId'];
      final type = item['paymentType'];

      if (bookingId is! String ||
          bookingId.trim().isEmpty ||
          bookingId != bookingId.trim() ||
          bookingId.contains('/') ||
          bookingId == '.' ||
          bookingId == '..' ||
          bookingId.length > 128) {
        throw const PaymentServiceException(
          'invalid_request',
          'Invalid bookingId.',
          userMessage: 'معرف الحجز غير صالح.',
        );
      }

      if (type != 'deposit' && type != 'full' && type != 'remaining') {
        throw PaymentServiceException(
          'invalid_request',
          'Invalid paymentType: $type',
          userMessage: 'نوع الدفع غير صالح.',
        );
      }

      if (!seen.add(bookingId)) {
        throw const PaymentServiceException(
          'duplicate_booking',
          'The same booking appears twice.',
          userMessage: 'يوجد حجز مكرر في طلب الدفع.',
        );
      }
    }

    return map;
  }

  // ==========================================
  // Convert Firebase Response
  // ==========================================

  dynamic _deepConvert(dynamic value) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): _deepConvert(entry.value),
      };
    }

    if (value is List) {
      return value.map(_deepConvert).toList();
    }

    return value;
  }

  // ==========================================
  // Cloud Functions Error Handling
  // ==========================================

  PaymentServiceException _mapFunctionsError(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'unauthenticated':
        return PaymentServiceException(
          'unauthenticated',
          e.message ?? '',
          userMessage: 'يجب تسجيل الدخول أولًا.',
        );

      case 'permission-denied':
        return PaymentServiceException(
          'permission_denied',
          e.message ?? '',
          userMessage: 'لا تملكين صلاحية تنفيذ هذه العملية.',
        );

      case 'invalid-argument':
        return PaymentServiceException(
          'invalid_request',
          e.message ?? '',
          userMessage: 'بيانات الدفع غير صحيحة.',
        );

      case 'failed-precondition':
        return PaymentServiceException(
          'not_eligible',
          e.message ?? '',
          userMessage: 'الحجز غير مؤهل للدفع في الوقت الحالي.',
        );

      case 'already-exists':
        return PaymentServiceException(
          'idempotency_conflict',
          e.message ?? '',
          userMessage: 'معرف العملية مستخدم لطلب مختلف.',
        );

      case 'not-found':
        return PaymentServiceException(
          'not_found',
          e.message ?? '',
          userMessage: 'الحجز أو العملية غير موجودة.',
        );

      case 'unavailable':
      case 'deadline-exceeded':
        return PaymentServiceException(
          'network',
          e.message ?? '',
          userMessage:
              'تعذر التحقق من نتيجة العملية. '
              'أعيدي المحاولة باستخدام الطلب نفسه.',
          retryable: true,
        );

      case 'resource-exhausted':
        return PaymentServiceException(
          'resource_exhausted',
          e.message ?? '',
          userMessage: 'عدد الطلبات مرتفع حاليًا. حاولي لاحقًا.',
        );

      default:
        return PaymentServiceException(
          'server_error',
          e.message ?? e.code,
          userMessage:
              'تعذر التحقق من نتيجة العملية. '
              'يرجى مراجعة سجل المدفوعات.',
        );
    }
  }

  // ==========================================
  // Call Firebase Functions
  // ==========================================

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> payload,
  ) async {
    final uid = _requireUid();

    var attempt = 0;
    var delay = retryDelay;

    while (true) {
      _ensureSameUser(uid);

      try {
        final result = await _functions.httpsCallable(name).call(payload);

        _ensureSameUser(uid);

        final data = _deepConvert(result.data);

        if (data is! Map<String, dynamic>) {
          throw const PaymentServiceException(
            'bad_response',
            'Invalid server response.',
            userMessage: 'تعذر التحقق من نتيجة العملية.',
          );
        }

        return data;
      } on FirebaseFunctionsException catch (e) {
        _ensureSameUser(uid);

        final mapped = _mapFunctionsError(e);

        if (mapped.retryable && attempt < maxRetries) {
          attempt++;

          await Future<void>.delayed(delay);

          delay = Duration(milliseconds: delay.inMilliseconds * 2);

          continue;
        }

        throw mapped;
      }
    }
  }

  // ==========================================
  // Convert Firestore Document
  // ==========================================

  PaymentModel _paymentFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = Map<String, dynamic>.from(doc.data() ?? <String, dynamic>{});

    data['paymentId'] = doc.id;

    return PaymentModel.fromMap(data, docId: doc.id);
  }

  // ==========================================
  // Get Customer Payments
  // ==========================================

  Future<List<PaymentModel>> getMyPayments() async {
    final uid = _requireUid();

    final snapshot = await _firestore
        .collection(_paymentsCollection)
        .where('customerId', isEqualTo: uid)
        .get();

    _ensureSameUser(uid);

    final payments = snapshot.docs.map(_paymentFromDoc).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return payments;
  }

  // ==========================================
  // Get Payment Details
  // ==========================================

  Future<PaymentModel?> getPaymentById(String paymentId) async {
    final uid = _requireUid();

    if (paymentId.trim().isEmpty ||
        paymentId.contains('/') ||
        paymentId == '.' ||
        paymentId == '..') {
      return null;
    }

    try {
      final doc = await _firestore
          .collection(_paymentsCollection)
          .doc(paymentId)
          .get();

      _ensureSameUser(uid);

      if (!doc.exists) {
        return null;
      }

      final data = doc.data();

      if (data == null || data['customerId'] != uid) {
        return null;
      }

      return _paymentFromDoc(doc);
    } on FirebaseException catch (e) {
      _ensureSameUser(uid);

      if (e.code == 'permission-denied' || e.code == 'not-found') {
        return null;
      }

      rethrow;
    }
  }

  // ==========================================
  // Watch Customer Payments
  // ==========================================

  Stream<List<PaymentModel>> watchMyPayments() {
    final uid = _requireUid();

    return _firestore
        .collection(_paymentsCollection)
        .where('customerId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          _ensureSameUser(uid);

          return snapshot.docs.map(_paymentFromDoc).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        });
  }

  // ==========================================
  // Get Payment Quote
  // ==========================================

  Future<Map<String, dynamic>> getPaymentQuote(
    PaymentRequestModel request,
  ) async {
    _requireUid();

    final payload = _validatedRequestMap(request);

    return _call('getPaymentQuote', payload);
  }

  // ==========================================
  // Process Hybrid Payment
  // ==========================================

  Future<Map<String, dynamic>> processPayment(
    PaymentRequestModel request,
  ) async {
    _requireUid();

    final payload = _validatedRequestMap(request);

    final data = await _call('processHybridPayment', payload);

    if (data['success'] != true ||
        data['status'] != 'succeeded' ||
        data['isTest'] != true ||
        data['paymentId'] is! String ||
        (data['paymentId'] as String).isEmpty ||
        data['transactionId'] is! String ||
        (data['transactionId'] as String).isEmpty ||
        data['totalAmount'] is! int ||
        (data['totalAmount'] as int) <= 0 ||
        data['currency'] != 'SAR') {
      throw const PaymentServiceException(
        'payment_unverified',
        'Payment success could not be verified.',
        userMessage:
            'تعذر التحقق من نجاح العملية. '
            'راجعي سجل المدفوعات قبل إعادة المحاولة.',
      );
    }

    return data;
  }
}
