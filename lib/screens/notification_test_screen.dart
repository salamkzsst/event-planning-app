import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/notification_service.dart';

class NotificationTestScreen extends StatefulWidget {
  const NotificationTestScreen({super.key});

  @override
  State<NotificationTestScreen> createState() => _NotificationTestScreenState();
}

class _NotificationTestScreenState extends State<NotificationTestScreen> {
  final NotificationService _notificationService = NotificationService();

  bool _isLoading = false;
  String _result = '';

  Future<void> _testNotifications() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _result = 'Testing notifications...';
    });

    String? testNotificationId;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      final userId = user.uid;

      // 1. Create a test notification.
      testNotificationId = await _notificationService.createNotification(
        userId: userId,
        title: 'Test Notification',
        body: 'Testing Event Planner notifications',
      );

      // 2. Retrieve the notification.
      final notifications = await _notificationService
          .getUserNotifications(userId)
          .first
          .timeout(const Duration(seconds: 20));

      final createdNotification = notifications.where(
        (notification) => notification['id'] == testNotificationId,
      );

      if (createdNotification.isEmpty) {
        throw Exception('Notification was not retrieved.');
      }

      if (createdNotification.first['isRead'] != false) {
        throw Exception('New notification should be unread.');
      }

      // 3. Mark the notification as read.
      await _notificationService.markAsRead(testNotificationId);

      final readNotifications = await _notificationService
          .getUserNotifications(userId)
          .first
          .timeout(const Duration(seconds: 20));

      final readNotification = readNotifications.firstWhere(
        (notification) => notification['id'] == testNotificationId,
      );

      if (readNotification['isRead'] != true) {
        throw Exception('Notification was not marked as read.');
      }

      // 4. Create another unread notification.
      final secondNotificationId = await _notificationService
          .createNotification(
            userId: userId,
            title: 'Second Test Notification',
            body: 'Testing mark all as read',
          );

      // 5. Mark all notifications as read.
      await _notificationService.markAllAsRead(userId);

      final allNotifications = await _notificationService
          .getUserNotifications(userId)
          .first
          .timeout(const Duration(seconds: 20));

      final unreadNotifications = allNotifications.where(
        (notification) => notification['isRead'] == false,
      );

      if (unreadNotifications.isNotEmpty) {
        throw Exception('Some notifications are still unread.');
      }

      // 6. Delete both test notifications.
      await _notificationService.deleteNotification(testNotificationId);

      await _notificationService.deleteNotification(secondNotificationId);

      final remainingNotifications = await _notificationService
          .getUserNotifications(userId)
          .first
          .timeout(const Duration(seconds: 20));

      final testNotificationsRemain = remainingNotifications.any(
        (notification) =>
            notification['id'] == testNotificationId ||
            notification['id'] == secondNotificationId,
      );

      if (testNotificationsRemain) {
        throw Exception('Test notifications were not deleted.');
      }

      if (!mounted) return;

      setState(() {
        _result = '''
SUCCESS!

1. Notification created successfully.
2. Notification retrieved successfully.
3. Notification marked as read.
4. All notifications marked as read.
5. Test notifications deleted successfully.

Notification Backend Test Completed!
''';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = 'FAILED!\n\n$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification Backend Test')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              size: 80,
              color: Color(0xFF767F9E),
            ),
            const SizedBox(height: 24),
            const Text(
              'Firebase Notification Test',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _testNotifications,
              child: _isLoading
                  ? const CircularProgressIndicator()
                  : const Text('Run Notification Test'),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(
                  _result,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
