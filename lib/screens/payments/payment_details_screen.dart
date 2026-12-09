import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/payment_model.dart';
import '../../models/payment_item_model.dart';
import '../../services/payment_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';

class PaymentDetailsScreen extends StatefulWidget {
  final String paymentId;

  const PaymentDetailsScreen({super.key, required this.paymentId});

  @override
  State<PaymentDetailsScreen> createState() => _PaymentDetailsScreenState();
}

class _PaymentDetailsScreenState extends State<PaymentDetailsScreen> {
  final PaymentService _paymentService = PaymentService();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final String? _uid;

  late Future<PaymentModel?> _paymentFuture;

  final Map<String, Future<String>> _names = {};

  @override
  void initState() {
    super.initState();

    _uid = FirebaseAuth.instance.currentUser?.uid;

    _paymentFuture = _loadPayment();
  }

  bool get _sameUser =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  // ==========================================
  // Load payment from Firestore
  // ==========================================

  Future<PaymentModel?> _loadPayment() async {
    if (!_sameUser) return null;

    final payment = await _paymentService.getPaymentById(widget.paymentId);

    if (!_sameUser ||
        payment == null ||
        payment.customerId != _uid ||
        payment.paymentId != widget.paymentId) {
      return null;
    }

    return payment;
  }

  void _refresh() {
    setState(() {
      _names.clear();
      _paymentFuture = _loadPayment();
    });
  }

  // ==========================================
  // Read service and vendor names
  // ==========================================

  Future<String> _readName(
    String collection,
    String id,
    String field,
    String fallback,
  ) async {
    if (!_sameUser ||
        id.trim().isEmpty ||
        id.contains('/') ||
        id == '.' ||
        id == '..') {
      return fallback;
    }

    try {
      final document = await _firestore.collection(collection).doc(id).get();

      if (!_sameUser) return fallback;

      final name = document.data()?[field]?.toString().trim() ?? '';

      return name.isEmpty ? fallback : name;
    } catch (_) {
      return fallback;
    }
  }

  Future<String> _getName(
    String collection,
    String id,
    String field,
    String fallback,
  ) {
    return _names.putIfAbsent(
      '$collection/$id',
      () => _readName(collection, id, field, fallback),
    );
  }

  // ==========================================
  // Validate payment financial data
  // ==========================================

  bool _validItem(PaymentItemModel item) {
    if (item.bookingId.isEmpty ||
        item.vendorId.isEmpty ||
        item.serviceId.isEmpty ||
        item.totalAmount <= 0 ||
        item.previousPaidAmount < 0 ||
        item.amount <= 0 ||
        item.remainingAmount < 0) {
      return false;
    }

    if (item.previousPaidAmount + item.amount + item.remainingAmount !=
        item.totalAmount) {
      return false;
    }

    switch (item.paymentType) {
      case 'full':
        return item.previousPaidAmount == 0 && item.remainingAmount == 0;

      case 'deposit':
        return item.previousPaidAmount == 0 && item.remainingAmount > 0;

      case 'remaining':
        return item.previousPaidAmount > 0 && item.remainingAmount == 0;

      default:
        return false;
    }
  }

  bool _validPayment(PaymentModel payment) {
    if (payment.currency != 'SAR' ||
        !payment.isTest ||
        payment.totalAmount <= 0 ||
        payment.items.isEmpty ||
        payment.items.length > 50 ||
        payment.bookingIds.length != payment.items.length) {
      return false;
    }

    final expectedMode = payment.items.length == 1 ? 'individual' : 'combined';

    if (payment.paymentMode != expectedMode) {
      return false;
    }

    if (payment.status == 'succeeded' &&
        (payment.transactionId?.trim().isEmpty ?? true)) {
      return false;
    }

    final ids = <String>{};

    int total = 0;

    for (final item in payment.items) {
      if (!_validItem(item) || !ids.add(item.bookingId)) {
        return false;
      }

      total += item.amount;
    }

    final bookingIds = payment.bookingIds.toSet();

    return total == payment.totalAmount &&
        bookingIds.length == ids.length &&
        bookingIds.containsAll(ids);
  }

  // ==========================================
  // Formatting
  // ==========================================

  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');

    final month = local.month.toString().padLeft(2, '0');

    final hour = local.hour.toString().padLeft(2, '0');

    final minute = local.minute.toString().padLeft(2, '0');

    return '$day/$month/${local.year} '
        '— $hour:$minute';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'succeeded':
        return 'عملية ناجحة';

      case 'pending':
        return 'قيد المعالجة';

      case 'failed':
        return 'عملية غير ناجحة';

      default:
        return 'حالة غير معروفة';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'succeeded':
        return AppColors.success;

      case 'pending':
        return const Color(0xFFAA741F);

      case 'failed':
        return AppColors.error;

      default:
        return AppColors.textSecondary;
    }
  }

  // ==========================================
  // Copy transaction ID
  // ==========================================

  Future<void> _copyReference(String reference) async {
    if (!_sameUser) return;

    try {
      await Clipboard.setData(ClipboardData(text: reference));

      if (!mounted || !_sameUser) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم نسخ رقم العملية')));
    } catch (_) {
      if (!mounted || !_sameUser) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذر نسخ رقم العملية')));
    }
  }

  // ==========================================
  // Reusable detail row
  // ==========================================

  Widget _detailRow(
    String label,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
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
  // Payment header
  // ==========================================

  Widget _paymentHeader(PaymentModel payment) {
    final successful = payment.status == 'succeeded';

    final color = _statusColor(payment.status);

    return Column(
      children: [
        Container(
          width: 90,
          height: 90,
          decoration: const BoxDecoration(
            color: AppColors.secondary,
            shape: BoxShape.circle,
          ),
          child: Icon(
            successful ? Icons.receipt_long_rounded : Icons.info_outline,
            size: 48,
            color: color,
          ),
        ),

        const SizedBox(height: 18),

        Text(
          successful ? 'إجمالي المبلغ المدفوع' : 'مبلغ العملية',
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),

        const SizedBox(height: 8),

        Text(
          sar(payment.totalAmount),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _statusLabel(payment.status),
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // Transaction information
  // ==========================================

  Widget _transactionCard(PaymentModel payment) {
    final reference = payment.transactionId ?? payment.paymentId;

    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(20),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'معلومات العملية',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const Divider(height: 28),

          _detailRow(
            'نوع العملية',
            payment.paymentMode == 'combined' ? 'دفع مجمع' : 'دفع فردي',
          ),

          _detailRow('عدد الحجوزات', payment.items.length.toString()),

          _detailRow('تاريخ العملية', _formatDate(payment.createdAt)),

          _detailRow('العملة', 'الريال السعودي (SAR)'),

          _detailRow(
            'حالة العملية',
            _statusLabel(payment.status),
            color: _statusColor(payment.status),
          ),

          const Divider(height: 28),

          const Text(
            'رقم العملية',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),

          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(10),

            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    reference,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),

                IconButton(
                  tooltip: 'نسخ رقم العملية',
                  onPressed: () => _copyReference(reference),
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
  // Individual payment allocation
  // ==========================================

  Widget _itemCard(PaymentItemModel item, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,

                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(12),
                ),

                child: const Icon(
                  Icons.event_available_outlined,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    FutureBuilder<String>(
                      future: _getName(
                        'services',
                        item.serviceId,
                        'name',
                        'الحجز ${index + 1}',
                      ),

                      builder: (context, snapshot) {
                        return Text(
                          snapshot.data ?? 'الحجز ${index + 1}',

                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 5),

                    FutureBuilder<String>(
                      future: _getName(
                        'vendors',
                        item.vendorId,
                        'businessName',
                        'مزود الخدمة',
                      ),

                      builder: (context, snapshot) {
                        return Text(
                          snapshot.data ?? 'مزود الخدمة',

                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),

            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(10),
            ),

            child: Text(
              paymentTypeLabel(item.paymentType),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),

          const Divider(height: 26),

          _detailRow('إجمالي قيمة الحجز', sar(item.totalAmount)),

          _detailRow('المدفوع قبل العملية', sar(item.previousPaidAmount)),

          _detailRow(
            'المدفوع في هذه العملية',
            sar(item.amount),
            color: AppColors.success,
          ),

          _detailRow(
            'إجمالي المدفوع بعد العملية',
            sar(item.previousPaidAmount + item.amount),
          ),

          const Divider(height: 24),

          _detailRow('المتبقي بعد العملية', sar(item.remainingAmount)),

          const SizedBox(height: 10),

          const Text(
            'رقم الحجز',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),

          const SizedBox(height: 4),

          SelectableText(
            item.bookingId,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Allocation summary
  // ==========================================

  Widget _allocationSummary(PaymentModel payment) {
    final remaining = payment.items.fold<int>(
      0,
      (accumulator, item) => accumulator + item.remainingAmount,
    );

    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(18),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'الملخص المالي',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 14),

          _detailRow(
            'إجمالي المدفوع في العملية',
            sar(payment.totalAmount),
            color: AppColors.success,
          ),

          const Divider(height: 24),

          _detailRow('إجمالي المتبقي بعد العملية', sar(remaining)),

          const SizedBox(height: 12),

          const Text(
            'المبالغ المعروضة تعكس حالة الحجوزات '
            'وقت تنفيذ هذه العملية، وقد تختلف '
            'عن الأرصدة الحالية.',
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Test receipt notice
  // ==========================================

  Widget _testNotice() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(16),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.shield_outlined, color: AppColors.textPrimary, size: 28),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'سجل دفع تجريبي',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'هذا السجل لأغراض اختبار نظام ميعاد، '
                  'ولا يمثل إيصالًا ماليًا أو فاتورة '
                  'ضريبية حقيقية.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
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
  // Error state
  // ==========================================

  Widget _errorState(String message, {bool allowRetry = true}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.info_outline, size: 55, color: AppColors.muted),

            const SizedBox(height: 16),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.7,
                color: AppColors.textPrimary,
              ),
            ),

            if (allowRetry) ...[
              const SizedBox(height: 18),

              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // Receipt content
  // ==========================================

  Widget _receipt(PaymentModel payment) {
    final successful = payment.status == 'succeeded';

    return ListView(
      padding: const EdgeInsets.all(20),

      children: [
        const SizedBox(height: 12),

        _paymentHeader(payment),

        const SizedBox(height: 26),

        _transactionCard(payment),

        const SizedBox(height: 24),

        if (successful) ...[
          const Text(
            'تفاصيل الحجوزات',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'توزيع المبالغ المدفوعة على الحجوزات '
            'المشمولة في هذه العملية.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 14),

          for (int i = 0; i < payment.items.length; i++)
            _itemCard(payment.items[i], i),

          const SizedBox(height: 8),

          _allocationSummary(payment),

          const SizedBox(height: 20),
        ] else ...[
          const Text(
            'لم يتم تأكيد نجاح هذه العملية، '
            'لذلك لا تعرض مبالغها كمدفوعات مكتملة.',
            style: TextStyle(height: 1.6, color: AppColors.textSecondary),
          ),

          const SizedBox(height: 20),
        ],

        _testNotice(),

        const SizedBox(height: 20),
      ],
    );
  }

  // ==========================================
  // Main screen
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          centerTitle: true,
          elevation: 0,

          title: const Text(
            'تفاصيل الدفع',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          actions: [
            IconButton(
              tooltip: 'تحديث التفاصيل',
              onPressed: _sameUser ? _refresh : null,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),

        body: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),

          builder: (context, authSnapshot) {
            if (!_sameUser) {
              return _errorState(
                'يجب تسجيل الدخول بالحساب الصحيح '
                'لعرض تفاصيل العملية.',
                allowRetry: false,
              );
            }

            return FutureBuilder<PaymentModel?>(
              future: _paymentFuture,

              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (snapshot.hasError) {
                  return _errorState('تعذر تحميل تفاصيل الدفع.');
                }

                final payment = snapshot.data;

                if (payment == null) {
                  return _errorState(
                    'العملية غير موجودة أو لا تملكين '
                    'صلاحية عرضها.',
                  );
                }

                if (!_validPayment(payment)) {
                  return _errorState(
                    'تعذر التحقق من البيانات المالية '
                    'المسجلة لهذه العملية.',
                  );
                }

                return _receipt(payment);
              },
            );
          },
        ),
      ),
    );
  }
}
