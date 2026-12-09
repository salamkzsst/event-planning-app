import 'package:flutter_test/flutter_test.dart';

import 'package:event_planner/services/payment_calculator.dart';

void main() {
  group('SAR Conversion', () {
    test('01 - Convert SAR to halalas', () {
      expect(PaymentCalculator.sarToHalalas(1500), 150000);
    });

    test('02 - Convert decimal SAR', () {
      expect(PaymentCalculator.sarToHalalas(99.99), 9999);
    });

    test('03 - Reject negative amount', () {
      expect(
        () => PaymentCalculator.sarToHalalas(-100),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('04 - Reject non-finite amount', () {
      expect(
        () => PaymentCalculator.sarToHalalas(double.nan),
        throwsA(isA<PaymentCalculationException>()),
      );
    });
  });

  group('Deposit Calculation', () {
    test('05 - Calculate 30 percent deposit', () {
      expect(PaymentCalculator.calculateDeposit(500000, 30), 150000);
    });

    test('06 - Calculate 20 percent deposit', () {
      expect(PaymentCalculator.calculateDeposit(150000, 20), 30000);
    });

    test('07 - Round deposit correctly', () {
      expect(PaymentCalculator.calculateDeposit(9999, 30), 3000);
    });

    test('08 - Reject invalid percentage', () {
      expect(
        () => PaymentCalculator.calculateDeposit(500000, 101),
        throwsA(isA<PaymentCalculationException>()),
      );
    });
  });

  group('Remaining Amount', () {
    test('09 - Calculate remaining after deposit', () {
      expect(PaymentCalculator.calculateRemaining(500000, 150000), 350000);
    });

    test('10 - Fully paid booking has zero remaining', () {
      expect(PaymentCalculator.calculateRemaining(500000, 500000), 0);
    });

    test('11 - Reject overpayment', () {
      expect(
        () => PaymentCalculator.calculateRemaining(500000, 600000),
        throwsA(isA<PaymentCalculationException>()),
      );
    });
  });

  group('Individual Payment', () {
    test('12 - Full payment', () {
      expect(
        PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 0,
          paymentType: 'full',
        ),
        500000,
      );
    });

    test('13 - Deposit payment', () {
      expect(
        PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 0,
          paymentType: 'deposit',
          depositEnabled: true,
          depositPercentage: 30,
        ),
        150000,
      );
    });

    test('14 - Remaining payment', () {
      expect(
        PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 150000,
          paymentType: 'remaining',
        ),
        350000,
      );
    });

    test('15 - Reject unsupported deposit', () {
      expect(
        () => PaymentCalculator.calculateAmountDue(
          totalAmount: 80000,
          paidAmount: 0,
          paymentType: 'deposit',
          depositEnabled: false,
        ),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('16 - Reject duplicate deposit', () {
      expect(
        () => PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 150000,
          paymentType: 'deposit',
          depositEnabled: true,
          depositPercentage: 30,
        ),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('17 - Reject payment for fully paid booking', () {
      expect(
        () => PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 500000,
          paymentType: 'full',
        ),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('18 - Reject full payment after deposit', () {
      expect(
        () => PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 150000,
          paymentType: 'full',
        ),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('19 - Reject remaining without previous payment', () {
      expect(
        () => PaymentCalculator.calculateAmountDue(
          totalAmount: 500000,
          paidAmount: 0,
          paymentType: 'remaining',
        ),
        throwsA(isA<PaymentCalculationException>()),
      );
    });
  });

  group('Combined Payment', () {
    test('20 - Combined full payments', () {
      expect(
        PaymentCalculator.calculateCombinedTotal([500000, 150000, 200000]),
        850000,
      );
    });

    test('21 - Combined mixed payment types', () {
      final venue = PaymentCalculator.calculateAmountDue(
        totalAmount: 500000,
        paidAmount: 0,
        paymentType: 'deposit',
        depositEnabled: true,
        depositPercentage: 30,
      );

      final photography = PaymentCalculator.calculateAmountDue(
        totalAmount: 150000,
        paidAmount: 0,
        paymentType: 'full',
      );

      final hospitality = PaymentCalculator.calculateAmountDue(
        totalAmount: 200000,
        paidAmount: 0,
        paymentType: 'deposit',
        depositEnabled: true,
        depositPercentage: 50,
      );

      expect(
        PaymentCalculator.calculateCombinedTotal([
          venue,
          photography,
          hospitality,
        ]),
        400000,
      );
    });

    test('22 - Reject empty combined payment', () {
      expect(
        () => PaymentCalculator.calculateCombinedTotal([]),
        throwsA(isA<PaymentCalculationException>()),
      );
    });

    test('23 - Reject invalid combined amount', () {
      expect(
        () => PaymentCalculator.calculateCombinedTotal([150000, -100]),
        throwsA(isA<PaymentCalculationException>()),
      );
    });
  });

  group('Payment Eligibility', () {
    test('24 - Accepted unpaid booking is eligible', () {
      expect(
        PaymentCalculator.isEligibleForPayment(
          bookingStatus: 'awaiting_payment',
          paymentStatus: 'unpaid',
          paymentType: 'full',
        ),
        isTrue,
      );
    });

    test('25 - Pending booking is not eligible', () {
      expect(
        PaymentCalculator.isEligibleForPayment(
          bookingStatus: 'pending',
          paymentStatus: 'unpaid',
          paymentType: 'full',
        ),
        isFalse,
      );
    });

    test('26 - Confirmed booking can pay remaining', () {
      expect(
        PaymentCalculator.isEligibleForPayment(
          bookingStatus: 'confirmed',
          paymentStatus: 'partially_paid',
          paymentType: 'remaining',
        ),
        isTrue,
      );
    });

    test('27 - Cancelled booking is not eligible', () {
      expect(
        PaymentCalculator.isEligibleForPayment(
          bookingStatus: 'cancelled',
          paymentStatus: 'unpaid',
          paymentType: 'deposit',
        ),
        isFalse,
      );
    });

    test('28 - Fully paid booking is not eligible', () {
      expect(
        PaymentCalculator.isEligibleForPayment(
          bookingStatus: 'confirmed',
          paymentStatus: 'paid',
          paymentType: 'remaining',
        ),
        isFalse,
      );
    });
  });

  group('Payment Status', () {
    test('29 - Unpaid status', () {
      expect(
        PaymentCalculator.getPaymentStatus(totalAmount: 500000, paidAmount: 0),
        'unpaid',
      );
    });

    test('30 - Partially paid status', () {
      expect(
        PaymentCalculator.getPaymentStatus(
          totalAmount: 500000,
          paidAmount: 150000,
        ),
        'partially_paid',
      );
    });

    test('31 - Fully paid status', () {
      expect(
        PaymentCalculator.getPaymentStatus(
          totalAmount: 500000,
          paidAmount: 500000,
        ),
        'paid',
      );
    });
  });
}
