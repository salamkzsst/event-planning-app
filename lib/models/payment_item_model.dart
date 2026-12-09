class PaymentItemModel {
  final String bookingId;
  final String vendorId;
  final String serviceId;
  final String paymentType;

  final int totalAmount;
  final int previousPaidAmount;
  final int amount;
  final int remainingAmount;

  const PaymentItemModel({
    required this.bookingId,
    required this.vendorId,
    required this.serviceId,
    required this.paymentType,
    required this.totalAmount,
    required this.previousPaidAmount,
    required this.amount,
    required this.remainingAmount,
  });

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  factory PaymentItemModel.fromMap(Map<String, dynamic> map) {
    return PaymentItemModel(
      bookingId: (map['bookingId'] ?? '').toString(),
      vendorId: (map['vendorId'] ?? '').toString(),
      serviceId: (map['serviceId'] ?? '').toString(),
      paymentType: (map['paymentType'] ?? 'full').toString(),
      totalAmount: _parseInt(map['totalAmount']),
      previousPaidAmount: _parseInt(map['previousPaidAmount']),
      amount: _parseInt(map['amount']),
      remainingAmount: _parseInt(map['remainingAmount']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bookingId': bookingId,
      'vendorId': vendorId,
      'serviceId': serviceId,
      'paymentType': paymentType,
      'totalAmount': totalAmount,
      'previousPaidAmount': previousPaidAmount,
      'amount': amount,
      'remainingAmount': remainingAmount,
    };
  }

  PaymentItemModel copyWith({
    String? bookingId,
    String? vendorId,
    String? serviceId,
    String? paymentType,
    int? totalAmount,
    int? previousPaidAmount,
    int? amount,
    int? remainingAmount,
  }) {
    return PaymentItemModel(
      bookingId: bookingId ?? this.bookingId,
      vendorId: vendorId ?? this.vendorId,
      serviceId: serviceId ?? this.serviceId,
      paymentType: paymentType ?? this.paymentType,
      totalAmount: totalAmount ?? this.totalAmount,
      previousPaidAmount: previousPaidAmount ?? this.previousPaidAmount,
      amount: amount ?? this.amount,
      remainingAmount: remainingAmount ?? this.remainingAmount,
    );
  }
}
