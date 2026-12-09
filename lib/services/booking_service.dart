import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/booking_model.dart';
import 'payment_calculator.dart';

class BookingService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  BookingService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _bookingsCollection =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get _servicesCollection =>
      _firestore.collection('services');

  // =========================================
  // Authentication
  // =========================================

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('يرجى تسجيل الدخول أولًا.');
    }

    return uid;
  }

  bool _validId(String value) {
    return value.isNotEmpty &&
        value.trim() == value &&
        !value.contains('/') &&
        value != '.' &&
        value != '..' &&
        value.length <= 128 &&
        !RegExp(r'^__.*__$').hasMatch(value);
  }

  // =========================================
  // Create Booking
  // =========================================

  Future<String> createBooking(BookingModel booking) async {
    final currentUserId = _requireUid();

    if (!_validId(booking.vendorId) ||
        !_validId(booking.serviceId) ||
        !_validId(booking.eventId)) {
      throw ArgumentError('بيانات الحجز غير مكتملة.');
    }

    final bookingRef = _bookingsCollection.doc();

    final serviceRef = _servicesCollection.doc(booking.serviceId);

    await _firestore.runTransaction<void>((transaction) async {
      final serviceSnapshot = await transaction.get(serviceRef);

      if (!serviceSnapshot.exists || serviceSnapshot.data() == null) {
        throw StateError('الخدمة غير موجودة.');
      }

      final service = serviceSnapshot.data()!;

      // Verify service ownership.

      if (service['vendorId'] != booking.vendorId ||
          service['providerId'] != booking.vendorId) {
        throw StateError('بيانات مزود الخدمة غير متطابقة.');
      }

      // Verify service availability.

      if (service['isAvailable'] != true) {
        throw StateError('الخدمة غير متاحة للحجز حاليًا.');
      }

      // Read price from Firestore.

      final rawPrice = service['price'];

      if (rawPrice is! num ||
          !rawPrice.isFinite ||
          rawPrice <= 0 ||
          rawPrice > 10000000) {
        throw StateError('سعر الخدمة غير صالح.');
      }

      final price = rawPrice.toDouble();

      final totalAmount = PaymentCalculator.sarToHalalas(price);

      if (totalAmount <= 0) {
        throw StateError('قيمة الحجز غير صالحة.');
      }

      // Prevent silently booking a changed price.

      if (!booking.totalPrice.isFinite || booking.totalPrice != price) {
        throw StateError(
          'تم تحديث سعر الخدمة. '
          'يرجى مراجعة السعر والمحاولة مجددًا.',
        );
      }

      // Read deposit settings from Firestore.
      // Old services default to no deposit.

      final rawEnabled = service['depositEnabled'] ?? false;

      final rawPercentage = service['depositPercentage'] ?? 0;

      if (rawEnabled is! bool || rawPercentage is! int) {
        throw StateError('إعدادات العربون غير صالحة.');
      }

      final depositEnabled = rawEnabled;
      final depositPercentage = rawPercentage;

      if (depositEnabled) {
        if (depositPercentage < 1 || depositPercentage > 99) {
          throw StateError('نسبة العربون غير صالحة.');
        }

        final deposit = PaymentCalculator.calculateDeposit(
          totalAmount,
          depositPercentage,
        );

        if (deposit <= 0 || deposit >= totalAmount) {
          throw StateError('قيمة العربون غير صالحة.');
        }
      } else if (depositPercentage != 0) {
        throw StateError('إعدادات العربون غير متوافقة.');
      }

      if (_auth.currentUser?.uid != currentUserId) {
        throw StateError('تغير الحساب الحالي.');
      }

      final now = DateTime.now();

      // Initialize financial snapshot.

      final newBooking = booking.copyWith(
        id: bookingRef.id,
        customerId: currentUserId,
        status: 'pending',
        totalPrice: price,
        createdAt: now,
        updatedAt: now,

        depositEnabled: depositEnabled,
        depositPercentage: depositPercentage,

        paidAmount: 0,
        remainingAmount: totalAmount,
        paymentStatus: 'unpaid',

        hasFinancialSnapshot: true,
        clearPaymentReference: true,
      );

      final data = newBooking.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();

      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(bookingRef, data);
    });

    // Cloud Functions notifies the vendor.

    return bookingRef.id;
  }

  // =========================================
  // Get Booking By ID
  // =========================================

  Future<BookingModel?> getBookingById(String bookingId) async {
    _requireUid();

    if (!_validId(bookingId)) {
      return null;
    }

    final snapshot = await _bookingsCollection.doc(bookingId).get();

    if (!snapshot.exists || snapshot.data() == null) {
      return null;
    }

    return BookingModel.fromMap(snapshot.data()!, snapshot.id);
  }

  // =========================================
  // Customer Bookings
  // =========================================

  Stream<List<BookingModel>> getCustomerBookings(String customerId) {
    final uid = _requireUid();

    if (customerId != uid) {
      throw StateError('لا يمكنك عرض حجوزات عميل آخر.');
    }

    return _bookingsCollection
        .where('customerId', isEqualTo: customerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // =========================================
  // Vendor Bookings
  // =========================================

  Stream<List<BookingModel>> getVendorBookings(String vendorId) {
    final uid = _requireUid();

    if (vendorId != uid) {
      throw StateError('لا يمكنك عرض حجوزات مزود آخر.');
    }

    return _bookingsCollection
        .where('vendorId', isEqualTo: vendorId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // =========================================
  // Event Bookings
  // =========================================

  Stream<List<BookingModel>> getEventBookings(String eventId) {
    final uid = _requireUid();

    if (!_validId(eventId)) {
      throw ArgumentError('معرف المناسبة غير صالح.');
    }

    return _bookingsCollection
        .where('customerId', isEqualTo: uid)
        .where('eventId', isEqualTo: eventId)
        .snapshots()
        .map((snapshot) {
          final bookings = snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList();

          bookings.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return bookings;
        });
  }

  // =========================================
  // Payable Customer Bookings
  // =========================================

  Stream<List<BookingModel>> getPayableBookings(String customerId) {
    return getCustomerBookings(customerId).map(
      (bookings) =>
          bookings.where((booking) => booking.canMakePayment).toList(),
    );
  }

  // =========================================
  // Update Booking Status
  // =========================================

  Future<void> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    final uid = _requireUid();

    if (!_validId(bookingId)) {
      throw ArgumentError('معرف الحجز غير صالح.');
    }

    // Compatibility with older vendor screens.
    // Accepting a booking no longer confirms it.

    final targetStatus = status == 'confirmed' || status == 'accepted'
        ? 'awaiting_payment'
        : status;

    const allowedStatuses = {'awaiting_payment', 'rejected', 'cancelled'};

    if (!allowedStatuses.contains(targetStatus)) {
      throw ArgumentError('حالة الحجز غير صالحة.');
    }

    final bookingRef = _bookingsCollection.doc(bookingId);

    await _firestore.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(bookingRef);

      if (!snapshot.exists || snapshot.data() == null) {
        throw StateError('الحجز غير موجود.');
      }

      final booking = BookingModel.fromMap(snapshot.data()!, snapshot.id);

      final isCustomer = booking.customerId == uid;

      final isVendor = booking.vendorId == uid;

      if (targetStatus == 'cancelled') {
        if (!isCustomer) {
          throw StateError('لا يمكنك إلغاء هذا الحجز.');
        }

        if (booking.status == 'cancelled') {
          return;
        }

        if (!booking.canCancel) {
          throw StateError(
            'لا يمكن إلغاء هذا الحجز مباشرة. '
            'يرجى التواصل مع الدعم.',
          );
        }
      } else {
        if (!isVendor) {
          throw StateError('لا يمكنك تعديل حالة هذا الحجز.');
        }

        if (booking.status == targetStatus) {
          return;
        }

        if (booking.status != 'pending') {
          throw StateError('تمت معالجة طلب الحجز مسبقًا.');
        }

        if (targetStatus == 'awaiting_payment') {
          if (!booking.hasFinancialSnapshot) {
            throw StateError('هذا حجز قديم غير مهيأ للدفع.');
          }

          if (!booking.isUnpaid) {
            throw StateError('الحالة المالية للحجز غير صالحة.');
          }
        }
      }

      if (_auth.currentUser?.uid != uid) {
        throw StateError('تغير الحساب الحالي.');
      }

      transaction.update(bookingRef, {
        'status': targetStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    // Cloud Functions handles notifications.
  }

  // =========================================
  // Accept Booking
  // =========================================

  Future<void> acceptBooking(String bookingId) async {
    await updateBookingStatus(bookingId: bookingId, status: 'awaiting_payment');
  }

  // =========================================
  // Reject Booking
  // =========================================

  Future<void> rejectBooking(String bookingId) async {
    await updateBookingStatus(bookingId: bookingId, status: 'rejected');
  }

  // =========================================
  // Cancel Booking
  // =========================================

  Future<void> cancelBooking(String bookingId) async {
    await updateBookingStatus(bookingId: bookingId, status: 'cancelled');
  }
}
