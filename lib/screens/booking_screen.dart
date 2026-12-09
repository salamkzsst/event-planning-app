import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../models/event_model.dart';
import '../models/service_model.dart';
import '../services/booking_service.dart';
import '../services/event_service.dart';
import '../theme/app_colors.dart';

class BookingScreen extends StatefulWidget {
  final ServiceModel service;

  const BookingScreen({super.key, required this.service});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final EventService _eventService = EventService();
  final BookingService _bookingService = BookingService();
  final TextEditingController _notesController = TextEditingController();

  List<EventModel> _events = [];
  String? _selectedEventId;
  DateTime? _selectedDate;

  bool _loadingEvents = true;
  bool _submitting = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      setState(() {
        _loadingEvents = false;
        _loadError = 'يرجى تسجيل الدخول أولًا';
      });
      return;
    }

    setState(() {
      _loadingEvents = true;
      _loadError = null;
    });

    try {
      final events = await _eventService.getEvents(userId);

      if (!mounted) return;

      setState(() {
        _events = events;
        _loadingEvents = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingEvents = false;
        _loadError = 'تعذر تحميل المناسبات: $e';
      });
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? today,
      firstDate: today,
      lastDate: DateTime(now.year + 5),
      helpText: 'اختاري تاريخ الخدمة',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
    );

    if (pickedDate != null && mounted) {
      setState(() {
        _selectedDate = pickedDate;
      });
    }
  }

  Future<void> _submitBooking() async {
    if (_submitting) return;

    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    if (_selectedEventId == null) {
      _showMessage('اختاري المناسبة أولًا');
      return;
    }

    if (_selectedDate == null) {
      _showMessage('اختاري تاريخ الخدمة');
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final now = DateTime.now().toUtc();

      final booking = BookingModel(
        id: '',
        customerId: userId,
        vendorId: widget.service.vendorId,
        serviceId: widget.service.id,
        eventId: _selectedEventId!,
        bookingDate: _selectedDate!,
        status: 'pending',
        notes: _notesController.text.trim(),
        totalPrice: widget.service.price.toDouble(),
        createdAt: now,
        updatedAt: now,
      );

      await _bookingService.createBooking(booking);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إرسال طلب الحجز بنجاح، بانتظار موافقة مقدم الخدمة'),
        ),
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _showMessage('تعذر إرسال طلب الحجز: $e');
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _serviceSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'الخدمة المطلوبة',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            widget.service.name,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${widget.service.price} ر.س',
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventSelector() {
    if (_loadingEvents) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_loadError!, style: const TextStyle(color: Colors.red)),
          TextButton(
            onPressed: _loadEvents,
            child: const Text('إعادة المحاولة'),
          ),
        ],
      );
    }

    if (_events.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'ما عندك مناسبات حاليًا. أنشئي مناسبة أولًا من صفحة مناسباتي، ثم ارجعي لطلب الحجز.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.6),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: _selectedEventId,
      isExpanded: true,
      decoration: InputDecoration(
        hintText: 'اختاري المناسبة',
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
      items: _events.map((event) {
        return DropdownMenuItem<String>(
          value: event.id,
          child: Text(event.name, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedEventId = value;
        });
      },
    );
  }

  Widget _dateSelector() {
    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_outlined, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _selectedDate == null
                    ? 'اختاري تاريخ الخدمة'
                    : _formatDate(_selectedDate!),
                style: TextStyle(
                  color: _selectedDate == null
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                  fontSize: 15,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.primary,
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
          title: const Text(
            'طلب حجز خدمة',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          centerTitle: true,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _serviceSummary(),
                const SizedBox(height: 28),

                _sectionTitle('اختاري المناسبة'),
                _eventSelector(),
                const SizedBox(height: 25),

                _sectionTitle('تاريخ الخدمة'),
                _dateSelector(),
                const SizedBox(height: 25),

                _sectionTitle('ملاحظات إضافية'),
                TextField(
                  controller: _notesController,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: 'اكتبي أي تفاصيل أو طلبات خاصة بمناسبتك...',
                    filled: true,
                    fillColor: AppColors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'إرسال الطلب لا يعني تأكيد الحجز. '
                          'سيبقى الطلب قيد الانتظار حتى يوافق مقدم الخدمة.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _submitting || _loadingEvents || _events.isEmpty
                        ? null
                        : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'إرسال طلب الحجز',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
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
