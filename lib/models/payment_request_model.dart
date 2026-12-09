class PaymentRequestItemModel {
  final String bookingId;
  final String paymentType;

  const PaymentRequestItemModel({
    required this.bookingId,
    required this.paymentType,
  });

  factory PaymentRequestItemModel.fromMap(Map<String, dynamic> map) {
    return PaymentRequestItemModel(
      bookingId: (map['bookingId'] ?? '').toString(),
      paymentType: (map['paymentType'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {'bookingId': bookingId, 'paymentType': paymentType};
  }

  PaymentRequestItemModel copyWith({String? bookingId, String? paymentType}) {
    return PaymentRequestItemModel(
      bookingId: bookingId ?? this.bookingId,
      paymentType: paymentType ?? this.paymentType,
    );
  }
}

class PaymentRequestModel {
  final String idempotencyKey;
  final List<PaymentRequestItemModel> items;

  const PaymentRequestModel({
    required this.idempotencyKey,
    required this.items,
  });

  factory PaymentRequestModel.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];

    return PaymentRequestModel(
      idempotencyKey: (map['idempotencyKey'] ?? '').toString(),
      items: rawItems is List
          ? rawItems
                .map(
                  (item) => PaymentRequestItemModel.fromMap(
                    Map<String, dynamic>.from(item as Map),
                  ),
                )
                .toList()
          : <PaymentRequestItemModel>[],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'idempotencyKey': idempotencyKey,
      'items': items.map((item) => item.toMap()).toList(),
    };
  }

  PaymentRequestModel copyWith({
    String? idempotencyKey,
    List<PaymentRequestItemModel>? items,
  }) {
    return PaymentRequestModel(
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      items: items ?? this.items,
    );
  }
}
