import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';
import 'payment_details_screen.dart';

class PaymentResultScreen extends StatelessWidget {
  final String paymentId;
  final String transactionId;
  final int totalAmount;
  final int bookingCount;
  final String paymentMode;
  final bool isTest;

  const PaymentResultScreen({
    super.key,
    required this.paymentId,
    required this.transactionId,
    required this.totalAmount,
    required this.bookingCount,
    required this.paymentMode,
    required this.isTest,
  });

  // ==========================================
  // Validate successful payment response
  // ==========================================

  bool get _validResult =>
      paymentId.trim().isNotEmpty &&
      transactionId.trim().isNotEmpty &&
      totalAmount > 0 &&
      bookingCount > 0 &&
      bookingCount <= 50 &&
      isTest &&
      paymentMode == (bookingCount == 1 ? 'individual' : 'combined');

  String get _modeLabel => paymentMode == 'combined' ? 'دفع مجمع' : 'دفع فردي';

  // ==========================================
  // Copy transaction reference
  // ==========================================

  Future<void> _copyTransactionId(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: transactionId));

      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم نسخ رقم العملية')));
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذر نسخ رقم العملية')));
    }
  }

  // ==========================================
  // Success header
  // ==========================================

  Widget _successHeader() {
    return Column(
      children: [
        Container(
          width: 110,
          height: 110,
          decoration: const BoxDecoration(
            color: AppColors.secondary,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_circle_rounded,
            size: 76,
            color: AppColors.success,
          ),
        ),

        const SizedBox(height: 24),

        const Text(
          'تم الدفع بنجاح!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'تم تسجيل عملية الدفع التجريبية بنجاح.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            color: AppColors.textSecondary,
          ),
        ),

        const SizedBox(height: 26),

        const Text(
          'إجمالي المبلغ المدفوع',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),

        const SizedBox(height: 8),

        Text(
          sar(totalAmount),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // Details row
  // ==========================================

  Widget _detailRow(
    String label,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Transaction details
  // ==========================================

  Widget _transactionDetails(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(Icons.receipt_long_outlined, color: AppColors.textPrimary),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'تفاصيل العملية',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),

          const Divider(height: 28),

          _detailRow('نوع العملية', _modeLabel),

          _detailRow('عدد الحجوزات', bookingCount.toString()),

          _detailRow('المبلغ المدفوع', sar(totalAmount)),

          _detailRow('العملة', 'الريال السعودي (SAR)'),

          _detailRow('حالة العملية', 'ناجحة', color: AppColors.success),

          const Divider(height: 28),

          const Text(
            'رقم العملية',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),

          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    transactionId,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),

                IconButton(
                  tooltip: 'نسخ رقم العملية',
                  onPressed: () => _copyTransactionId(context),
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Test payment notice
  // ==========================================

  Widget _testNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(16),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.shield_outlined, size: 27, color: AppColors.textPrimary),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'عملية دفع تجريبية',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'تم تنفيذ العملية لأغراض اختبار '
                  'نظام ميعاد فقط، ولم يتم خصم '
                  'أي مبلغ مالي حقيقي.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Invalid or unverified response
  // ==========================================

  Widget _invalidResult() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(Icons.info_outline, size: 65, color: AppColors.error),

            SizedBox(height: 20),

            Text(
              'تعذر عرض نتيجة الدفع',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),

            SizedBox(height: 12),

            Text(
              'يرجى مراجعة سجل المدفوعات للتحقق '
              'من حالة العملية قبل محاولة الدفع مجددًا.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.7, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // Return button
  // ==========================================

  Widget _bottomBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_validResult) ...[
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PaymentDetailsScreen(paymentId: paymentId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('عرض تفاصيل الدفع'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.muted),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pop(_validResult),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('العودة إلى مدفوعاتي'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          centerTitle: true,

          automaticallyImplyLeading: false,

          title: const Text(
            'نتيجة الدفع',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),

        body: !_validResult
            ? _invalidResult()
            : ListView(
                padding: const EdgeInsets.all(22),

                children: [
                  const SizedBox(height: 20),

                  _successHeader(),

                  const SizedBox(height: 30),

                  _transactionDetails(context),

                  const SizedBox(height: 20),

                  _testNotice(),

                  const SizedBox(height: 20),
                ],
              ),

        bottomNavigationBar: _bottomBar(context),
      ),
    );
  }
}
