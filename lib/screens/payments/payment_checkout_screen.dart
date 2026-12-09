import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/payment_request_model.dart';
import '../../services/payment_service.dart';
import '../../services/payment_calculator.dart';
import '../../theme/app_colors.dart';
import '../../widgets/payment_booking_card.dart';
import 'payment_result_screen.dart';

class PaymentCheckoutScreen extends StatefulWidget {
  final List<PaymentBookingData> bookings;

  const PaymentCheckoutScreen({super.key, required this.bookings});

  @override
  State<PaymentCheckoutScreen> createState() => _PaymentCheckoutScreenState();
}

class _PaymentCheckoutScreenState extends State<PaymentCheckoutScreen> {
  final PaymentService _paymentService = PaymentService();

  final Map<String, String> _paymentTypes = {};

  late final String? _uid;

  late final List<PaymentBookingData> _bookings;

  PaymentRequestModel? _pendingRequest;

  Map<String, dynamic>? _confirmedQuote;

  bool _loadingQuote = false;
  bool _processing = false;
  bool _uncertainResult = false;
  bool _completed = false;

  String? _error;

  @override
  void initState() {
    super.initState();

    _uid = FirebaseAuth.instance.currentUser?.uid;

    final seen = <String>{};

    _bookings = List.unmodifiable(
      widget.bookings.where(
        (booking) => booking.canPay && seen.add(booking.id),
      ),
    );

    for (final booking in _bookings) {
      final type = booking.defaultPaymentType;

      if (type != null) {
        _paymentTypes[booking.id] = type;
      }
    }
  }

  bool get _sameUser =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  bool get _busy => _loadingQuote || _processing;

  bool get _locked => _busy || _uncertainResult || _completed;

  bool get _validSelection =>
      _sameUser &&
      _bookings.isNotEmpty &&
      _bookings.length <= 50 &&
      _bookings.length == widget.bookings.length &&
      _bookings.every(
        (booking) =>
            booking.availablePaymentTypes.contains(_paymentTypes[booking.id]),
      );

  // ==========================================
  // Calculate amounts
  // ==========================================

  int _amountFor(PaymentBookingData booking) {
    final type = _paymentTypes[booking.id];

    if (type == null) return 0;

    try {
      return booking.amountDue(type);
    } on PaymentCalculationException {
      return 0;
    }
  }

  int get _totalAmount {
    return _bookings.fold<int>(
      0,
      (accumulator, booking) => accumulator + _amountFor(booking),
    );
  }

  int get _remainingAfterPayment {
    return _bookings.fold<int>(
      0,
      (accumulator, booking) =>
          accumulator + booking.remaining - _amountFor(booking),
    );
  }

  // ==========================================
  // Select payment type
  // ==========================================

  void _changePaymentType(PaymentBookingData booking, String type) {
    if (_locked || !booking.availablePaymentTypes.contains(type)) {
      return;
    }

    setState(() {
      _paymentTypes[booking.id] = type;

      _pendingRequest = null;
      _confirmedQuote = null;
      _error = null;
    });
  }

  // ==========================================
  // Create payment request
  // ==========================================

  PaymentRequestModel _createRequest() {
    return PaymentRequestModel(
      idempotencyKey: PaymentService.generateIdempotencyKey(),

      items: _bookings.map((booking) {
        return PaymentRequestItemModel(
          bookingId: booking.id,
          paymentType: _paymentTypes[booking.id]!,
        );
      }).toList(),
    );
  }

  // ==========================================
  // Validate server quote
  // ==========================================

  bool _validateQuote(Map<String, dynamic> quote) {
    if (quote['success'] != true ||
        quote['currency'] != 'SAR' ||
        quote['isTest'] != true ||
        quote['totalAmount'] is! int ||
        quote['totalAmount'] != _totalAmount) {
      return false;
    }

    final items = quote['items'];

    if (items is! List || items.length != _bookings.length) {
      return false;
    }

    final seen = <String>{};

    for (final item in items) {
      if (item is! Map) return false;

      final bookingId = item['bookingId'];

      if (bookingId is! String || !seen.add(bookingId)) {
        return false;
      }

      final matches = _bookings.where((booking) => booking.id == bookingId);

      if (matches.length != 1) {
        return false;
      }

      final booking = matches.first;

      if (item['paymentType'] != _paymentTypes[booking.id] ||
          item['vendorId'] != booking.vendorId ||
          item['serviceId'] != booking.serviceId ||
          item['amount'] != _amountFor(booking) ||
          item['totalAmount'] != booking.totalHalalas ||
          item['previousPaidAmount'] != booking.paidHalalas ||
          item['remainingAmount'] != booking.remaining - _amountFor(booking)) {
        return false;
      }
    }

    return true;
  }

  // ==========================================
  // Get authoritative quote
  // ==========================================

  Future<void> _requestQuote() async {
    if (_locked || !_validSelection) return;

    if (_totalAmount <= 0) {
      setState(() {
        _error = 'المبلغ المطلوب دفعه غير صالح.';
      });
      return;
    }

    final request = _pendingRequest ?? _createRequest();

    setState(() {
      _pendingRequest = request;
      _confirmedQuote = null;
      _loadingQuote = true;
      _error = null;
    });

    try {
      final quote = await _paymentService.getPaymentQuote(request);

      if (!mounted) return;

      if (!_sameUser) {
        throw const PaymentServiceException(
          'auth_changed',
          'Authenticated user changed.',
          userMessage: 'تغير الحساب الحالي.',
        );
      }

      if (!_validateQuote(quote)) {
        setState(() {
          _pendingRequest = null;

          _error =
              'تغيرت بيانات الحجز أو المبالغ. '
              'ارجعي إلى المدفوعات وحدثي البيانات.';
        });

        return;
      }

      setState(() {
        _confirmedQuote = quote;
      });
    } on PaymentServiceException catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.userMessage;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'تعذر التحقق من المبالغ المطلوبة.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loadingQuote = false;
        });
      }
    }
  }

  // ==========================================
  // Confirm payment
  // ==========================================

  Future<void> _confirmPayment() async {
    if (_busy ||
        _completed ||
        !_sameUser ||
        _pendingRequest == null ||
        _confirmedQuote == null) {
      return;
    }

    if (_uncertainResult) {
      await _processPayment();
      return;
    }

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تأكيد الدفع التجريبي'),

            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('هل تريدين تأكيد عملية الدفع؟'),

                const SizedBox(height: 16),

                Text(
                  'المبلغ: ${sar(_totalAmount)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                Text('عدد الحجوزات: ${_bookings.length}'),

                const SizedBox(height: 12),

                const Text(
                  'هذه عملية تجريبية، ولن يتم خصم '
                  'أي مبلغ مالي حقيقي.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('تراجع'),
              ),

              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textPrimary,
                ),
                child: const Text('تأكيد الدفع'),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || approved != true) return;

    await _processPayment();
  }

  // ==========================================
  // Process payment using Cloud Functions
  // ==========================================

  Future<void> _processPayment() async {
    final request = _pendingRequest;

    if (_busy ||
        _completed ||
        !_sameUser ||
        request == null ||
        _confirmedQuote == null) {
      return;
    }

    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final result = await _paymentService.processPayment(request);

      if (!mounted) return;

      if (!_sameUser) {
        throw const PaymentServiceException(
          'auth_changed',
          'Authenticated user changed.',
          userMessage: 'تغير الحساب الحالي.',
        );
      }

      if (result['totalAmount'] != _confirmedQuote!['totalAmount']) {
        throw const PaymentServiceException(
          'payment_unverified',
          'Payment amount differs from quote.',
          userMessage:
              'تعذر مطابقة مبلغ العملية. '
              'راجعي سجل المدفوعات.',
        );
      }

      setState(() {
        _processing = false;
        _uncertainResult = false;
        _completed = true;
      });

      await _showSuccess(result);
    } on PaymentServiceException catch (error) {
      if (!mounted) return;

      setState(() {
        // Preserve the original request and key.
        _uncertainResult = true;

        _error =
            '${error.userMessage}\n'
            'لم يتم إنشاء طلب دفع جديد. '
            'يمكن إعادة المحاولة بالمعرف نفسه '
            'أو مراجعة سجل المدفوعات.';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _uncertainResult = true;

        _error =
            'تعذر التحقق من نتيجة العملية. '
            'أعيدي المحاولة باستخدام الطلب نفسه.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // ==========================================
  // Temporary success dialog
  // Will be replaced in step 12.4
  // ==========================================

  Future<void> _showSuccess(Map<String, dynamic> result) async {
    if (!mounted || !_sameUser) return;

    final paymentId = result['paymentId'];

    final transactionId = result['transactionId'];

    final totalAmount = result['totalAmount'];

    final paymentMode = result['paymentMode'];

    if (paymentId is! String ||
        paymentId.trim().isEmpty ||
        transactionId is! String ||
        transactionId.trim().isEmpty ||
        totalAmount is! int ||
        totalAmount <= 0 ||
        paymentMode != (_bookings.length == 1 ? 'individual' : 'combined') ||
        result['isTest'] != true ||
        result['status'] != 'succeeded') {
      if (!mounted) return;

      setState(() {
        _error =
            'تعذر عرض نتيجة العملية. '
            'راجعي سجل المدفوعات للتحقق منها.';
      });

      return;
    }

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaymentResultScreen(
          paymentId: paymentId,
          transactionId: transactionId,
          totalAmount: totalAmount,
          bookingCount: _bookings.length,
          paymentMode: paymentMode as String,
          isTest: true,
        ),
      ),
    );

    if (!mounted) return;

    Navigator.of(context).pop(true);
  }

  // Payment option

  Widget _paymentOption(PaymentBookingData booking, String type) {
    final selected = _paymentTypes[booking.id] == type;

    final amount = booking.amountDue(type);

    final label = type == 'deposit'
        ? 'دفع العربون (${booking.depositPercent}%)'
        : paymentTypeLabel(type);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.accent : AppColors.white,

        borderRadius: BorderRadius.circular(12),

        child: InkWell(
          borderRadius: BorderRadius.circular(12),

          onTap: _locked ? null : () => _changePaymentType(booking, type),

          child: Container(
            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),

              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,

                width: selected ? 2 : 1,
              ),
            ),

            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,

                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Flexible(
                  child: Text(
                    sar(amount),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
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

  // ==========================================
  // Booking checkout card
  // ==========================================

  Widget _bookingSection(PaymentBookingData booking) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          PaymentBookingCard(booking: booking),

          const Text(
            'اختاري طريقة الدفع',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 12),

          for (final type in booking.availablePaymentTypes)
            _paymentOption(booking, type),

          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'المتبقي بعد الدفع',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),

                Flexible(
                  child: Text(
                    sar(booking.remaining - _amountFor(booking)),

                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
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
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(16),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.shield_outlined, color: AppColors.textPrimary, size: 30),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'بيئة دفع تجريبية',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'تُنفذ هذه العملية لأغراض اختبار '
                  'النظام فقط، دون خصم مبالغ حقيقية.',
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
  // Payment summary
  // ==========================================

  Widget _summaryRow(String label, int amount) {
    return Row(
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

        Flexible(
          child: Text(
            sar(amount),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summary() {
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
            'ملخص عملية الدفع',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 16),

          Text('عدد الحجوزات: ${_bookings.length}'),

          const SizedBox(height: 8),

          Text(
            _bookings.length == 1
                ? 'نوع العملية: دفع فردي'
                : 'نوع العملية: دفع مجمع',
          ),

          const Divider(height: 28),

          _summaryRow('إجمالي المطلوب دفعه', _totalAmount),

          const SizedBox(height: 12),

          _summaryRow('إجمالي المتبقي بعد الدفع', _remainingAfterPayment),

          if (_confirmedQuote != null && !_uncertainResult) ...[
            const SizedBox(height: 16),

            const Row(
              children: [
                Icon(
                  Icons.verified_outlined,
                  color: AppColors.success,
                  size: 20,
                ),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'تم التحقق من المبالغ بواسطة الخادم',
                    style: TextStyle(color: AppColors.success, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // Error message
  // ==========================================

  Widget _errorBox() {
    if (_error == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,

      margin: const EdgeInsets.only(top: 16),

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(12),
      ),

      child: Text(
        _error!,
        style: const TextStyle(
          color: AppColors.error,
          fontSize: 13,
          height: 1.6,
        ),
      ),
    );
  }

  // ==========================================
  // Bottom payment bar
  // ==========================================

  Widget _bottomBar() {
    final hasQuote = _confirmedQuote != null;

    final String buttonLabel;

    if (_processing) {
      buttonLabel = 'جارٍ تنفيذ الدفع...';
    } else if (_loadingQuote) {
      buttonLabel = 'جارٍ التحقق من المبالغ...';
    } else if (_completed) {
      buttonLabel = 'تم الدفع';
    } else if (_uncertainResult) {
      buttonLabel = 'إعادة محاولة الطلب نفسه';
    } else if (hasQuote) {
      buttonLabel = 'تأكيد الدفع التجريبي';
    } else {
      buttonLabel = 'التحقق من المبالغ';
    }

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
            const Text(
              'المبلغ المطلوب دفعه الآن',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),

            const SizedBox(height: 6),

            Text(
              sar(_totalAmount),
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              height: 54,

              child: ElevatedButton.icon(
                onPressed: _busy || _completed || !_validSelection
                    ? null
                    : hasQuote
                    ? _confirmPayment
                    : _requestQuote,

                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.textPrimary,
                        ),
                      )
                    : const Icon(Icons.lock_outline),

                label: Text(buttonLabel),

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
  // Main screen
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),

      builder: (context, snapshot) {
        return PopScope(
          canPop: !_busy,

          child: Directionality(
            textDirection: TextDirection.rtl,

            child: Scaffold(
              backgroundColor: AppColors.background,

              appBar: AppBar(
                backgroundColor: AppColors.background,

                foregroundColor: AppColors.textPrimary,

                centerTitle: true,

                title: const Text(
                  'إتمام الدفع',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),

              body: !_validSelection
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),

                        child: Text(
                          'الحجوزات المحددة غير صالحة '
                          'للدفع حاليًا. يرجى العودة '
                          'وتحديث المدفوعات.',

                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(18),

                      children: [
                        _testNotice(),

                        const SizedBox(height: 22),

                        Text(
                          _bookings.length == 1
                              ? 'تفاصيل الحجز'
                              : 'الحجوزات المحددة',

                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),

                        const SizedBox(height: 16),

                        for (final booking in _bookings)
                          _bookingSection(booking),

                        _summary(),

                        _errorBox(),

                        const SizedBox(height: 20),
                      ],
                    ),

              bottomNavigationBar: _validSelection ? _bottomBar() : null,
            ),
          ),
        );
      },
    );
  }
}
