import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/chat_service.dart';

class ChatTestScreen extends StatefulWidget {
  const ChatTestScreen({super.key});

  @override
  State<ChatTestScreen> createState() => _ChatTestScreenState();
}

class _ChatTestScreenState extends State<ChatTestScreen> {
  final ChatService _chatService = ChatService();

  bool _isLoading = false;
  String _result = '';

  Future<void> _testChat() async {
    setState(() {
      _isLoading = true;
      _result = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in first.');
      }

      // Find a vendor linked to another account.
      final vendorSnapshot = await FirebaseFirestore.instance
          .collection('vendors')
          .get();

      if (vendorSnapshot.docs.isEmpty) {
        throw Exception('No vendor found. Create a test vendor first.');
      }

      QueryDocumentSnapshot<Map<String, dynamic>>? selectedVendor;

      for (final vendor in vendorSnapshot.docs) {
        final vendorUserId = (vendor.data()['userId'] ?? '').toString();

        if (vendorUserId.isNotEmpty && vendorUserId != user.uid) {
          selectedVendor = vendor;
          break;
        }
      }

      if (selectedVendor == null) {
        throw Exception('No vendor linked to a different account was found.');
      }

      final vendorUserId = selectedVendor.data()['userId'].toString();

      // Create or retrieve the conversation.
      final chatId = await _chatService.createChat(
        customerId: user.uid,
        vendorId: vendorUserId,
      );

      final chat = await _chatService.getChatById(chatId);

      if (chat == null) {
        throw Exception('Chat could not be retrieved.');
      }

      if (chat.customerId != user.uid || chat.vendorId != vendorUserId) {
        throw Exception('Chat participants do not match.');
      }

      // Send a test message.
      const testMessage =
          'Hello! I would like to ask about your event services.';

      final messageId = await _chatService.sendMessage(
        chatId: chatId,
        senderId: user.uid,
        receiverId: vendorUserId,
        message: testMessage,
      );

      // Retrieve the saved message from Firestore.
      final messageDoc = await FirebaseFirestore.instance
          .collection('messages')
          .doc(messageId)
          .get();

      if (!messageDoc.exists) {
        throw Exception('Message could not be retrieved.');
      }

      final messageData = messageDoc.data()!;

      // The MessageModel uses "content", not "message".
      if (messageData['chatId'] != chatId ||
          messageData['senderId'] != user.uid ||
          messageData['receiverId'] != vendorUserId ||
          messageData['content'] != testMessage) {
        throw Exception(
          'Message verification failed. '
          'Saved data: $messageData',
        );
      }

      // Verify the latest message in the conversation.
      final updatedChat = await _chatService.getChatById(chatId);

      if (updatedChat == null || updatedChat.lastMessage != testMessage) {
        throw Exception('Chat last message was not updated.');
      }

      if (!mounted) return;

      setState(() {
        _result =
            '''
SUCCESS!

Chat created and retrieved successfully.

Message sent and retrieved successfully.

Message:
$testMessage

Chat ID: $chatId
Message ID: $messageId

Sender ID: ${user.uid}
Receiver ID: $vendorUserId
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
      backgroundColor: const Color(0xFFE8DDB4),
      appBar: AppBar(
        title: const Text('Chat Backend Test'),
        backgroundColor: const Color(0xFFDEC384),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.chat_bubble_outline,
                  size: 90,
                  color: Color(0xFF767F9E),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Chat & Firestore Test',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Create a conversation and send a test message.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testChat,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF767F9E),
                      foregroundColor: Colors.white,
                    ),
                    child: Text(_isLoading ? 'Testing...' : 'Create Test Chat'),
                  ),
                ),
                const SizedBox(height: 30),
                if (_isLoading) const CircularProgressIndicator(),
                if (_result.isNotEmpty)
                  SelectableText(
                    _result,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
