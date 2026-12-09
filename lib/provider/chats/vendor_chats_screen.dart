import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/chat_model.dart';
import '../../services/chat_service.dart';
import '../../screens/chat_screen.dart';

class VendorChatsScreen extends StatefulWidget {
  const VendorChatsScreen({super.key});

  @override
  State<VendorChatsScreen> createState() => _VendorChatsScreenState();
}

class _VendorChatsScreenState extends State<VendorChatsScreen> {
  static const Color peach = Color(0xFFFFBC9B);
  static const Color background = Color(0xFFFFF8F5);
  static const Color darkText = Color(0xFF473B37);

  final ChatService _chatService = ChatService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<ChatModel>>? _chatsStream;

  @override
  void initState() {
    super.initState();

    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId != null) {
      _chatsStream = _chatService.getUserChats(userId);
    }
  }

  Future<String> _getCustomerName(String customerId) async {
    try {
      final userDoc = await _firestore
          .collection('users')
          .doc(customerId)
          .get();

      if (!userDoc.exists) {
        return 'عميل ميعاد';
      }

      final data = userDoc.data() ?? {};

      final name =
          (data['name'] ?? data['fullName'] ?? data['displayName'] ?? '')
              .toString()
              .trim();

      if (name.isNotEmpty) {
        return name;
      }

      final email = (data['email'] ?? '').toString().trim();

      return email.isNotEmpty ? email : 'عميل ميعاد';
    } catch (e) {
      debugPrint('CUSTOMER NAME ERROR: $e');
      return 'عميل ميعاد';
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';

    final now = DateTime.now();

    if (now.year == date.year &&
        now.month == date.month &&
        now.day == date.day) {
      final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;

      final minute = date.minute.toString().padLeft(2, '0');

      return '$hour:$minute';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _chatCard(ChatModel chat) {
    return FutureBuilder<String>(
      future: _getCustomerName(chat.customerId),
      builder: (context, snapshot) {
        final customerName = snapshot.data ?? 'عميل ميعاد';

        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFF1E5DF)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            leading: const CircleAvatar(
              radius: 25,
              backgroundColor: Color(0xFFFFEDE4),
              child: Icon(Icons.person_outline, color: darkText),
            ),
            title: Text(
              customerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: darkText,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                chat.lastMessage.trim().isEmpty
                    ? 'لا توجد رسائل بعد'
                    : chat.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDate(chat.lastMessageAt),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                const Icon(Icons.chevron_left, color: peach),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    chatId: chat.id,
                    receiverId: chat.customerId,
                    receiverName: customerName,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: peach,
          foregroundColor: darkText,
          centerTitle: true,
          title: const Text(
            'محادثات العملاء',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: _chatsStream == null
            ? const Center(child: Text('يرجى تسجيل الدخول أولًا'))
            : StreamBuilder<List<ChatModel>>(
                stream: _chatsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: SelectableText(
                          'تعذر تحميل المحادثات\n\n'
                          '${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: peach),
                    );
                  }

                  final chats = snapshot.data!
                      .where(
                        (chat) =>
                            chat.vendorId ==
                            FirebaseAuth.instance.currentUser?.uid,
                      )
                      .toList();

                  if (chats.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 65,
                            color: peach,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'لا توجد محادثات حتى الآن',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'ستظهر هنا محادثات العملاء',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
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
