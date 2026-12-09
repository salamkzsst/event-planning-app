import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:event_planner/models/payment_item_model.dart';
import 'package:event_planner/models/payment_request_model.dart';
import 'package:event_planner/models/payment_model.dart';

void main() {
  final date = DateTime.utc(2026, 12, 1);

  const item = PaymentItemModel(
    bookingId: 'booking-001',
    vendorId: 'vendor-001',
    serviceId: 'service-001',
    paymentType: 'deposit',
    totalAmount: 500000,
    previousPaidAmount: 0,
    amount: 150000,
    remainingAmount: 350000,
  );

  const requestItem = PaymentRequestItemModel(
    bookingId: 'booking-001',
    paymentType: 'deposit',
  );

  const request = PaymentRequestModel(
    idempotencyKey: 'REQ-test-001',
    items: [requestItem],
  );

  final payment = PaymentModel(
    paymentId: 'payment-001',
    customerId: 'customer-001',
    transactionId: 'TEST-payment-001',
    idempotencyKey: 'REQ-test-001',
    currency: 'SAR',
    paymentMode: 'individual',
    status: 'succeeded',
    bookingIds: ['booking-001'],
    items: [item],
    totalAmount: 150000,
    createdAt: date,
    updatedAt: date,
    isTest: true,
  );

  group('PaymentItemModel', () {
    test('01 - Serialize payment item', () {
      final map = item.toMap();

      expect(map['bookingId'], 'booking-001');
      expect(map['vendorId'], 'vendor-001');
      expect(map['serviceId'], 'service-001');
      expect(map['paymentType'], 'deposit');
    });

    test('02 - Preserve financial amounts', () {
      final map = item.toMap();

      expect(map['totalAmount'], 500000);
      expect(map['previousPaidAmount'], 0);
      expect(map['amount'], 150000);
      expect(map['remainingAmount'], 350000);
    });

    test('03 - Deserialize payment item', () {
      final restored = PaymentItemModel.fromMap(item.toMap());

      expect(restored.toMap(), item.toMap());
    });

    test('04 - Parse numeric strings', () {
      final restored = PaymentItemModel.fromMap({
        ...item.toMap(),
        'amount': '150000',
        'remainingAmount': '350000',
      });

      expect(restored.amount, 150000);
      expect(restored.remainingAmount, 350000);
    });

    test('05 - Copy item without changing original', () {
      final updated = item.copyWith(
        paymentType: 'remaining',
        previousPaidAmount: 150000,
        amount: 350000,
        remainingAmount: 0,
      );

      expect(updated.paymentType, 'remaining');
      expect(updated.amount, 350000);
      expect(updated.remainingAmount, 0);
      expect(item.amount, 150000);
      expect(item.paymentType, 'deposit');
    });

    test('06 - Preserve financial consistency', () {
      expect(
        item.previousPaidAmount + item.amount + item.remainingAmount,
        item.totalAmount,
      );
    });
  });

  group('PaymentRequestItemModel', () {
    test('07 - Serialize request item', () {
      expect(requestItem.toMap(), {
        'bookingId': 'booking-001',
        'paymentType': 'deposit',
      });
    });

    test('08 - Deserialize request item', () {
      final restored = PaymentRequestItemModel.fromMap(requestItem.toMap());

      expect(restored.bookingId, 'booking-001');
      expect(restored.paymentType, 'deposit');
    });

    test('09 - Copy request item', () {
      final updated = requestItem.copyWith(paymentType: 'full');

      expect(updated.paymentType, 'full');
      expect(updated.bookingId, requestItem.bookingId);
      expect(requestItem.paymentType, 'deposit');
    });
  });

  group('PaymentRequestModel', () {
    test('10 - Serialize individual payment request', () {
      final map = request.toMap();

      expect(map['idempotencyKey'], 'REQ-test-001');
      expect(map['items'], hasLength(1));
    });

    test('11 - Deserialize payment request', () {
      final restored = PaymentRequestModel.fromMap(request.toMap());

      expect(restored.toMap(), request.toMap());
    });

    test('12 - Serialize combined payment request', () {
      final combined = request.copyWith(
        items: [
          requestItem,
          const PaymentRequestItemModel(
            bookingId: 'booking-002',
            paymentType: 'full',
          ),
          const PaymentRequestItemModel(
            bookingId: 'booking-003',
            paymentType: 'remaining',
          ),
        ],
      );

      final restored = PaymentRequestModel.fromMap(combined.toMap());

      expect(restored.items, hasLength(3));
      expect(restored.items[0].paymentType, 'deposit');
      expect(restored.items[1].paymentType, 'full');
      expect(restored.items[2].paymentType, 'remaining');
    });

    test('13 - Preserve idempotency key', () {
      final restored = PaymentRequestModel.fromMap(request.toMap());

      expect(restored.idempotencyKey, request.idempotencyKey);
    });

    test('14 - Request contains no client-side amounts', () {
      final map = request.toMap();
      final items = map['items'] as List;

      expect(map.containsKey('totalAmount'), isFalse);
      expect(items.first.containsKey('amount'), isFalse);
      expect(items.first.containsKey('vendorId'), isFalse);
      expect(items.first.containsKey('customerId'), isFalse);
    });

    test('15 - Handle missing request items', () {
      final restored = PaymentRequestModel.fromMap({
        'idempotencyKey': 'REQ-empty',
      });

      expect(restored.items, isEmpty);
    });
  });

  group('PaymentModel', () {
    test('16 - Serialize payment identity', () {
      final map = payment.toMap();

      expect(map['paymentId'], 'payment-001');
      expect(map['customerId'], 'customer-001');
      expect(map['transactionId'], 'TEST-payment-001');
    });

    test('17 - Preserve payment status and mode', () {
      final map = payment.toMap();

      expect(map['paymentMode'], 'individual');
      expect(map['status'], 'succeeded');
      expect(map['currency'], 'SAR');
      expect(map['isTest'], isTrue);
    });

    test('18 - Serialize Firestore timestamps', () {
      final map = payment.toMap();

      expect(map['createdAt'], isA<Timestamp>());
      expect(map['updatedAt'], isA<Timestamp>());
    });

    test('19 - Deserialize Firestore timestamps', () {
      final restored = PaymentModel.fromMap(payment.toMap());

      expect(
        restored.createdAt.millisecondsSinceEpoch,
        date.millisecondsSinceEpoch,
      );

      expect(
        restored.updatedAt.millisecondsSinceEpoch,
        date.millisecondsSinceEpoch,
      );
    });

    test('20 - Complete payment round trip', () {
      final restored = PaymentModel.fromMap(payment.toMap());

      expect(restored.toMap(), payment.toMap());
    });

    test('21 - Preserve nested payment items', () {
      final restored = PaymentModel.fromMap(payment.toMap());

      expect(restored.items, hasLength(1));
      expect(restored.items.first.toMap(), item.toMap());
      expect(restored.totalAmount, 150000);
    });

    test('22 - Use Firestore document ID as fallback', () {
      final map = payment.toMap();
      map.remove('paymentId');

      final restored = PaymentModel.fromMap(
        map,
        docId: 'firestore-payment-001',
      );

      expect(restored.paymentId, 'firestore-payment-001');
    });

    test('23 - Derive booking IDs from items', () {
      final map = payment.toMap();
      map.remove('bookingIds');

      final restored = PaymentModel.fromMap(map);

      expect(restored.bookingIds, ['booking-001']);
    });

    test('24 - Preserve combined payment details', () {
      const secondItem = PaymentItemModel(
        bookingId: 'booking-002',
        vendorId: 'vendor-002',
        serviceId: 'service-002',
        paymentType: 'full',
        totalAmount: 150000,
        previousPaidAmount: 0,
        amount: 150000,
        remainingAmount: 0,
      );

      final map = payment.toMap();

      map['paymentMode'] = 'combined';
      map['bookingIds'] = ['booking-001', 'booking-002'];
      map['items'] = [item.toMap(), secondItem.toMap()];
      map['totalAmount'] = 300000;

      final restored = PaymentModel.fromMap(map);

      expect(restored.paymentMode, 'combined');
      expect(restored.items, hasLength(2));
      expect(restored.bookingIds, hasLength(2));
      expect(restored.totalAmount, 300000);

      expect(
        restored.items.fold<int>(
          0,
          (accumulator, entry) => accumulator + entry.amount,
        ),
        restored.totalAmount,
      );
    });

    test('25 - Preserve test payment flag', () {
      final restored = PaymentModel.fromMap(payment.toMap());

      expect(restored.isTest, isTrue);
      expect(restored.transactionId, startsWith('TEST-'));
    });
  });
}
