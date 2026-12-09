import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:event_planner/models/booking_model.dart';

void main() {
  final date = DateTime.utc(2026, 12, 1);

  final baseMap = <String, dynamic>{
    'customerId': 'customer-001',
    'vendorId': 'vendor-001',
    'serviceId': 'service-001',
    'eventId': 'event-001',
    'bookingDate': Timestamp.fromDate(date),
    'createdAt': Timestamp.fromDate(date),
    'updatedAt': Timestamp.fromDate(date),
    'status': 'awaiting_payment',
    'notes': '',
    'totalPrice': 5000.0,
    'depositEnabled': true,
    'depositPercentage': 30,
    'paidAmount': 0,
    'remainingAmount': 500000,
    'paymentStatus': 'unpaid',
  };

  BookingModel booking([Map<String, dynamic> changes = const {}]) {
    return BookingModel.fromMap({...baseMap, ...changes}, 'booking-001');
  }

  BookingModel partialBooking() {
    return booking({
      'status': 'confirmed',
      'paidAmount': 150000,
      'remainingAmount': 350000,
      'paymentStatus': 'partially_paid',
      'lastPaymentId': 'payment-001',
      'paymentUpdatedAt': Timestamp.fromDate(date),
    });
  }

  BookingModel paidBooking() {
    return booking({
      'status': 'confirmed',
      'paidAmount': 500000,
      'remainingAmount': 0,
      'paymentStatus': 'paid',
    });
  }

  group('Financial Calculations', () {
    test('01 - Convert booking price to halalas', () {
      expect(booking().totalAmount, 500000);
    });

    test('02 - Calculate 30 percent deposit', () {
      expect(booking().depositAmount, 150000);
    });

    test('03 - Convert paid amount to SAR', () {
      expect(partialBooking().paidAmountInSAR, 1500);
    });

    test('04 - Convert remaining amount to SAR', () {
      expect(partialBooking().remainingAmountInSAR, 3500);
    });

    test('05 - Disabled deposit returns zero', () {
      final model = booking({'depositEnabled': false, 'depositPercentage': 0});

      expect(model.depositAmount, 0);
    });
  });

  group('Financial Snapshot Validation', () {
    test('06 - Accept valid unpaid snapshot', () {
      expect(booking().hasFinancialSnapshot, isTrue);
      expect(booking().isUnpaid, isTrue);
    });

    test('07 - Accept valid partial snapshot', () {
      expect(partialBooking().hasFinancialSnapshot, isTrue);

      expect(partialBooking().isPartiallyPaid, isTrue);
    });

    test('08 - Accept valid fully paid snapshot', () {
      expect(paidBooking().hasFinancialSnapshot, isTrue);
      expect(paidBooking().isFullyPaid, isTrue);
    });

    test('09 - Reject inconsistent remaining amount', () {
      final model = booking({'remainingAmount': 100000});

      expect(model.hasFinancialSnapshot, isFalse);
      expect(model.canMakePayment, isFalse);
    });

    test('10 - Reject negative paid amount', () {
      final model = booking({'paidAmount': -100, 'remainingAmount': 500100});

      expect(model.hasFinancialSnapshot, isFalse);
    });

    test('11 - Reject overpayment', () {
      final model = booking({
        'paidAmount': 600000,
        'remainingAmount': -100000,
        'paymentStatus': 'paid',
      });

      expect(model.hasFinancialSnapshot, isFalse);
    });

    test('12 - Reject inconsistent payment status', () {
      final model = booking({'paymentStatus': 'paid'});

      expect(model.hasFinancialSnapshot, isFalse);
    });

    test('13 - Reject invalid deposit percentage', () {
      final model = booking({'depositPercentage': 100});

      expect(model.hasFinancialSnapshot, isFalse);
    });

    test('14 - Reject disabled deposit with percentage', () {
      final model = booking({'depositEnabled': false, 'depositPercentage': 30});

      expect(model.hasFinancialSnapshot, isFalse);
    });

    test('15 - Reject missing financial field', () {
      final map = {...baseMap};
      map.remove('remainingAmount');

      final model = BookingModel.fromMap(map, 'booking-001');

      expect(model.hasFinancialSnapshot, isFalse);
      expect(model.canMakePayment, isFalse);
    });

    test('16 - Reject zero-price financial snapshot', () {
      final model = booking({'totalPrice': 0.0, 'remainingAmount': 0});

      expect(model.hasFinancialSnapshot, isFalse);
    });
  });

  group('Booking Payment Eligibility', () {
    test('17 - Awaiting payment allows full payment', () {
      expect(booking().canPayFull, isTrue);
    });

    test('18 - Awaiting payment allows deposit', () {
      expect(booking().canPayDeposit, isTrue);
    });

    test('19 - Pending booking cannot be paid', () {
      final model = booking({'status': 'pending'});

      expect(model.canMakePayment, isFalse);
    });

    test('20 - Rejected booking cannot be paid', () {
      final model = booking({'status': 'rejected'});

      expect(model.canMakePayment, isFalse);
    });

    test('21 - Cancelled booking cannot be paid', () {
      final model = booking({'status': 'cancelled'});

      expect(model.canMakePayment, isFalse);
    });

    test('22 - Disabled deposit allows full payment only', () {
      final model = booking({'depositEnabled': false, 'depositPercentage': 0});

      expect(model.canPayDeposit, isFalse);
      expect(model.canPayFull, isTrue);
    });

    test('23 - Partial booking allows remaining payment', () {
      expect(partialBooking().canPayRemaining, isTrue);
    });

    test('24 - Reject duplicate deposit', () {
      expect(partialBooking().canPayDeposit, isFalse);
    });

    test('25 - Reject full payment after deposit', () {
      expect(partialBooking().canPayFull, isFalse);
    });

    test('26 - Reject remaining payment before deposit', () {
      expect(booking().canPayRemaining, isFalse);
    });

    test('27 - Fully paid booking cannot be paid again', () {
      expect(paidBooking().canMakePayment, isFalse);
    });

    test('28 - Reject deposit rounded to zero', () {
      final model = booking({
        'totalPrice': 0.01,
        'remainingAmount': 1,
        'depositPercentage': 1,
      });

      expect(model.canPayDeposit, isFalse);
      expect(model.canPayFull, isTrue);
    });
  });

  group('Booking Cancellation', () {
    test('29 - Allow unpaid pending cancellation', () {
      final model = booking({'status': 'pending'});

      expect(model.canCancel, isTrue);
    });

    test('30 - Allow unpaid accepted cancellation', () {
      expect(booking().canCancel, isTrue);
    });

    test('31 - Block cancellation after deposit', () {
      expect(partialBooking().canCancel, isFalse);
    });

    test('32 - Block cancellation after full payment', () {
      expect(paidBooking().canCancel, isFalse);
    });

    test('33 - Block repeated cancellation', () {
      final model = booking({'status': 'cancelled'});

      expect(model.canCancel, isFalse);
    });
  });

  group('Legacy Booking Compatibility', () {
    Map<String, dynamic> legacyMap(String status) {
      final map = {...baseMap};

      for (final key in [
        'depositEnabled',
        'depositPercentage',
        'paidAmount',
        'remainingAmount',
        'paymentStatus',
      ]) {
        map.remove(key);
      }

      map['status'] = status;

      return map;
    }

    test('34 - Read legacy booking without payment fields', () {
      final model = BookingModel.fromMap(legacyMap('pending'), 'legacy-001');

      expect(model.hasFinancialSnapshot, isFalse);
      expect(model.totalPrice, 5000.0);
      expect(model.canMakePayment, isFalse);
    });

    test('35 - Allow legacy pending cancellation', () {
      final model = BookingModel.fromMap(legacyMap('pending'), 'legacy-001');

      expect(model.canCancel, isTrue);
    });

    test('36 - Block legacy confirmed payment', () {
      final model = BookingModel.fromMap(legacyMap('confirmed'), 'legacy-002');

      expect(model.canMakePayment, isFalse);
      expect(model.canCancel, isFalse);
    });
  });

  group('Serialization and Copying', () {
    test('37 - Preserve financial fields in Firestore map', () {
      final map = partialBooking().toMap();

      expect(map['paidAmount'], 150000);
      expect(map['remainingAmount'], 350000);
      expect(map['paymentStatus'], 'partially_paid');
      expect(map['lastPaymentId'], 'payment-001');
      expect(map['depositPercentage'], 30);
    });

    test('38 - Complete booking round trip', () {
      final original = partialBooking();

      final restored = BookingModel.fromMap(original.toMap(), original.id);

      expect(restored.hasFinancialSnapshot, isTrue);
      expect(restored.toMap(), original.toMap());
    });

    test('39 - Copy financial state without mutating original', () {
      final original = booking();

      final updated = original.copyWith(
        status: 'confirmed',
        paidAmount: 150000,
        remainingAmount: 350000,
        paymentStatus: 'partially_paid',
      );

      expect(updated.canPayRemaining, isTrue);
      expect(original.isUnpaid, isTrue);
      expect(original.paidAmount, 0);
    });

    test('40 - Clear payment reference', () {
      final updated = partialBooking().copyWith(clearPaymentReference: true);

      expect(updated.lastPaymentId, isNull);
      expect(updated.paymentUpdatedAt, isNull);
    });
  });
}
