import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/payment_model.dart';
import '../../models/booking_model.dart';
import '../../services/payment_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';
import 'payment_checkout_screen.dart';
import 'payment_details_screen.dart';

class MyPaymentsScreen extends StatefulWidget {
  const MyPaymentsScreen({super.key});

  @override
  State<MyPaymentsScreen> createState() => _MyPaymentsScreenState();
}

class _MyPaymentsScreenState extends State<MyPaymentsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final PaymentService _paymentService = PaymentService();

  final Set<String> _selectedIds = {};

  late final String? _uid;

  late Stream<List<PaymentBookingData>> _bookingsStream;

  late Stream<List<PaymentModel>> _paymentsStream;

  final Map<String, Future<String>> _serviceNames = {};

  final Map<String, Future<String>> _vendorNames = {};

  @override
  void initState() {
    super.initState();

    _uid = FirebaseAuth.instance.currentUser?.uid;

    _loadStreams();
  }

  bool get _sameUser =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  void _loadStreams() {
    if (!_sameUser) {
      _bookingsStream = Stream.value([]);
      _paymentsStream = Stream.value([]);
      return;
    }

    _bookingsStream = _watchBookings();

    _paymentsStream = _paymentService.watchMyPayments();
  }

  void _refresh() {
    setState(() {
      _selectedIds.clear();
      _serviceNames.clear();
      _vendorNames.clear();
      _loadStreams();
    });
  }

  // ==========================================
  // Service and vendor names
  // ==========================================

  Future<String> _readName(
    String collection,
    String id,
    String field,
    String fallback,
  ) async {
    if (!_sameUser || id.isEmpty || id.contains('/')) {
      return fallback;
    }

    try {
      final doc = await _firestore.collection(collection).doc(id).get();

      if (!_sameUser) return fallback;

      final name = doc.data()?[field]?.toString().trim() ?? '';

      return name.isEmpty ? fallback : name;
    } catch (_) {
      return fallback;
    }
  }

  Future<String> _serviceName(String id) {
    return _serviceNames.putIfAbsent(
      id,
      () => _readName('services', id, 'name', 'خدمة محجوزة'),
    );
  }

  Future<String> _vendorName(String id) {
    return _vendorNames.putIfAbsent(
      id,
      () => _readName('vendors', id, 'businessName', 'مزود الخدمة'),
    );
  }

  // ==========================================
  // Real bookings from Firestore
  // ==========================================

  Stream<List<PaymentBookingData>> _watchBookings() {
    return _firestore
        .collection('bookings')
        .where('customerId', isEqualTo: _uid)
        .snapshots()
        .asyncMap((snapshot) async {
          if (!_sameUser) {
            return <PaymentBookingData>[];
          }

          final documents = snapshot.docs.toList();

          documents.sort((a, b) {
            final aDate = a.data()['createdAt'];
            final bDate = b.data()['createdAt'];

            final aTime = aDate is Timestamp ? aDate.millisecondsSinceEpoch : 0;

            final bTime = bDate is Timestamp ? bDate.millisecondsSinceEpoch : 0;

            return bTime.compareTo(aTime);
          });

          final bookings = await Future.wait(
            documents.map((doc) async {
              final data = doc.data();

              final model = BookingModel.fromMap(data, doc.id);

              // Exclude legacy bookings and invalid
              // financial snapshots.
              if (!model.hasFinancialSnapshot) {
                return null;
              }

              if (data['remainingAmount'] !=
                  model.totalAmount - model.paidAmount) {
                return null;
              }

              final serviceId = data['serviceId']?.toString() ?? '';

              final vendorId = data['vendorId']?.toString() ?? '';

              final names = await Future.wait([
                _serviceName(serviceId),
                _vendorName(vendorId),
              ]);

              return PaymentBookingData.fromMap(
                data,
                doc.id,
                serviceName: names[0],
                vendorName: names[1],
              );
            }),
          );

          if (!_sameUser) {
            return <PaymentBookingData>[];
          }

          return bookings
              .whereType<PaymentBookingData>()
              .where((booking) => booking.hasValidAmounts)
              .toList();
        });
  }

  // ==========================================
  // Selection
  // ==========================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _toggleBooking(
    PaymentBookingData booking,
    List<PaymentBookingData> eligible,
  ) {
    if (!booking.canPay || !_sameUser) return;

    final eligibleIds = eligible.map((item) => item.id).toSet();

    setState(() {
      _selectedIds.retainAll(eligibleIds);

      if (_selectedIds.contains(booking.id)) {
        _selectedIds.remove(booking.id);
      } else if (_selectedIds.length < 50) {
        _selectedIds.add(booking.id);
      }
    });

    if (!_selectedIds.contains(booking.id) && _selectedIds.length >= 50) {
      _showMessage('يمكن تحديد 50 حجزًا كحد أقصى.');
    }
  }

  void _selectAll(List<PaymentBookingData> bookings) {
    final ids = bookings.take(50).map((booking) => booking.id).toSet();

    setState(() {
      _selectedIds
        ..clear()
        ..addAll(ids);
    });

    if (bookings.length > 50) {
      _showMessage('تم تحديد أول 50 حجزًا.');
    }
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
    });
  }

  List<PaymentBookingData> _selectedBookings(
    List<PaymentBookingData> bookings,
  ) {
    return bookings
        .where((booking) => booking.canPay && _selectedIds.contains(booking.id))
        .toList();
  }

  // ==========================================
  // Checkout navigation
  // Will be connected in step 12.3
  // ==========================================

  Future<void> _openCheckout(List<PaymentBookingData> bookings) async {
    if (!_sameUser) {
      _showMessage('يجب تسجيل الدخول أولًا.');
      return;
    }

    if (bookings.isEmpty || bookings.length > 50) {
      _showMessage('اختاري من حجز واحد إلى 50 حجزًا.');
      return;
    }

    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PaymentCheckoutScreen(bookings: List.unmodifiable(bookings)),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      _refresh();
      _showMessage('تم الدفع التجريبي بنجاح.');
    }
  }

  // Payment summary

  Widget _summaryRow(
    String label,
    int amount, {
    Color color = AppColors.textPrimary,
  }) {
    return Row(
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
        Flexible(
          child: Text(
            sar(amount),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(List<PaymentBookingData> bookings) {
    final eligible = bookings.where((booking) => booking.canPay).toList();

    final paid = bookings.fold<int>(
      0,
      (accumulator, booking) => accumulator + booking.paidHalalas,
    );

    final remaining = eligible.fold<int>(
      0,
      (accumulator, booking) => accumulator + booking.remaining,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.textPrimary,
                size: 28,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ملخص المدفوعات',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          _summaryRow(
            'إجمالي المبالغ المدفوعة',
            paid,
            color: AppColors.success,
          ),

          const Divider(height: 26),

          _summaryRow('المبالغ المستحقة للدفع', remaining),

          const SizedBox(height: 12),

          Text(
            '${eligible.length} حجوزات متاحة للدفع',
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
  // Empty and error states
  // ==========================================

  Widget _emptyState(IconData icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 58, color: AppColors.muted),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.6, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 42),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // Selected bookings bottom bar
  // ==========================================

  Widget _checkoutBar(List<PaymentBookingData> selected) {
    if (selected.isEmpty) {
      return const SizedBox.shrink();
    }

    final total = selected.fold<int>(
      0,
      (accumulator, booking) => accumulator + booking.remaining,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'الحجوزات المحددة: '
                    '${selected.length}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                Flexible(
                  child: Text(
                    sar(total),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            const Text(
              'إجمالي المتبقي قبل اختيار طريقة الدفع',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () => _openCheckout(selected),
                icon: const Icon(Icons.payment_rounded),
                label: Text(
                  selected.length == 1 ? 'متابعة الدفع' : 'متابعة الدفع المجمع',
                ),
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

  // ==========================================
  // Payable bookings tab
  // ==========================================

  Widget _bookingsTab() {
    return StreamBuilder<List<PaymentBookingData>>(
      stream: _bookingsStream,
      builder: (context, snapshot) {
        if (!_sameUser) {
          return const Center(child: Text('يجب تسجيل الدخول أولًا.'));
        }

        if (snapshot.hasError) {
          return _errorState('تعذر تحميل الحجوزات المالية.');
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final bookings = snapshot.data ?? [];

        final eligible = bookings.where((booking) => booking.canPay).toList();

        final selected = _selectedBookings(eligible);

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _summaryCard(bookings),

                  const SizedBox(height: 24),

                  const Text(
                    'الحجوزات المستحقة',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'اختاري حجزًا واحدًا أو عدة حجوزات '
                    'للدفع في عملية واحدة.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),

                  if (eligible.isNotEmpty)
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => _selectAll(eligible),
                          child: const Text('تحديد الكل'),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: selected.isEmpty ? null : _clearSelection,
                          child: const Text('إلغاء التحديد'),
                        ),
                      ],
                    ),

                  if (eligible.isEmpty)
                    _emptyState(
                      Icons.event_available_outlined,
                      'لا توجد حجوزات مستحقة',
                      'ستظهر الحجوزات هنا بعد موافقة '
                          'مزود الخدمة، أو عند وجود مبلغ '
                          'متبقٍ على حجز مؤكد.',
                    ),

                  for (final booking in eligible)
                    PaymentBookingCard(
                      key: ValueKey(booking.id),
                      booking: booking,
                      selected: selected.any((item) => item.id == booking.id),
                      onTap: () => _toggleBooking(booking, eligible),
                    ),
                ],
              ),
            ),

            _checkoutBar(selected),
          ],
        );
      },
    );
  }

  // ==========================================
  // Payment history
  // ==========================================

  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');

    final month = local.month.toString().padLeft(2, '0');

    return '$day/$month/${local.year}';
  }

  String _transactionStatus(String status) {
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

  Widget _historyCard(PaymentModel payment) {
    final successful = payment.status == 'succeeded';

    final statusColor = successful
        ? AppColors.success
        : AppColors.textSecondary;

    return Card(
      color: AppColors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    successful
                        ? Icons.check_circle_outline
                        : Icons.receipt_long_outlined,
                    color: statusColor,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payment.paymentMode == 'combined'
                            ? 'دفع مجمع'
                            : 'دفع فردي',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(payment.createdAt),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),

                Flexible(
                  child: Text(
                    sar(payment.totalAmount),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 28),

            Text(
              _transactionStatus(payment.status),
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 8),

            Text(
              'عدد الحجوزات: '
              '${payment.bookingIds.length}',
            ),

            const SizedBox(height: 8),

            const Text(
              'رقم العملية',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),

            const SizedBox(height: 4),

            SelectableText(
              payment.transactionId ?? payment.paymentId,
              style: const TextStyle(fontSize: 12),
            ),

            if (payment.isTest) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'عملية دفع تجريبية',
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _historyTab() {
    return StreamBuilder<List<PaymentModel>>(
      stream: _paymentsStream,
      builder: (context, snapshot) {
        if (!_sameUser) {
          return const Center(child: Text('يجب تسجيل الدخول أولًا.'));
        }

        if (snapshot.hasError) {
          return _errorState('تعذر تحميل سجل المدفوعات.');
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final payments = snapshot.data ?? [];

        if (payments.isEmpty) {
          return ListView(
            children: [
              _emptyState(
                Icons.receipt_long_outlined,
                'لا توجد مدفوعات حتى الآن',
                'ستظهر عمليات الدفع السابقة هنا '
                    'بعد تنفيذ أول عملية.',
              ),
            ],
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(18),
          itemCount: payments.length,
          itemBuilder: (context, index) {
            final payment = payments[index];

            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                if (!_sameUser) return;

                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PaymentDetailsScreen(paymentId: payment.paymentId),
                  ),
                );
              },
              child: _historyCard(payment),
            );
          },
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
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: AppColors.background,

          appBar: AppBar(
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            centerTitle: true,

            title: const Text(
              'مدفوعاتي',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            actions: [
              IconButton(
                tooltip: 'تحديث المدفوعات',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],

            bottom: const TabBar(
              labelColor: AppColors.textPrimary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: [
                Tab(
                  icon: Icon(Icons.payments_outlined),
                  text: 'المبالغ المستحقة',
                ),
                Tab(
                  icon: Icon(Icons.receipt_long_outlined),
                  text: 'سجل المدفوعات',
                ),
              ],
            ),
          ),

          body: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (!_sameUser) {
                return const Center(child: Text('يجب تسجيل الدخول أولًا.'));
              }

              return TabBarView(children: [_bookingsTab(), _historyTab()]);
            },
          ),
        ),
      ),
    );
  }
}
