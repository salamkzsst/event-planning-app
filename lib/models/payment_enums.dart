enum PaymentMode { individual, combined }

enum PaymentType { deposit, full, remaining }

enum PaymentStatus { unpaid, partiallyPaid, paid }

enum TransactionStatus { pending, succeeded, failed }

// Payment Mode Storage

extension PaymentModeStorage on PaymentMode {
  String get storageValue => name;
}

// Payment Type Storage

extension PaymentTypeStorage on PaymentType {
  String get storageValue => name;
}

// Payment Status Storage

extension PaymentStatusStorage on PaymentStatus {
  String get storageValue {
    switch (this) {
      case PaymentStatus.unpaid:
        return 'unpaid';

      case PaymentStatus.partiallyPaid:
        return 'partially_paid';

      case PaymentStatus.paid:
        return 'paid';
    }
  }
}

// Transaction Status Storage

extension TransactionStatusStorage on TransactionStatus {
  String get storageValue => name;
}

// Convert Stored Payment Mode

PaymentMode paymentModeFromStorage(Object? value) {
  switch (value?.toString()) {
    case 'combined':
      return PaymentMode.combined;

    case 'individual':
    default:
      return PaymentMode.individual;
  }
}

// Convert Stored Payment Type

PaymentType paymentTypeFromStorage(Object? value) {
  switch (value?.toString()) {
    case 'full':
      return PaymentType.full;

    case 'remaining':
      return PaymentType.remaining;

    case 'deposit':
    default:
      return PaymentType.deposit;
  }
}

// Convert Stored Payment Status

PaymentStatus paymentStatusFromStorage(Object? value) {
  switch (value?.toString()) {
    case 'partially_paid':
    case 'partiallyPaid':
      return PaymentStatus.partiallyPaid;

    case 'paid':
      return PaymentStatus.paid;

    case 'unpaid':
    default:
      return PaymentStatus.unpaid;
  }
}

// Convert Stored Transaction Status

TransactionStatus transactionStatusFromStorage(Object? value) {
  switch (value?.toString()) {
    case 'succeeded':
      return TransactionStatus.succeeded;

    case 'failed':
      return TransactionStatus.failed;

    case 'pending':
    default:
      return TransactionStatus.pending;
  }
}
