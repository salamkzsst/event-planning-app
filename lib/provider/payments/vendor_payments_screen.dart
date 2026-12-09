import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';

class VendorPaymentsScreen extends StatefulWidget {
  const VendorPaymentsScreen({super.key});

  @override
  State<VendorPaymentsScreen> createState() => _VendorPaymentsScreenState();
}

class _VendorPaymentsScreenState extends State<VendorPaymentsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final String? _uid;

  late Stream<QuerySnapshot<Map<String, dynamic>>> _paymentsStream;

  String _filter = 'all';

  final Map<String, Future<String>> _serviceNames = {};

  @override
  void initState() {
    super.initState();

    _uid = FirebaseAuth.instance.currentUser?.uid;

    _loadStream();
  }

  bool get _sameUser =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  // ==========================================
  // Vendor payment allocations
  // ==========================================

  void _loadStream() {
    if (!_sameUser) {
      _paymentsStream = const Stream.empty();
      return;
    }

    _paymentsStream = _firestore
        .collection('payment_allocations')
        .where('vendorId', isEqualTo: _uid)
        .snapshots();
  }

  void _refresh() {
    if (!_sameUser) return;

    setState(() {
      _serviceNames.clear();
      _loadStream();
    });
  }

  // ==========================================
  // Validate allocation data
  // ==========================================

  bool _validAllocation(Map<String, dynamic> data) {
    final amount = data['amount'];
    final total = data['totalAmount'];
    final remaining = data['remainingAmount'];
    final type = data['paymentType'];

    if (data['vendorId'] != _uid ||
        data['status'] != 'succeeded' ||
        data['currency'] != 'SAR' ||
        data['isTest'] != true ||
        amount is! int ||
        total is! int ||
        remaining is! int ||
        amount <= 0 ||
        total <= 0 ||
        remaining < 0 ||
        amount + remaining > total) {
      return false;
    }

    for (final field in ['paymentId', 'bookingId', 'serviceId']) {
      final value = data[field];

      if (value is! String || value.trim().isEmpty || value.contains('/')) {
        return false;
      }
    }

    switch (type) {
      case 'full':
        return amount == total && remaining == 0;

      case 'deposit':
        return remaining > 0 && amount + remaining == total;

      case 'remaining':
        return remaining == 0 && amount < total;

      default:
        return false;
    }
  }

  // ==========================================
  // Service name
  // ==========================================

  Future<String> _readServiceName(String serviceId) async {
    if (!_sameUser ||
        serviceId.isEmpty ||
        serviceId.contains('/') ||
        serviceId == '.' ||
        serviceId == '..') {
      return 'خدمة محجوزة';
    }

    try {
      final document = await _firestore
          .collection('services')
          .doc(serviceId)
          .get();

      if (!_sameUser) {
        return 'خدمة محجوزة';
      }

      final data = document.data();

      if (data == null || data['vendorId'] != _uid) {
        return 'خدمة محجوزة';
      }

      final name = data['name']?.toString().trim() ?? '';

      return name.isEmpty ? 'خدمة محجوزة' : name;
    } catch (_) {
      return 'خدمة محجوزة';
    }
  }

  Future<String> _serviceName(String serviceId) {
    return _serviceNames.putIfAbsent(
      serviceId,
      () => _readServiceName(serviceId),
    );
  }

  // ==========================================
  // Financial calculations
  // ==========================================

  int _calculateTotal(
    List<Map<String, dynamic>> allocations, {
    String? paymentType,
  }) {
    return allocations
        .where(
          (item) => paymentType == null || item['paymentType'] == paymentType,
        )
        .fold<int>(
          0,
          (accumulator, item) => accumulator + (item['amount'] as int),
        );
  }

  List<Map<String, dynamic>> _filteredPayments(
    List<Map<String, dynamic>> allocations,
  ) {
    if (_filter == 'all') {
      return allocations;
    }

    return allocations.where((item) => item['paymentType'] == _filter).toList();
  }

  // ==========================================
  // Formatting
  // ==========================================

  String _formatDate(dynamic value) {
    if (value is! Timestamp) {
      return 'التاريخ غير متاح';
    }

    final date = value.toDate().toLocal();

    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    final hour = date.hour.toString().padLeft(2, '0');

    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/${date.year}'
        ' — $hour:$minute';
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'deposit':
        return 'دفعة عربون';

      case 'full':
        return 'دفع كامل';

      case 'remaining':
        return 'دفعة المبلغ المتبقي';

      default:
        return 'دفعة مالية';
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'deposit':
        return Icons.account_balance_wallet_outlined;

      case 'full':
        return Icons.payments_outlined;

      case 'remaining':
        return Icons.price_check_outlined;

      default:
        return Icons.receipt_long_outlined;
    }
  }

  // ==========================================
  // Main financial summary
  // ==========================================

  Widget _summaryCard(List<Map<String, dynamic>> allocations) {
    final total = _calculateTotal(allocations);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(22),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 30,
                color: AppColors.textPrimary,
              ),

              SizedBox(width: 12),

              Expanded(
                child: Text(
                  'إجمالي المدفوعات المستلمة',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          Text(
            sar(total),
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            '${allocations.length} دفعات تجريبية',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Statistics cards
  // ==========================================

  Widget _statCard({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            padding: const EdgeInsets.all(9),

            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(10),
            ),

            child: Icon(icon, size: 23, color: AppColors.textPrimary),
          ),

          const SizedBox(height: 12),

          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statistics(List<Map<String, dynamic>> allocations) {
    final deposits = _calculateTotal(allocations, paymentType: 'deposit');

    final full = _calculateTotal(allocations, paymentType: 'full');

    final remaining = _calculateTotal(allocations, paymentType: 'remaining');

    final transactionCount = allocations
        .map((item) => item['paymentId'])
        .toSet()
        .length;

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Expanded(
              child: _statCard(
                label: 'العربون المستلم',
                value: sar(deposits),
                icon: Icons.wallet_outlined,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _statCard(
                label: 'المدفوعات الكاملة',
                value: sar(full),
                icon: Icons.payments_outlined,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Expanded(
              child: _statCard(
                label: 'دفعات المتبقي',
                value: sar(remaining),
                icon: Icons.price_check_outlined,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _statCard(
                label: 'عدد العمليات',
                value: transactionCount.toString(),
                icon: Icons.receipt_long_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // Payment type filters
  // ==========================================

  Widget _filterChip(String label, String value) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,

      selectedColor: AppColors.primary,
      backgroundColor: AppColors.white,

      labelStyle: TextStyle(
        color: AppColors.textPrimary,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),

      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),

      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
    );
  }

  Widget _filters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,

      children: [
        _filterChip('الكل', 'all'),
        _filterChip('عربون', 'deposit'),
        _filterChip('كامل', 'full'),
        _filterChip('متبقي', 'remaining'),
      ],
    );
  }

  // ==========================================
  // Detail row
  // ==========================================

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),

      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Payment allocation card
  // ==========================================

  Widget _paymentCard(Map<String, dynamic> allocation) {
    final type = allocation['paymentType'] as String;

    final amount = allocation['amount'] as int;

    final total = allocation['totalAmount'] as int;

    final remaining = allocation['remainingAmount'] as int;

    final serviceId = allocation['serviceId'] as String;

    return Card(
      elevation: 0,
      color: AppColors.white,

      margin: const EdgeInsets.only(bottom: 14),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),

      child: ExpansionTile(
        tilePadding: const EdgeInsets.all(14),

        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),

        shape: const Border(),
        collapsedShape: const Border(),

        leading: Container(
          padding: const EdgeInsets.all(10),

          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(12),
          ),

          child: Icon(_typeIcon(type), color: AppColors.textPrimary),
        ),

        title: FutureBuilder<String>(
          future: _serviceName(serviceId),

          builder: (context, snapshot) {
            return Text(
              snapshot.data ?? 'خدمة محجوزة',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            );
          },
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                _typeLabel(type),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                '+ ${sar(amount)}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.success,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                _formatDate(allocation['createdAt']),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),

        children: [
          const Divider(height: 20),

          _detailRow('إجمالي قيمة الحجز', sar(total)),

          _detailRow('المبلغ المستلم في هذه الدفعة', sar(amount)),

          _detailRow('المتبقي بعد هذه الدفعة', sar(remaining)),

          _detailRow('حالة العملية', 'ناجحة — تجريبية'),

          const Divider(height: 24),

          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'معرف عملية الدفع',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),

          const SizedBox(height: 6),

          Align(
            alignment: AlignmentDirectional.centerStart,

            child: SelectableText(
              allocation['paymentId'] as String,
              style: const TextStyle(fontSize: 12),
            ),
          ),

          const SizedBox(height: 12),

          const Align(
            alignment: AlignmentDirectional.centerStart,

            child: Text(
              'رقم الحجز',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),

          const SizedBox(height: 6),

          Align(
            alignment: AlignmentDirectional.centerStart,

            child: SelectableText(
              allocation['bookingId'] as String,
              style: const TextStyle(fontSize: 12),
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'المبالغ تعكس حالة الحجز وقت تنفيذ '
            'هذه الدفعة، وليس رصيده الحالي.',
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // Test environment notice
  // ==========================================

  Widget _testNotice() {
    return Container(
      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(15),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.shield_outlined, color: AppColors.textPrimary),

          SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'مدفوعات تجريبية',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'المبالغ المعروضة لأغراض اختبار '
                  'نظام ميعاد فقط، ولا تمثل تحويلات '
                  'مالية حقيقية إلى حساب المزود.',
                  style: TextStyle(
                    fontSize: 12,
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
  // Empty state
  // ==========================================

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),

      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 58,
            color: AppColors.muted,
          ),

          const SizedBox(height: 16),

          Text(
            _filter == 'all'
                ? 'لا توجد مدفوعات مستلمة'
                : 'لا توجد دفعات بهذا التصنيف',

            textAlign: TextAlign.center,

            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _filter == 'all'
                ? 'ستظهر هنا المدفوعات التجريبية '
                      'المرتبطة بخدماتك بعد إتمامها.'
                : 'يمكنك تغيير التصنيف لعرض '
                      'المدفوعات الأخرى.',

            textAlign: TextAlign.center,

            style: const TextStyle(height: 1.6, color: AppColors.textSecondary),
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
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),

            const SizedBox(height: 14),

            Text(message, textAlign: TextAlign.center),

            if (allowRetry) ...[
              const SizedBox(height: 16),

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
  // Payments content
  // ==========================================

  Widget _content() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _paymentsStream,

      builder: (context, snapshot) {
        if (!_sameUser) {
          return _errorState(
            'يجب تسجيل الدخول بالحساب الصحيح.',
            allowRetry: false,
          );
        }

        if (snapshot.hasError) {
          return _errorState('تعذر تحميل المدفوعات المستلمة.');
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final documents = snapshot.data!.docs;

        final allocations = documents
            .map((doc) => doc.data())
            .where(_validAllocation)
            .toList();

        allocations.sort((a, b) {
          final aDate = a['createdAt'];
          final bDate = b['createdAt'];

          final aTime = aDate is Timestamp ? aDate.millisecondsSinceEpoch : 0;

          final bTime = bDate is Timestamp ? bDate.millisecondsSinceEpoch : 0;

          return bTime.compareTo(aTime);
        });

        final filtered = _filteredPayments(allocations);

        final invalidCount = documents.length - allocations.length;

        return ListView(
          padding: const EdgeInsets.all(18),

          children: [
            _testNotice(),

            const SizedBox(height: 18),

            if (invalidCount > 0) ...[
              Text(
                'تم استبعاد $invalidCount من السجلات '
                'غير المطابقة للبيانات المالية المتوقعة.',
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 16),
            ],

            _summaryCard(allocations),

            const SizedBox(height: 16),

            _statistics(allocations),

            const SizedBox(height: 28),

            const Text(
              'سجل المدفوعات',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),

            const SizedBox(height: 12),

            _filters(),

            const SizedBox(height: 14),

            Text(
              'عدد الدفعات: ${filtered.length}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),

            const SizedBox(height: 12),

            if (filtered.isEmpty) _emptyState(),

            for (final allocation in filtered) _paymentCard(allocation),

            const SizedBox(height: 20),
          ],
        );
      },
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
          elevation: 0,
          centerTitle: true,

          title: const Text(
            'المدفوعات المستلمة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          actions: [
            IconButton(
              tooltip: 'تحديث المدفوعات',
              onPressed: _sameUser ? _refresh : null,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),

        body: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),

          builder: (context, snapshot) {
            if (!_sameUser) {
              return _errorState(
                'يجب تسجيل الدخول بالحساب الصحيح.',
                allowRetry: false,
              );
            }

            return _content();
          },
        ),
      ),
    );
  }
}
