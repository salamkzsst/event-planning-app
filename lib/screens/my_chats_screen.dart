import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/chat_model.dart';
import '../services/chat_service.dart';
import '../theme/app_colors.dart';
import 'chat_screen.dart';

class MyChatsScreen extends StatefulWidget {
  const MyChatsScreen({super.key});

  @override
  State<MyChatsScreen> createState() => _MyChatsScreenState();
}

class _MyChatsScreenState extends State<MyChatsScreen> {
  final ChatService _chatService = ChatService();

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  String _formatDate(DateTime? date) {
    if (date == null) return '';

    final now = DateTime.now();
    final isToday =
        now.year == date.year && now.month == date.month && now.day == date.day;

    if (isToday) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'م' : 'ص';
      return '$hour:$minute $period';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  void _openChat(ChatModel chat) {
    final userId = _userId;
    if (userId == null) return;

    final isCustomer = chat.customerId == userId;
    final receiverId = isCustomer ? chat.vendorId : chat.customerId;

    if (receiverId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بيانات الطرف الآخر غير متوفرة')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          chatId: chat.id,
          receiverId: receiverId,
          receiverName: isCustomer ? 'مقدم الخدمة' : 'العميل',
        ),
      ),
    );
  }

  Widget _chatCard(ChatModel chat) {
    final isCustomer = chat.customerId == _userId;

    return Card(
      color: AppColors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        leading: const CircleAvatar(
          radius: 27,
          backgroundColor: AppColors.accent,
          child: Icon(
            Icons.chat_bubble_outline_rounded,
            color: AppColors.primary,
            size: 26,
          ),
        ),
        title: Text(
          isCustomer ? 'مقدم الخدمة' : 'العميل',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            chat.lastMessage.trim().isEmpty
                ? 'ابدئي المحادثة الآن'
                : chat.lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _formatDate(chat.lastMessageAt),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            const Icon(Icons.chevron_left_rounded, color: AppColors.primary),
          ],
        ),
        onTap: () => _openChat(chat),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;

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
            'محادثاتي',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: userId == null
            ? const Center(child: Text('يرجى تسجيل الدخول أولًا'))
            : StreamBuilder<List<ChatModel>>(
                stream: _chatService.getUserChats(userId),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    debugPrint('MY CHATS ERROR: ${snapshot.error}');

                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            'تعذر تحميل المحادثات\n\n${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    );
                  }

                  final chats = snapshot.data!;

                  if (chats.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 70,
                            color: AppColors.primary,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'لا توجد محادثات بعد',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'تواصلي مع مقدمي الخدمات لبدء محادثة',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: chats.length,
                    itemBuilder: (context, index) {
                      return _chatCard(chats[index]);
                    },
                  );
                },
              ),
      ),
    );
  }
}
