import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/event_model.dart';
import '../services/event_service.dart';
import '../theme/app_colors.dart';
import 'create_event_screen.dart';
import 'event_details_screen.dart';

class MyEventsScreen extends StatefulWidget {
  const MyEventsScreen({super.key});

  @override
  State<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends State<MyEventsScreen> {
  final EventService _eventService = EventService();

  late Future<List<EventModel>> _eventsFuture;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  void _loadEvents() {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      _eventsFuture = Future.value(<EventModel>[]);
      return;
    }

    _eventsFuture = _eventService.getEvents(userId);
  }

  Future<void> _refreshEvents() async {
    setState(_loadEvents);

    try {
      await _eventsFuture;
    } catch (_) {
      // FutureBuilder handles errors.
    }
  }

  String _formatDate(DateTime date) {
    final year = date.year;
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year/$month/$day';
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'planning':
        return 'قيد التخطيط';
      case 'confirmed':
        return 'مؤكدة';
      case 'completed':
        return 'مكتملة';
      case 'cancelled':
        return 'ملغاة';
      default:
        return status.isEmpty ? 'غير محددة' : status;
    }
  }

  Future<void> _openCreateEvent() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (context) => const CreateEventScreen()),
    );

    if (!mounted) return;

    if (created == true) {
      await _refreshEvents();
    }
  }

  // تحديث قائمة المناسبات بعد الرجوع من التفاصيل.
  Future<void> _openEventDetails(EventModel event) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => EventDetailsScreen(event: event)),
    );

    if (!mounted) return;

    await _refreshEvents();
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
          title: const Text(
            'مناسباتي',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث المناسبات',
              onPressed: _refreshEvents,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: FutureBuilder<List<EventModel>>(
          future: _eventsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snapshot.hasError) {
              return _emptyView(
                icon: Icons.error_outline_rounded,
                title: 'تعذر تحميل المناسبات',
                description: 'تأكدي من اتصال الإنترنت وحاولي مرة أخرى.',
                showRetry: true,
              );
            }

            final events = List<EventModel>.from(
              snapshot.data ?? <EventModel>[],
            );

            events.sort((a, b) => a.date.compareTo(b.date));

            if (events.isEmpty) {
              return _emptyView(
                icon: Icons.event_note_outlined,
                title: 'ما عندك مناسبات حاليًا',
                description:
                    'ابدئي بالتخطيط لمناسبتك الأولى، '
                    'واجمعي تفاصيلها في مكان واحد.',
              );
            }

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refreshEvents,
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: events.length,
                itemBuilder: (context, index) {
                  return _eventCard(events[index]);
                },
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: _openCreateEvent,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'مناسبة جديدة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _emptyView({
    required IconData icon,
    required String title,
    required String description,
    bool showRetry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Icon(icon, color: AppColors.primary, size: 56),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.7,
                color: AppColors.textSecondary,
              ),
            ),
            if (showRetry) ...[
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _refreshEvents,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _eventCard(EventModel event) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: () => _openEventDetails(event),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.celebration_outlined,
                        color: AppColors.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        event.name.isEmpty ? 'مناسبة بدون اسم' : event.name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_left_rounded,
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _infoRow(
                  Icons.category_outlined,
                  'نوع المناسبة',
                  event.eventType,
                ),
                const SizedBox(height: 12),
                _infoRow(
                  Icons.calendar_month_outlined,
                  'التاريخ',
                  _formatDate(event.date),
                ),
                const SizedBox(height: 12),
                _infoRow(Icons.location_on_outlined, 'الموقع', event.location),
                const SizedBox(height: 12),
                _infoRow(
                  Icons.groups_outlined,
                  'عدد الضيوف',
                  '${event.guestCount}',
                ),
                const SizedBox(height: 12),
                _infoRow(
                  Icons.info_outline_rounded,
                  'الحالة',
                  _statusLabel(event.status),
                ),
                const Divider(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'الميزانية',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${event.budget.toStringAsFixed(0)} ر.س',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 21),
        const SizedBox(width: 9),
        Text(
          '$label: ',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? 'غير محدد' : value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
