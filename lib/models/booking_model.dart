import 'package:cloud_firestore/cloud_firestore.dart';

class BookingModel {
  final String id;
  final String customerId;
  final String vendorId;
  final String serviceId;
  final String eventId;

  final DateTime bookingDate;

  final String status;
  final String notes;

  // Original price in SAR.
  final double totalPrice;

  final DateTime createdAt;
  final DateTime updatedAt;

  // =========================================
  // Payment fields
  // =========================================

  final bool depositEnabled;
  final int depositPercentage;

  // All payment amounts are in halalas.
  final int paidAmount;
  final int remainingAmount;

  final String paymentStatus;
  final String? lastPaymentId;
  final DateTime? paymentUpdatedAt;

  // Compatibility with older bookings.
  final bool hasFinancialSnapshot;

  const BookingModel({
    required this.id,
    required this.customerId,
    required this.vendorId,
    required this.serviceId,
    required this.eventId,
    required this.bookingDate,
    this.status = 'pending',
    this.notes = '',
    required this.totalPrice,
    required this.createdAt,
    required this.updatedAt,
    this.depositEnabled = false,
    this.depositPercentage = 0,
    this.paidAmount = 0,
    this.remainingAmount = 0,
    this.paymentStatus = 'unpaid',
    this.lastPaymentId,
    this.paymentUpdatedAt,
    this.hasFinancialSnapshot = false,
  });

  // =========================================
  // Financial getters
  // =========================================

  int get totalAmount {
    if (!totalPrice.isFinite || totalPrice < 0) {
      return 0;
    }

    return (totalPrice * 100).round();
  }

  double get paidAmountInSAR => paidAmount / 100;

  double get remainingAmountInSAR => remainingAmount / 100;

  bool get isFullyPaid =>
      hasFinancialSnapshot &&
      paymentStatus == 'paid' &&
      remainingAmount == 0 &&
      paidAmount == totalAmount &&
      totalAmount > 0;

  bool get isPartiallyPaid =>
      hasFinancialSnapshot && paymentStatus == 'partially_paid';

  bool get isUnpaid =>
      hasFinancialSnapshot && paymentStatus == 'unpaid' && paidAmount == 0;

  bool get canPayFull =>
      hasFinancialSnapshot &&
      status == 'awaiting_payment' &&
      isUnpaid &&
      remainingAmount > 0;

  bool get canPayDeposit =>
      canPayFull &&
      depositEnabled &&
      depositPercentage >= 1 &&
      depositPercentage <= 99 &&
      depositAmount > 0 &&
      depositAmount < remainingAmount;

  bool get canPayRemaining =>
      hasFinancialSnapshot &&
      status == 'confirmed' &&
      isPartiallyPaid &&
      paidAmount > 0 &&
      remainingAmount > 0;

  bool get canMakePayment => canPayFull || canPayDeposit || canPayRemaining;

  bool get canCancel {
    if (!hasFinancialSnapshot) {
      return status == 'pending';
    }

    return isUnpaid && (status == 'pending' || status == 'awaiting_payment');
  }

  int get depositAmount {
    if (!depositEnabled || depositPercentage < 1 || depositPercentage > 99) {
      return 0;
    }

    return (totalAmount * depositPercentage + 50) ~/ 100;
  }

  // =========================================
  // Convert model to Firestore map
  // =========================================

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'vendorId': vendorId,
      'serviceId': serviceId,
      'eventId': eventId,
      'bookingDate': Timestamp.fromDate(bookingDate),
      'status': status,
      'notes': notes,
      'totalPrice': totalPrice,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),

      if (hasFinancialSnapshot) ...{
        'depositEnabled': depositEnabled,
        'depositPercentage': depositPercentage,
        'paidAmount': paidAmount,
        'remainingAmount': remainingAmount,
        'paymentStatus': paymentStatus,
      },

      if (lastPaymentId != null) 'lastPaymentId': lastPaymentId,

      if (paymentUpdatedAt != null)
        'paymentUpdatedAt': Timestamp.fromDate(paymentUpdatedAt!),
    };
  }

  // =========================================
  // Read Firestore data
  // =========================================

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  static int _readInt(dynamic value) {
    if (value is int) {
      return value;
    }

    return 0;
  }

  factory BookingModel.fromMap(Map<String, dynamic> map, String id) {
    final rawPrice = map['totalPrice'];

    final price = rawPrice is num && rawPrice.isFinite
        ? rawPrice.toDouble()
        : 0.0;

    final total = price > 0 ? (price * 100).round() : 0;

    final rawPaid = map['paidAmount'];
    final rawRemaining = map['remainingAmount'];
    final rawStatus = map['paymentStatus'];
    final rawEnabled = map['depositEnabled'];
    final rawPercentage = map['depositPercentage'];

    final hasSnapshot =
        rawEnabled is bool &&
        rawPercentage is int &&
        rawPaid is int &&
        rawRemaining is int &&
        rawStatus is String &&
        total > 0 &&
        rawPaid >= 0 &&
        rawPaid <= total &&
        rawRemaining == total - rawPaid &&
        ((rawEnabled && rawPercentage >= 1 && rawPercentage <= 99) ||
            (!rawEnabled && rawPercentage == 0)) &&
        rawStatus ==
            (rawRemaining == 0
                ? 'paid'
                : rawPaid == 0
                ? 'unpaid'
                : 'partially_paid');

    final fallbackDate = DateTime.fromMillisecondsSinceEpoch(0);

    return BookingModel(
      id: id,

      customerId: map['customerId']?.toString() ?? '',

      vendorId: map['vendorId']?.toString() ?? '',

      serviceId: map['serviceId']?.toString() ?? '',

      eventId: map['eventId']?.toString() ?? '',

      bookingDate: _readDate(map['bookingDate']) ?? fallbackDate,

      status: map['status']?.toString() ?? 'pending',

      notes: map['notes']?.toString() ?? '',

      totalPrice: price,

      createdAt: _readDate(map['createdAt']) ?? fallbackDate,

      updatedAt: _readDate(map['updatedAt']) ?? fallbackDate,

      depositEnabled: map['depositEnabled'] == true,

      depositPercentage: _readInt(map['depositPercentage']),

      paidAmount: _readInt(map['paidAmount']),

      remainingAmount: _readInt(map['remainingAmount']),

      paymentStatus: map['paymentStatus']?.toString() ?? 'unpaid',

      lastPaymentId: map['lastPaymentId']?.toString(),

      paymentUpdatedAt: _readDate(map['paymentUpdatedAt']),

      hasFinancialSnapshot: hasSnapshot,
    );
  }

  // =========================================
  // Copy model
  // =========================================

  BookingModel copyWith({
    String? id,
    String? customerId,
    String? vendorId,
    String? serviceId,
    String? eventId,
    DateTime? bookingDate,
    String? status,
    String? notes,
    double? totalPrice,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? depositEnabled,
    int? depositPercentage,
    int? paidAmount,
    int? remainingAmount,
    String? paymentStatus,
    String? lastPaymentId,
    DateTime? paymentUpdatedAt,
    bool? hasFinancialSnapshot,
    bool clearPaymentReference = false,
  }) {
    return BookingModel(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      vendorId: vendorId ?? this.vendorId,
      serviceId: serviceId ?? this.serviceId,
      eventId: eventId ?? this.eventId,
      bookingDate: bookingDate ?? this.bookingDate,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      totalPrice: totalPrice ?? this.totalPrice,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,

      depositEnabled: depositEnabled ?? this.depositEnabled,

      depositPercentage: depositPercentage ?? this.depositPercentage,

      paidAmount: paidAmount ?? this.paidAmount,

      remainingAmount: remainingAmount ?? this.remainingAmount,

      paymentStatus: paymentStatus ?? this.paymentStatus,

      lastPaymentId: clearPaymentReference
          ? null
          : lastPaymentId ?? this.lastPaymentId,

      paymentUpdatedAt: clearPaymentReference
          ? null
          : paymentUpdatedAt ?? this.paymentUpdatedAt,

      hasFinancialSnapshot: hasFinancialSnapshot ?? this.hasFinancialSnapshot,
    );
  }
}
