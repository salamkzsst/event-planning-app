class PaymentCalculationException implements Exception {
  final String code;
  final String message;

  const PaymentCalculationException(this.code, this.message);

  @override
  String toString() => 'PaymentCalculationException($code): $message';
}

class PaymentCalculator {
  PaymentCalculator._();

  // Payment types
  static const String typeDeposit = 'deposit';
  static const String typeFull = 'full';
  static const String typeRemaining = 'remaining';

  // Payment statuses
  static const String statusUnpaid = 'unpaid';
  static const String statusPartiallyPaid = 'partially_paid';
  static const String statusPaid = 'paid';

  // Booking statuses
  static const String bookingAwaitingPayment = 'awaiting_payment';

  static const String bookingConfirmed = 'confirmed';

  // Convert SAR to halalas
  static int sarToHalalas(num sar) {
    if (!sar.isFinite || sar < 0) {
      throw const PaymentCalculationException(
        'invalid_total',
        'SAR amount must be finite and non-negative.',
      );
    }

    return (sar * 100).round();
  }

  // Calculate deposit
  static int calculateDeposit(int totalAmount, int depositPercentage) {
    if (totalAmount < 0) {
      throw const PaymentCalculationException(
        'invalid_total',
        'totalAmount must not be negative.',
      );
    }

    if (depositPercentage < 0 || depositPercentage > 100) {
      throw const PaymentCalculationException(
        'invalid_percentage',
        'depositPercentage must be between 0 and 100.',
      );
    }

    return (totalAmount * depositPercentage + 50) ~/ 100;
  }

  // Calculate remaining amount
  static int calculateRemaining(int totalAmount, int paidAmount) {
    if (totalAmount < 0) {
      throw const PaymentCalculationException(
        'invalid_total',
        'totalAmount must not be negative.',
      );
    }

    if (paidAmount < 0) {
      throw const PaymentCalculationException(
        'invalid_paid_amount',
        'paidAmount must not be negative.',
      );
    }

    if (paidAmount > totalAmount) {
      throw const PaymentCalculationException(
        'overpaid',
        'paidAmount must not exceed totalAmount.',
      );
    }

    return totalAmount - paidAmount;
  }

  // Calculate the amount due for one booking
  static int calculateAmountDue({
    required int totalAmount,
    required int paidAmount,
    required String paymentType,
    bool depositEnabled = false,
    int depositPercentage = 0,
  }) {
    final remaining = calculateRemaining(totalAmount, paidAmount);

    if (remaining <= 0) {
      throw const PaymentCalculationException(
        'already_paid',
        'This booking has already been paid.',
      );
    }

    switch (paymentType) {
      case typeFull:
        if (paidAmount != 0) {
          throw const PaymentCalculationException(
            'invalid_payment_type',
            'Use remaining after a partial payment.',
          );
        }

        return remaining;

      case typeDeposit:
        if (!depositEnabled) {
          throw const PaymentCalculationException(
            'deposit_not_supported',
            'This service does not support deposits.',
          );
        }

        if (paidAmount != 0) {
          throw const PaymentCalculationException(
            'deposit_already_paid',
            'A deposit cannot be paid twice.',
          );
        }

        if (depositPercentage <= 0 || depositPercentage >= 100) {
          throw const PaymentCalculationException(
            'invalid_percentage',
            'Deposit percentage must be between 1 and 99.',
          );
        }

        final deposit = calculateDeposit(totalAmount, depositPercentage);

        if (deposit <= 0 || deposit >= remaining) {
          throw const PaymentCalculationException(
            'invalid_deposit',
            'Deposit must be positive and less than the total.',
          );
        }

        return deposit;

      case typeRemaining:
        if (paidAmount <= 0) {
          throw const PaymentCalculationException(
            'no_previous_payment',
            'No previous payment exists.',
          );
        }

        return remaining;

      default:
        throw const PaymentCalculationException(
          'invalid_payment_type',
          'Unknown payment type.',
        );
    }
  }

  // Calculate combined payment total
  static int calculateCombinedTotal(Iterable<int> amounts) {
    int total = 0;
    bool hasItems = false;

    for (final amount in amounts) {
      hasItems = true;

      if (amount <= 0) {
        throw const PaymentCalculationException(
          'invalid_amount',
          'Each payment amount must be positive.',
        );
      }

      total += amount;
    }

    if (!hasItems) {
      throw const PaymentCalculationException(
        'empty_items',
        'Select at least one booking.',
      );
    }

    return total;
  }

  // Check booking eligibility
  static bool isEligibleForPayment({
    required String bookingStatus,
    required String paymentStatus,
    required String paymentType,
  }) {
    switch (paymentType) {
      case typeDeposit:
      case typeFull:
        return bookingStatus == bookingAwaitingPayment &&
            paymentStatus == statusUnpaid;

      case typeRemaining:
        return bookingStatus == bookingConfirmed &&
            paymentStatus == statusPartiallyPaid;

      default:
        return false;
    }
  }

  // Determine payment status
  static String getPaymentStatus({
    required int totalAmount,
    required int paidAmount,
  }) {
    final remaining = calculateRemaining(totalAmount, paidAmount);

    if (remaining == 0) {
      return statusPaid;
    }

    if (paidAmount == 0) {
      return statusUnpaid;
    }

    return statusPartiallyPaid;
  }
}
