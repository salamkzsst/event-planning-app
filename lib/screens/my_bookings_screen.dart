import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../services/booking_service.dart';
import '../services/review_service.dart';
import 'add_review_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_colors.dart';
import '../widgets/payment_booking_card.dart';
import 'payments/payment_checkout_screen.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  static const Color peach = AppColors.primary;
  static const Color background = AppColors.background;
  static const Color cardColor = AppColors.accent;
  static const Color textColor = AppColors.textPrimary;

  final BookingService _bookingService = BookingService();
  final ReviewService _reviewService = ReviewService();

  late Stream<List<BookingModel>> _bookingsStream;

  String? _cancellingBookingId;
  String? _openingReviewId;
  String? _openingPaymentId;

  late final String? _uid;

  bool get _sameUser =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  bool get _actionBusy =>
      _openingPaymentId != null ||
      _cancellingBookingId != null ||
      _openingReviewId != null;

  final Map<String, bool> _reviewStatus = {};

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid;
    _loadBookings();
  }

  void _loadBookings() {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null || !_sameUser) {
      _bookingsStream = Stream.value(<BookingModel>[]);
    } else {
      _bookingsStream = _bookingService.getCustomerBookings(userId);
    }
  }

  void _refreshBookings() {
    setState(() {
      _reviewStatus.clear();
      _loadBookings();
    });
  }

  String _normalizeStatus(String status) {
    return status.trim().toLowerCase();
  }

  String _statusLabel(String status) {
    switch (_normalizeStatus(status)) {
      case 'pending':
        return 'قيد الانتظار';

      case 'awaiting_payment':
        return 'بانتظار الدفع';

      case 'accepted':
        return 'تم قبول الحجز';

      case 'confirmed':
        return 'حجز مؤكد';

      case 'rejected':
        return 'مرفوض';

      case 'cancelled':
      case 'canceled':
        return 'ملغى';

      case 'completed':
        return 'مكتمل';

      default:
        return 'غير معروف';
    }
  }

  Color _statusColor(String status) {
    switch (_normalizeStatus(status)) {
      case 'pending':
        return const Color(0xFFD48B39);

      case 'awaiting_payment':
        return const Color(0xFFAA741F);

      case 'accepted':
      case 'confirmed':
        return AppColors.success;

      case 'rejected':
        return const Color(0xFFC64D4D);

      case 'cancelled':
      case 'canceled':
        return Colors.grey;

      case 'completed':
        return const Color(0xFF3868A8);

      default:
        return textColor;
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool _canReview(BookingModel booking) {
    final status = _normalizeStatus(booking.status);

    return _sameUser &&
        booking.customerId == _uid &&
        status == 'confirmed' &&
        !booking.bookingDate.isAfter(DateTime.now());
  }

  Future<void> _openReview(BookingModel booking) async {
    if (_actionBusy || !_sameUser) return;

    if (!_canReview(booking)) {
      _showMessage('هذا الحجز غير مؤهل للتقييم حاليًا');
      return;
    }

    setState(() {
      _openingReviewId = booking.id;
    });

    try {
      final currentBooking = await _bookingService.getBookingById(booking.id);

      if (!mounted) return;

      final userId = FirebaseAuth.instance.currentUser?.uid;

      if (currentBooking == null ||
          userId == null ||
          currentBooking.customerId != userId ||
          !_canReview(currentBooking)) {
        _showMessage('هذا الحجز غير مؤهل للتقييم');
        return;
      }

      final alreadyReviewed = await _reviewService.hasReviewed(booking.id);

      if (!mounted) return;

      if (!_sameUser) return;

      if (alreadyReviewed) {
        setState(() {
          _reviewStatus[booking.id] = true;
        });

        _showMessage('سبق لك تقييم هذا الحجز');
        return;
      }

      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => AddReviewScreen(bookingId: booking.id),
        ),
      );

      if (!mounted) return;

      if (result == true) {
        setState(() {
          _reviewStatus[booking.id] = true;
        });

        _showMessage('شكرًا لك، تم حفظ تقييمك بنجاح');
      }
    } catch (error) {
      _showMessage('تعذر فتح التقييم: $error');
    } finally {
      if (mounted) {
        setState(() {
          _openingReviewId = null;
        });
      }
    }
  }

  Future<void> _cancelBooking(BookingModel booking) async {
    if (_actionBusy ||
        !_sameUser ||
        booking.customerId != _uid ||
        !booking.canCancel) {
      return;
    }

    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء طلب الحجز'),
        content: const Text('هل أنتِ متأكدة من رغبتك في إلغاء هذا الطلب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('تراجع'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'تأكيد الإلغاء',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (shouldCancel != true || !mounted || !_sameUser || _actionBusy) {
      return;
    }

    setState(() {
      _cancellingBookingId = booking.id;
    });

    try {
      final currentBooking = await _bookingService.getBookingById(booking.id);

      if (!mounted || !_sameUser) return;

      if (currentBooking == null) {
        _showMessage('طلب الحجز غير موجود');
        return;
      }

      final userId = FirebaseAuth.instance.currentUser?.uid;

      if (userId == null || currentBooking.customerId != userId) {
        _showMessage('ليس لديك صلاحية إلغاء هذا الحجز');
        return;
      }

      if (!currentBooking.canCancel) {
        _showMessage('لا يمكن إلغاء هذا الطلب بعد تغير حالته');
        return;
      }

      await _bookingService.cancelBooking(booking.id);

      _showMessage('تم إلغاء طلب الحجز بنجاح');
    } catch (error) {
      _showMessage('تعذر إلغاء الحجز: $error');
    } finally {
      if (mounted) {
        setState(() {
          _cancellingBookingId = null;
        });
      }
    }
  }

  Widget _reviewButton(BookingModel booking) {
    if (!_canReview(booking)) {
      return const SizedBox.shrink();
    }

    final isOpening = _openingReviewId == booking.id;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: FutureBuilder<bool>(
        future: _reviewStatus.containsKey(booking.id)
            ? Future.value(_reviewStatus[booking.id]!)
            : _reviewService.hasReviewed(booking.id),
        builder: (context, snapshot) {
          final isLoading =
              snapshot.connectionState == ConnectionState.waiting || isOpening;

          final hasReviewed = snapshot.data ?? false;

          if (snapshot.hasData && !_reviewStatus.containsKey(booking.id)) {
            // The Firestore result is displayed directly.
            // No state mutation is needed during build.
          }

          if (snapshot.hasError) {
            return SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _refreshBookings,
                icon: const Icon(Icons.refresh),
                label: const Text('تعذر التحقق من التقييم - إعادة المحاولة'),
              ),
            );
          }

          return SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: isLoading || hasReviewed || _actionBusy
                  ? null
                  : () => _openReview(booking),
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      hasReviewed
                          ? Icons.check_circle_outline
                          : Icons.star_outline,
                    ),
              label: Text(
                isLoading
                    ? 'جارٍ التحقق...'
                    : hasReviewed
                    ? 'تم تقييم الخدمة'
                    : 'تقييم الخدمة',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: peach,
                foregroundColor: textColor,
                disabledBackgroundColor: cardColor,
                disabledForegroundColor: textColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // Payment integration
  // ==========================================

  bool _validFinancialData(BookingModel booking) {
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

  Future<String> _readPaymentName(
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
      final document = await FirebaseFirestore.instance
          .collection(collection)
          .doc(id)
          .get();

      if (!_sameUser) return fallback;

      final value = document.data()?[field]?.toString().trim() ?? '';

      return value.isEmpty ? fallback : value;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _openPayment(BookingModel booking) async {
    if (_actionBusy ||
        !_sameUser ||
        booking.customerId != _uid ||
        !_validFinancialData(booking) ||
        !booking.canMakePayment) {
      return;
    }

    setState(() {
      _openingPaymentId = booking.id;
    });

    try {
      final currentBooking = await _bookingService.getBookingById(booking.id);

      if (!mounted || !_sameUser) return;

      if (currentBooking == null ||
          currentBooking.customerId != _uid ||
          !_validFinancialData(currentBooking) ||
          !currentBooking.canMakePayment) {
        _showMessage(
          'لم يعد هذا الحجز مؤهلًا للدفع. '
          'يرجى تحديث الحجوزات.',
        );

        _refreshBookings();
        return;
      }

      final names = await Future.wait<String>([
        _readPaymentName(
          'services',
          currentBooking.serviceId,
          'name',
          'الخدمة المحجوزة',
        ),
        _readPaymentName(
          'vendors',
          currentBooking.vendorId,
          'businessName',
          'مزود الخدمة',
        ),
      ]);

      if (!mounted || !_sameUser) return;

      final paymentBooking = PaymentBookingData(
        id: currentBooking.id,
        serviceId: currentBooking.serviceId,
        vendorId: currentBooking.vendorId,
        service: names[0],
        vendor: names[1],
        status: currentBooking.status,
        paymentStatus: currentBooking.paymentStatus,
        totalHalalas: currentBooking.totalAmount,
        paidHalalas: currentBooking.paidAmount,
        depositEnabled: currentBooking.depositEnabled,
        depositPercent: currentBooking.depositPercentage,
      );

      if (!paymentBooking.canPay) {
        _showMessage('لا توجد طريقة دفع متاحة لهذا الحجز.');
        return;
      }

      final result = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PaymentCheckoutScreen(bookings: [paymentBooking]),
        ),
      );

      if (!mounted || !_sameUser) return;

      _refreshBookings();

      if (result == true) {
        _showMessage('تم تسجيل الدفع التجريبي بنجاح.');
      }
    } catch (_) {
      if (!mounted || !_sameUser) return;

      _showMessage('تعذر فتح صفحة الدفع. يرجى إعادة المحاولة.');
    } finally {
      if (mounted) {
        setState(() {
          _openingPaymentId = null;
        });
      }
    }
  }

  Widget _financialRow(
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentSummary(BookingModel booking) {
    if (!_validFinancialData(booking)) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'تفاصيل الدفع الإلكتروني غير متاحة لهذا الحجز.',
          style: TextStyle(
            fontSize: 12,
            height: 1.6,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    final progress = booking.paidAmount / booking.totalAmount;

    final statusColor = booking.isFullyPaid
        ? AppColors.success
        : booking.isPartiallyPaid
        ? const Color(0xFFAA741F)
        : AppColors.textSecondary;

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.textPrimary,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تفاصيل الدفع',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          _financialRow(
            'حالة الدفع',
            paymentStatusLabel(booking.paymentStatus),
            color: statusColor,
          ),

          const Divider(height: 22),

          _financialRow('إجمالي قيمة الحجز', sar(booking.totalAmount)),

          _financialRow(
            'المبلغ المدفوع',
            sar(booking.paidAmount),
            color: AppColors.success,
          ),

          _financialRow('المبلغ المتبقي', sar(booking.remainingAmount)),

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

          const SizedBox(height: 6),

          Text(
            'تم دفع ${(progress * 100).toStringAsFixed(0)}%',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),

          if (booking.canPayDeposit) ...[
            const Divider(height: 24),

            _financialRow(
              'العربون (${booking.depositPercentage}%)',
              sar(booking.depositAmount),
            ),

            const Text(
              'يمكنك دفع العربون أو كامل المبلغ.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],

          if (booking.isFullyPaid) ...[
            const SizedBox(height: 12),

            const Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تم سداد كامل قيمة الحجز.',
                    style: TextStyle(fontSize: 12, color: AppColors.success),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 10),

          const Text(
            'المبالغ المسجلة ضمن نظام الدفع التجريبي.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _paymentButton(BookingModel booking) {
    if (!_sameUser ||
        booking.customerId != _uid ||
        !_validFinancialData(booking) ||
        !booking.canMakePayment) {
      return const SizedBox.shrink();
    }

    final isOpening = _openingPaymentId == booking.id;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: _actionBusy ? null : () => _openPayment(booking),

          icon: isOpening
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.account_balance_wallet_outlined),

          label: Text(
            isOpening
                ? 'جارٍ فتح الدفع...'
                : booking.canPayRemaining
                ? 'دفع المبلغ المتبقي'
                : 'متابعة الدفع',
          ),

          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bookingCard(BookingModel booking) {
    final canCancel =
        _sameUser && booking.customerId == _uid && booking.canCancel;

    final isCancelling = _cancellingBookingId == booking.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.event_available_outlined,
                  color: peach,
                  size: 28,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Text(
                  'طلب حجز خدمة',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _statusColor(booking.status).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(booking.status),
                  style: TextStyle(
                    color: _statusColor(booking.status),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          _infoRow(
            Icons.calendar_month_outlined,
            'تاريخ الخدمة',
            _formatDate(booking.bookingDate),
          ),

          const SizedBox(height: 13),

          _infoRow(
            Icons.payments_outlined,
            'السعر',
            '${booking.totalPrice.toStringAsFixed(2)} ر.س',
          ),

          const SizedBox(height: 13),

          _infoRow(
            Icons.access_time_rounded,
            'تاريخ إرسال الطلب',
            _formatDate(booking.createdAt),
          ),

          if (booking.notes.trim().isNotEmpty) ...[
            const Divider(height: 30),

            const Text(
              'ملاحظات الطلب',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              booking.notes,
              style: const TextStyle(
                fontSize: 14,
                height: 1.7,
                color: Colors.black87,
              ),
            ),
          ],

          _paymentSummary(booking),

          _paymentButton(booking),

          if (canCancel) ...[
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _actionBusy ? null : () => _cancelBooking(booking),
                icon: isCancelling
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cancel_outlined),
                label: Text(
                  isCancelling ? 'جارٍ إلغاء الطلب...' : 'إلغاء طلب الحجز',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC64D4D),
                  side: const BorderSide(color: Color(0xFFE7A4A4)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],

          _reviewButton(booking),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: peach, size: 22),

        const SizedBox(width: 10),

        Text(
          '$title: ',
          style: const TextStyle(color: Colors.grey, fontSize: 14),
        ),

        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: textColor,
          centerTitle: true,
          title: const Text(
            'حجوزاتي',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث الحجوزات',
              onPressed: _refreshBookings,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),

        body: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            if (!_sameUser) {
              return const Center(
                child: Text('يرجى تسجيل الدخول بالحساب الصحيح.'),
              );
            }

            return StreamBuilder<List<BookingModel>>(
              stream: _bookingsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: peach),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.redAccent,
                            size: 42,
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'تعذر تحميل الحجوزات',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 12),

                          SelectableText(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.redAccent,
                            ),
                          ),

                          const SizedBox(height: 14),

                          ElevatedButton(
                            onPressed: _refreshBookings,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final bookings = (snapshot.data ?? <BookingModel>[])
                    .where((booking) => booking.customerId == _uid)
                    .toList();

                if (bookings.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 65,
                            color: peach,
                          ),

                          SizedBox(height: 16),

                          Text(
                            'لا توجد حجوزات حتى الآن',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),

                          SizedBox(height: 8),

                          Text(
                            'استكشفي الخدمات وابدئي أول حجز لكِ',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: bookings.length,
                  itemBuilder: (context, index) {
                    return _bookingCard(bookings[index]);
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
