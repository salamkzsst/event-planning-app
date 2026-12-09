import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../services/booking_service.dart';
import '../../models/booking_model.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';

class BookingRequestsScreen extends StatefulWidget {
  const BookingRequestsScreen({super.key});

  static const Color peach = AppColors.primary;
  static const Color background = AppColors.background;

  @override
  State<BookingRequestsScreen> createState() => _BookingRequestsScreenState();
}

class _BookingRequestsScreenState extends State<BookingRequestsScreen> {
  late Future<Set<String>> _vendorIdsFuture;

  @override
  void initState() {
    super.initState();
    _vendorIdsFuture = _loadVendorIds();
  }

  Future<Set<String>> _loadVendorIds() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) return {};

    final firestore = FirebaseFirestore.instance;

    final user = await firestore.collection('users').doc(uid).get();

    if (FirebaseAuth.instance.currentUser?.uid != uid ||
        user.data()?['userType'] != 'vendor') {
      return {};
    }

    final vendor = await firestore.collection('vendors').doc(uid).get();

    if (FirebaseAuth.instance.currentUser?.uid != uid ||
        !vendor.exists ||
        vendor.data()?['userId'] != uid) {
      return {};
    }

    return {uid};
  }

  void _retry() {
    setState(() {
      _vendorIdsFuture = _loadVendorIds();
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: DefaultTabController(
        length: 5,
        child: Scaffold(
          backgroundColor: BookingRequestsScreen.background,
          appBar: AppBar(
            backgroundColor: BookingRequestsScreen.peach,
            title: const Text('إدارة الطلبات والحجوزات'),
            actions: [
              IconButton(
                tooltip: 'تحديث',
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
              ),
            ],
            bottom: const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'الواردة'),
                Tab(text: 'بانتظار الدفع'),
                Tab(text: 'المؤكدة'),
                Tab(text: 'المرفوضة'),
                Tab(text: 'الملغاة'),
              ],
            ),
          ),
          body: uid == null
              ? const Center(child: Text('يرجى تسجيل الدخول'))
              : FutureBuilder<Set<String>>(
                  future: _vendorIdsFuture,
                  builder: (context, idsSnapshot) {
                    if (idsSnapshot.hasError) {
                      return _ErrorView(
                        message: 'تعذر تحميل بيانات مزود الخدمة.',
                        onRetry: _retry,
                      );
                    }

                    if (!idsSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final vendorIds = idsSnapshot.data!;

                    if (vendorIds.isEmpty) {
                      return const Center(
                        child: Text('لم يتم العثور على حساب مزود الخدمة'),
                      );
                    }

                    if (vendorIds.length > 30) {
                      return const Center(
                        child: Text(
                          'عدد ملفات المزود المرتبطة بالحساب '
                          'أكبر من الحد المدعوم. '
                          'يرجى مراجعة البيانات.',
                          textAlign: TextAlign.center,
                        ),
                      );
                    }

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('bookings')
                          .where('vendorId', isEqualTo: vendorIds.single)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return _ErrorView(
                            message:
                                'تعذر تحميل الحجوزات.\n'
                                'تحققي من صلاحيات Firestore '
                                'والاتصال بالإنترنت.',
                            onRetry: _retry,
                          );
                        }

                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final bookings = snapshot.data!.docs
                            .where(
                              (doc) =>
                                  vendorIds.contains(doc.data()['vendorId']),
                            )
                            .toList();

                        bookings.sort((a, b) {
                          final aDate = a.data()['createdAt'];
                          final bDate = b.data()['createdAt'];

                          final aTime = aDate is Timestamp
                              ? aDate.millisecondsSinceEpoch
                              : 0;

                          final bTime = bDate is Timestamp
                              ? bDate.millisecondsSinceEpoch
                              : 0;

                          return bTime.compareTo(aTime);
                        });

                        List<QueryDocumentSnapshot<Map<String, dynamic>>>
                        filterStatuses(Set<String> statuses) {
                          return bookings.where((doc) {
                            final status =
                                doc.data()['status']?.toString() ?? '';

                            return statuses.contains(status);
                          }).toList();
                        }

                        return TabBarView(
                          children: [
                            _BookingList(
                              bookings: filterStatuses({'pending'}),
                              vendorIds: vendorIds,
                            ),
                            _BookingList(
                              bookings: filterStatuses({'awaiting_payment'}),
                              vendorIds: vendorIds,
                            ),
                            _BookingList(
                              bookings: filterStatuses({
                                'accepted',
                                'confirmed',
                                'completed',
                              }),
                              vendorIds: vendorIds,
                            ),
                            _BookingList(
                              bookings: filterStatuses({'rejected'}),
                              vendorIds: vendorIds,
                            ),
                            _BookingList(
                              bookings: filterStatuses({
                                'cancelled',
                                'canceled',
                              }),
                              vendorIds: vendorIds,
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 42, color: Colors.orange),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({required this.bookings, required this.vendorIds});

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> bookings;

  final Set<String> vendorIds;

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return const Center(child: Text('لا توجد طلبات في هذا القسم'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bookings.length,
      itemBuilder: (context, index) {
        final doc = bookings[index];
        final data = doc.data();
        final booking = BookingModel.fromMap(data, doc.id);

        final date = data['bookingDate'] is Timestamp
            ? (data['bookingDate'] as Timestamp).toDate()
            : null;

        final price = (data['totalPrice'] as num?)?.toDouble() ?? 0;

        final status = data['status']?.toString() ?? '';

        return Card(
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookingDetailsScreen(
                    bookingId: doc.id,
                    vendorIds: vendorIds,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'طلب حجز',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'رقم الطلب: ${doc.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'التاريخ: ${date == null ? "غير محدد" : DateFormat("yyyy/MM/dd").format(date)}',
                  ),
                  const SizedBox(height: 6),
                  Text('الإجمالي: ${price.toStringAsFixed(2)} ر.س'),
                  const SizedBox(height: 6),
                  Text('الحالة: ${_statusLabel(status)}'),
                  _FinancialSummary(booking: booking),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookingDetailsScreen(
                              bookingId: doc.id,
                              vendorIds: vendorIds,
                            ),
                          ),
                        );
                      },
                      child: const Text('عرض التفاصيل'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _statusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'قيد الانتظار';
    case 'awaiting_payment':
      return 'بانتظار الدفع';
    case 'accepted':
      return 'مقبول - حجز سابق';
    case 'confirmed':
      return 'مؤكد';
    case 'rejected':
      return 'مرفوض';
    case 'cancelled':
    case 'canceled':
      return 'ملغي';
    case 'completed':
      return 'مكتمل';
    default:
      return status.isEmpty ? 'غير محدد' : status;
  }
}

class BookingDetailsScreen extends StatefulWidget {
  const BookingDetailsScreen({
    super.key,
    required this.bookingId,
    required this.vendorIds,
  });

  final String bookingId;
  final Set<String> vendorIds;

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  final BookingService _bookingService = BookingService();

  bool _updating = false;

  Future<void> _updateStatus(String newStatus) async {
    if (_updating) return;

    if (newStatus != 'awaiting_payment' && newStatus != 'rejected') {
      return;
    }
    final action = newStatus == 'awaiting_payment' ? 'قبول' : 'رفض';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('تأكيد $action الطلب'),
        content: Text(
          newStatus == 'awaiting_payment'
              ? 'سيتم قبول الحجز وإرساله للعميل لإتمام الدفع.'
              : 'هل أنتِ متأكدة من رفض هذا الحجز؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _updating) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _updating = true);

    try {
      final bookingRef = FirebaseFirestore.instance
          .collection('bookings')
          .doc(widget.bookingId);

      final snapshot = await bookingRef.get();
      final data = snapshot.data();

      if (data == null ||
          !widget.vendorIds.contains(data['vendorId']) ||
          data['status'] != 'pending') {
        throw StateError('الطلب غير متاح للتعديل');
      }

      await _bookingService.updateBookingStatus(
        bookingId: widget.bookingId,
        status: newStatus,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'awaiting_payment'
                ? 'تم قبول الطلب، وبانتظار دفع العميل.'
                : 'تم رفض الطلب.',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذر تحديث الطلب: $e')));
    } finally {
      if (mounted) {
        setState(() => _updating = false);
      }
    }
  }

  Widget _detail(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          SelectableText(value),
          const Divider(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BookingRequestsScreen.background,
        appBar: AppBar(
          title: const Text('تفاصيل الحجز'),
          backgroundColor: BookingRequestsScreen.peach,
        ),
        body: uid == null
            ? const Center(child: Text('يرجى تسجيل الدخول'))
            : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('bookings')
                    .doc(widget.bookingId)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(child: Text('تعذر تحميل الحجز'));
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final data = snapshot.data!.data();

                  if (data == null ||
                      !widget.vendorIds.contains(data['vendorId'])) {
                    return const Center(
                      child: Text('الحجز غير موجود أو غير مصرح بعرضه'),
                    );
                  }

                  final status = data['status']?.toString() ?? '';

                  final date = data['bookingDate'] is Timestamp
                      ? (data['bookingDate'] as Timestamp).toDate()
                      : null;

                  final price = (data['totalPrice'] as num?)?.toDouble() ?? 0;

                  final notes = data['notes']?.toString() ?? '';

                  final booking = BookingModel.fromMap(data, widget.bookingId);

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _detail('رقم الحجز', widget.bookingId),
                      _detail(
                        'معرّف العميل',
                        data['customerId']?.toString() ?? 'غير محدد',
                      ),
                      _detail(
                        'معرّف الخدمة',
                        data['serviceId']?.toString() ?? 'غير محدد',
                      ),
                      _detail(
                        'معرّف المناسبة',
                        data['eventId']?.toString() ?? 'غير محدد',
                      ),
                      _detail(
                        'تاريخ الحجز',
                        date == null
                            ? 'غير محدد'
                            : DateFormat('yyyy/MM/dd').format(date),
                      ),
                      _detail(
                        'السعر الإجمالي',
                        '${price.toStringAsFixed(2)} ر.س',
                      ),
                      _detail(
                        'الملاحظات',
                        notes.trim().isEmpty ? 'لا توجد ملاحظات' : notes,
                      ),
                      _detail('الحالة', _statusLabel(status)),
                      _FinancialSummary(booking: booking),

                      if (status == 'pending') ...[
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed:
                              _updating ||
                                  !booking.hasFinancialSnapshot ||
                                  booking.totalAmount <= 0 ||
                                  booking.paidAmount != 0 ||
                                  booking.remainingAmount !=
                                      booking.totalAmount ||
                                  booking.paymentStatus != 'unpaid'
                              ? null
                              : () => _updateStatus('awaiting_payment'),
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('قبول الحجز'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _updating
                              ? null
                              : () => _updateStatus('rejected'),
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('رفض الحجز'),
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _FinancialSummary extends StatelessWidget {
  const _FinancialSummary({required this.booking});

  final BookingModel booking;

  bool get _valid {
    if (!booking.hasFinancialSnapshot ||
        booking.totalAmount <= 0 ||
        booking.paidAmount < 0 ||
        booking.paidAmount > booking.totalAmount ||
        booking.remainingAmount != booking.totalAmount - booking.paidAmount) {
      return false;
    }

    final expectedStatus = booking.paidAmount == 0
        ? 'unpaid'
        : booking.remainingAmount == 0
        ? 'paid'
        : 'partially_paid';

    return booking.paymentStatus == expectedStatus;
  }

  Widget _row(
    String label,
    String value, {
    Color color = AppColors.textPrimary,
  }) {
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
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_valid) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'تفاصيل الدفع غير متاحة لهذا الحجز.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      );
    }

    final progress = booking.paidAmount / booking.totalAmount;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'تفاصيل الدفع',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 10),

          _row('حالة الدفع', paymentStatusLabel(booking.paymentStatus)),

          const Divider(),

          _row('إجمالي الحجز', sar(booking.totalAmount)),

          _row(
            'المبلغ المدفوع',
            sar(booking.paidAmount),
            color: AppColors.success,
          ),

          _row('المبلغ المتبقي', sar(booking.remainingAmount)),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.white,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.success,
              ),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'تم دفع ${(progress * 100).toStringAsFixed(0)}%',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),

          if (booking.depositEnabled &&
              booking.depositAmount > 0 &&
              booking.depositAmount < booking.totalAmount) ...[
            const Divider(),
            _row(
              'العربون (${booking.depositPercentage}%)',
              sar(booking.depositAmount),
            ),
          ],

          if (booking.status == 'awaiting_payment') ...[
            const SizedBox(height: 12),
            const Text(
              'بانتظار إتمام العميل للدفع.',
              style: TextStyle(color: Color(0xFFAA741F), fontSize: 12),
            ),
          ],

          if (booking.isFullyPaid) ...[
            const SizedBox(height: 12),
            const Text(
              'تم سداد كامل قيمة الحجز.',
              style: TextStyle(color: AppColors.success, fontSize: 12),
            ),
          ],

          const SizedBox(height: 12),

          const Text(
            'مدفوعات تجريبية لا تمثل تحويلات مالية حقيقية.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
