import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../theme/app_colors.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();

  bool _markingAll = false;
  final Set<String> _processingIds = {};

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _markAsRead(String notificationId) async {
    if (_processingIds.contains(notificationId)) return;

    setState(() {
      _processingIds.add(notificationId);
    });

    try {
      await _notificationService.markAsRead(notificationId);
    } catch (e) {
      _showMessage('تعذر تحديث الإشعار: $e');
    } finally {
      if (mounted) {
        setState(() {
          _processingIds.remove(notificationId);
        });
      }
    }
  }

  Future<void> _markAllAsRead() async {
    final userId = _userId;

    if (userId == null || _markingAll) return;

    setState(() {
      _markingAll = true;
    });

    try {
      await _notificationService.markAllAsRead(userId);
      _showMessage('تم تحديد جميع الإشعارات كمقروءة');
    } catch (e) {
      _showMessage('تعذر تحديث الإشعارات: $e');
    } finally {
      if (mounted) {
        setState(() {
          _markingAll = false;
        });
      }
    }
  }

  Future<void> _deleteNotification(String notificationId, String title) async {
    if (_processingIds.contains(notificationId)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('حذف الإشعار'),
            content: Text('هل أنتِ متأكدة من حذف إشعار "$title"؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _processingIds.add(notificationId);
    });

    try {
      await _notificationService.deleteNotification(notificationId);

      _showMessage('تم حذف الإشعار');
    } catch (e) {
      _showMessage('تعذر حذف الإشعار: $e');
    } finally {
      if (mounted) {
        setState(() {
          _processingIds.remove(notificationId);
        });
      }
    }
  }

  String _formatDate(dynamic value) {
    DateTime? date;

    if (value is Timestamp) {
      date = value.toDate();
    } else if (value is DateTime) {
      date = value;
    }

    if (date == null) return '';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year;

    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day/$month/$year - $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('الإشعارات'),
          centerTitle: true,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
        ),
        body: userId == null
            ? _messageView(
                'يجب تسجيل الدخول لعرض الإشعارات',
                Icons.lock_outline,
              )
            : StreamBuilder<List<Map<String, dynamic>>>(
                stream: _notificationService.getUserNotifications(userId),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _messageView(
                      'تعذر تحميل الإشعارات:\n${snapshot.error}',
                      Icons.error_outline,
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    );
                  }

                  final notifications = snapshot.data!;

                  if (notifications.isEmpty) {
                    return _messageView(
                      'ما عندك إشعارات حتى الآن',
                      Icons.notifications_none_rounded,
                    );
                  }

                  final unreadCount = notifications
                      .where((notification) => notification['isRead'] != true)
                      .length;

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              unreadCount == 0
                                  ? 'جميع الإشعارات مقروءة'
                                  : 'لديك $unreadCount إشعارات غير مقروءة',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      if (unreadCount > 0)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _markingAll ? null : _markAllAsRead,
                            icon: const Icon(Icons.done_all_rounded),
                            label: Text(
                              _markingAll
                                  ? 'جارٍ التحديث...'
                                  : 'تحديد الكل كمقروء',
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                            ),
                          ),
                        ),

                      const SizedBox(height: 12),

                      ...notifications.map(
                        (notification) => _notificationCard(notification),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _notificationCard(Map<String, dynamic> notification) {
    final id = notification['id'] as String? ?? '';
    final title = notification['title'] as String? ?? 'إشعار جديد';
    final body = notification['body'] as String? ?? '';
    final isRead = notification['isRead'] == true;
    final isProcessing = _processingIds.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: isRead ? AppColors.white : AppColors.accent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isRead || isProcessing || id.isEmpty
            ? null
            : () => _markAsRead(id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isRead
                      ? Icons.notifications_none_rounded
                      : Icons.notifications_active_outlined,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: isRead
                                  ? FontWeight.w500
                                  : FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (!isRead)
                          const Icon(
                            Icons.circle,
                            color: AppColors.primary,
                            size: 9,
                          ),
                      ],
                    ),

                    const SizedBox(height: 7),

                    Text(
                      body,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      _formatDate(notification['createdAt']),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              IconButton(
                tooltip: 'حذف الإشعار',
                onPressed: isProcessing || id.isEmpty
                    ? null
                    : () => _deleteNotification(id, title),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageView(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 65, color: AppColors.primary),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
