import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_item_model.dart';

class PaymentModel {
  final String paymentId;
  final String customerId;
  final String? transactionId;
  final String idempotencyKey;
  final String currency;
  final String paymentMode;
  final String status;

  final List<String> bookingIds;
  final List<PaymentItemModel> items;

  final int totalAmount;

  final DateTime createdAt;
  final DateTime updatedAt;

  final bool isTest;

  const PaymentModel({
    required this.paymentId,
    required this.customerId,
    this.transactionId,
    required this.idempotencyKey,
    this.currency = 'SAR',
    required this.paymentMode,
    required this.status,
    required this.bookingIds,
    required this.items,
    required this.totalAmount,
    required this.createdAt,
    required this.updatedAt,
    this.isTest = false,
  });

  static int _parseInt(dynamic value) {
    if (value is int) return value;

    if (value is num && value.isFinite) {
      return value.round();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  factory PaymentModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawItems = map['items'];

    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (item) =>
                    PaymentItemModel.fromMap(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <PaymentItemModel>[];

    final rawBookingIds = map['bookingIds'];

    final bookingIds = rawBookingIds is List
        ? rawBookingIds
              .map((id) => id.toString())
              .where((id) => id.isNotEmpty)
              .toList()
        : <String>[];

    return PaymentModel(
      paymentId: (map['paymentId'] ?? docId ?? '').toString(),

      customerId: (map['customerId'] ?? '').toString(),

      transactionId: map['transactionId']?.toString(),

      idempotencyKey: (map['idempotencyKey'] ?? '').toString(),

      currency: (map['currency'] ?? 'SAR').toString(),

      paymentMode: (map['paymentMode'] ?? 'individual').toString(),

      status: (map['status'] ?? 'pending').toString(),

      bookingIds: bookingIds.isNotEmpty
          ? bookingIds
          : items
                .map((item) => item.bookingId)
                .where((id) => id.isNotEmpty)
                .toSet()
                .toList(),

      items: items,

      totalAmount: _parseInt(map['totalAmount']),

      createdAt: _parseDate(map['createdAt']),

      updatedAt: _parseDate(map['updatedAt']),

      isTest: map['isTest'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'paymentId': paymentId,
      'customerId': customerId,
      'transactionId': transactionId,
      'idempotencyKey': idempotencyKey,
      'currency': currency,
      'paymentMode': paymentMode,
      'status': status,
      'bookingIds': bookingIds,
      'items': items.map((item) => item.toMap()).toList(),
      'totalAmount': totalAmount,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'isTest': isTest,
    };
  }

  PaymentModel copyWith({
    String? paymentId,
    String? customerId,
    String? transactionId,
    bool clearTransactionId = false,
    String? idempotencyKey,
    String? currency,
    String? paymentMode,
    String? status,
    List<String>? bookingIds,
    List<PaymentItemModel>? items,
    int? totalAmount,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isTest,
  }) {
    return PaymentModel(
      paymentId: paymentId ?? this.paymentId,
      customerId: customerId ?? this.customerId,

      transactionId: clearTransactionId
          ? null
          : transactionId ?? this.transactionId,

      idempotencyKey: idempotencyKey ?? this.idempotencyKey,

      currency: currency ?? this.currency,

      paymentMode: paymentMode ?? this.paymentMode,

      status: status ?? this.status,

      bookingIds: bookingIds ?? this.bookingIds,

      items: items ?? this.items,

      totalAmount: totalAmount ?? this.totalAmount,

      createdAt: createdAt ?? this.createdAt,

      updatedAt: updatedAt ?? this.updatedAt,

      isTest: isTest ?? this.isTest,
    );
  }
}
