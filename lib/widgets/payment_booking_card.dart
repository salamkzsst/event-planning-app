import 'package:flutter/material.dart';

import '../services/payment_calculator.dart';
import '../theme/app_colors.dart';

// ==========================================
// Payment theme
// ==========================================

const paymentBg = AppColors.background;
const paymentPeach = AppColors.primary;
const paymentSoft = AppColors.secondary;
const paymentRose = AppColors.muted;
const paymentInk = AppColors.textPrimary;

// ==========================================
// Payment formatting
// ==========================================

String sar(int halalas) {
  return '${(halalas / 100).toStringAsFixed(2)} ر.س';
}

String paymentTypeLabel(String type) {
  switch (type) {
    case 'deposit':
      return 'دفع العربون';
    case 'full':
      return 'دفع كامل المبلغ';
    case 'remaining':
      return 'دفع المبلغ المتبقي';
    default:
      return 'نوع دفع غير معروف';
  }
}

String paymentStatusLabel(String status) {
  switch (status) {
    case 'unpaid':
      return 'غير مدفوع';
    case 'partially_paid':
      return 'مدفوع جزئيًا';
    case 'paid':
      return 'مدفوع بالكامل';
    default:
      return 'حالة دفع غير معروفة';
  }
}

String paymentBookingStatusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'بانتظار موافقة المزود';
    case 'awaiting_payment':
      return 'بانتظار الدفع';
    case 'accepted':
      return 'مقبول';
    case 'confirmed':
      return 'حجز مؤكد';
    case 'completed':
      return 'حجز مكتمل';
    case 'rejected':
      return 'حجز مرفوض';
    case 'cancelled':
    case 'canceled':
      return 'حجز ملغى';
    default:
      return 'حالة غير معروفة';
  }
}

// ==========================================
// Real payment booking data
// ==========================================

class PaymentBookingData {
  final String id;
  final String serviceId;
  final String vendorId;

  final String service;
  final String vendor;

  final String status;
  final String paymentStatus;

  final int totalHalalas;
  final int paidHalalas;

  final bool depositEnabled;
  final int depositPercent;

  const PaymentBookingData({
    required this.id,
    required this.serviceId,
    required this.vendorId,
    required this.service,
    required this.vendor,
    required this.status,
    required this.paymentStatus,
    required this.totalHalalas,
    required this.paidHalalas,
    required this.depositEnabled,
    required this.depositPercent,
  });

  // ========================================
  // Read booking data from Firestore
  // ========================================

  factory PaymentBookingData.fromMap(
    Map<String, dynamic> data,
    String documentId, {
    String? serviceName,
    String? vendorName,
  }) {
    final rawPrice = data['totalPrice'];

    final price = rawPrice is num
        ? rawPrice
        : num.tryParse(rawPrice?.toString() ?? '') ?? 0;

    final total = price.isFinite && price >= 0
        ? PaymentCalculator.sarToHalalas(price)
        : -1;

    final rawPaid = data['paidAmount'];

    final paid = rawPaid is int
        ? rawPaid
        : rawPaid == null
        ? 0
        : -1;

    final rawPercentage = data['depositPercentage'];

    final percentage = rawPercentage is int ? rawPercentage : 0;

    String readName(String? suppliedName, dynamic storedName, String fallback) {
      final supplied = suppliedName?.trim() ?? '';

      if (supplied.isNotEmpty) {
        return supplied;
      }

      final stored = storedName?.toString().trim() ?? '';

      return stored.isNotEmpty ? stored : fallback;
    }

    return PaymentBookingData(
      id: documentId,

      serviceId: data['serviceId']?.toString() ?? '',

      vendorId: data['vendorId']?.toString() ?? '',

      service: readName(serviceName, data['serviceName'], 'خدمة محجوزة'),

      vendor: readName(vendorName, data['vendorName'], 'مزود الخدمة'),

      status: data['status']?.toString() ?? '',

      paymentStatus: data['paymentStatus']?.toString() ?? 'unpaid',

      totalHalalas: total,
      paidHalalas: paid,

      depositEnabled: data['depositEnabled'] == true,

      depositPercent: percentage,
    );
  }

  // ========================================
  // Financial validation
  // ========================================

  bool get hasValidAmounts {
    if (totalHalalas <= 0 || paidHalalas < 0 || paidHalalas > totalHalalas) {
      return false;
    }

    final expectedStatus = PaymentCalculator.getPaymentStatus(
      totalAmount: totalHalalas,
      paidAmount: paidHalalas,
    );

    return paymentStatus == expectedStatus;
  }

  int get remaining {
    if (!hasValidAmounts) {
      return 0;
    }

    return PaymentCalculator.calculateRemaining(totalHalalas, paidHalalas);
  }

  int get depositAmount {
    if (!hasValidAmounts ||
        !depositEnabled ||
        depositPercent < 1 ||
        depositPercent > 99) {
      return 0;
    }

    final amount = PaymentCalculator.calculateDeposit(
      totalHalalas,
      depositPercent,
    );

    if (amount <= 0 || amount >= totalHalalas) {
      return 0;
    }

    return amount;
  }

  // ========================================
  // Available payment types
  // ========================================

  List<String> get availablePaymentTypes {
    if (!hasValidAmounts ||
        id.isEmpty ||
        serviceId.isEmpty ||
        vendorId.isEmpty) {
      return const [];
    }

    final types = <String>[];

    for (final type in [
      PaymentCalculator.typeFull,
      PaymentCalculator.typeDeposit,
      PaymentCalculator.typeRemaining,
    ]) {
      final eligible = PaymentCalculator.isEligibleForPayment(
        bookingStatus: status,
        paymentStatus: paymentStatus,
        paymentType: type,
      );

      if (!eligible) continue;

      try {
        final amount = PaymentCalculator.calculateAmountDue(
          totalAmount: totalHalalas,
          paidAmount: paidHalalas,
          paymentType: type,
          depositEnabled: depositEnabled,
          depositPercentage: depositPercent,
        );

        if (amount > 0) {
          types.add(type);
        }
      } on PaymentCalculationException {
        // Invalid payment options are not displayed.
      }
    }

    return List<String>.unmodifiable(types);
  }

  bool get canPay => availablePaymentTypes.isNotEmpty;

  String? get defaultPaymentType {
    final types = availablePaymentTypes;

    if (types.isEmpty) {
      return null;
    }

    if (types.contains(PaymentCalculator.typeRemaining)) {
      return PaymentCalculator.typeRemaining;
    }

    // Full payment is the default.
    if (types.contains(PaymentCalculator.typeFull)) {
      return PaymentCalculator.typeFull;
    }

    return types.first;
  }

  int amountDue(String type) {
    if (!availablePaymentTypes.contains(type)) {
      throw const PaymentCalculationException(
        'not_eligible',
        'This payment type is not available.',
      );
    }

    return PaymentCalculator.calculateAmountDue(
      totalAmount: totalHalalas,
      paidAmount: paidHalalas,
      paymentType: type,
      depositEnabled: depositEnabled,
      depositPercentage: depositPercent,
    );
  }
}

// ==========================================
// Payment Booking Card
// ==========================================

class PaymentBookingCard extends StatelessWidget {
  final PaymentBookingData booking;

  final bool selected;
  final VoidCallback? onTap;

  final String? paymentType;

  const PaymentBookingCard({
    super.key,
    required this.booking,
    this.selected = false,
    this.onTap,
    this.paymentType,
  });

  Color _paymentStatusColor() {
    switch (booking.paymentStatus) {
      case 'paid':
        return AppColors.success;

      case 'partially_paid':
        return const Color(0xFFAA741F);

      case 'unpaid':
        return AppColors.textSecondary;

      default:
        return AppColors.error;
    }
  }

  Color _bookingStatusColor() {
    switch (booking.status) {
      case 'confirmed':
      case 'completed':
        return AppColors.success;

      case 'pending':
      case 'awaiting_payment':
        return const Color(0xFFAA741F);

      case 'rejected':
      case 'cancelled':
      case 'canceled':
        return AppColors.error;

      default:
        return AppColors.textSecondary;
    }
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _amountRow(
    String label,
    int amount, {
    Color color = paymentInk,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              sar(amount),
              textAlign: TextAlign.end,
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentSummary() {
    if (!booking.hasValidAmounts) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'تعذر التحقق من البيانات المالية لهذا الحجز.',
          style: TextStyle(color: AppColors.error, fontSize: 13),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paymentBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _amountRow('إجمالي الحجز', booking.totalHalalas, bold: true),

          _amountRow(
            'المبلغ المدفوع',
            booking.paidHalalas,
            color: AppColors.success,
          ),

          const Divider(color: AppColors.border),

          _amountRow('المبلغ المتبقي', booking.remaining, bold: true),
        ],
      ),
    );
  }

  Widget _depositInformation() {
    if (!booking.availablePaymentTypes.contains(
      PaymentCalculator.typeDeposit,
    )) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            color: paymentInk,
            size: 20,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              'العربون (${booking.depositPercent}%)',
              style: const TextStyle(fontSize: 13, color: paymentInk),
            ),
          ),

          Flexible(
            child: Text(
              sar(booking.depositAmount),
              style: const TextStyle(
                color: paymentInk,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectedPaymentSummary() {
    final type = paymentType;

    if (type == null || !booking.availablePaymentTypes.contains(type)) {
      return const SizedBox.shrink();
    }

    final amount = booking.amountDue(type);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paymentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            paymentTypeLabel(type),
            style: const TextStyle(
              color: paymentInk,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 6),

          _amountRow('المطلوب دفعه الآن', amount, bold: true),

          _amountRow('المتبقي بعد الدفع', booking.remaining - amount),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSelect = onTap != null && booking.canPay;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Card(
        color: AppColors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 14),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected && canSelect ? paymentPeach : AppColors.border,
            width: selected && canSelect ? 2 : 1,
          ),
        ),

        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: canSelect ? onTap : null,

          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,

                      decoration: BoxDecoration(
                        color: paymentSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),

                      child: const Icon(
                        Icons.event_available_outlined,
                        color: paymentInk,
                        size: 26,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            booking.service,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: paymentInk,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            booking.vendor,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (onTap != null)
                      Checkbox(
                        value: selected && canSelect,
                        activeColor: paymentPeach,
                        checkColor: paymentInk,
                        onChanged: canSelect ? (_) => onTap?.call() : null,
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _statusChip(
                      paymentBookingStatusLabel(booking.status),
                      _bookingStatusColor(),
                    ),

                    _statusChip(
                      paymentStatusLabel(booking.paymentStatus),
                      _paymentStatusColor(),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                _paymentSummary(),

                _depositInformation(),

                _selectedPaymentSummary(),

                if (!booking.canPay &&
                    booking.hasValidAmounts &&
                    booking.paymentStatus != 'paid')
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'هذا الحجز غير متاح للدفع حاليًا.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
