import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_model.dart';
import '../models/message_model.dart';

class ChatService {
  final FirebaseFirestore _firestore;

  ChatService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _chatsCollection =>
      _firestore.collection('chats');

  CollectionReference<Map<String, dynamic>> get _messagesCollection =>
      _firestore.collection('messages');

  String? get _currentUserId => FirebaseAuth.instance.currentUser?.uid;

  void _requireCurrentUser(String userId) {
    if (_currentUserId == null || _currentUserId != userId) {
      throw StateError('User is not authorized for this operation.');
    }
  }

  Future<String> createChat({
    required String customerId,
    required String vendorId,
  }) async {
    try {
      _requireCurrentUser(customerId);

      if (customerId.trim().isEmpty ||
          vendorId.trim().isEmpty ||
          customerId == vendorId) {
        throw ArgumentError('Invalid chat participants.');
      }

      final existingChats = await _chatsCollection
          .where('participantIds', arrayContains: customerId)
          .get();

      for (final doc in existingChats.docs) {
        final data = doc.data();

        if (data['customerId'] == customerId && data['vendorId'] == vendorId) {
          return doc.id;
        }
      }

      final chatId = 'customer_${customerId}_vendor_$vendorId';
      final chatRef = _chatsCollection.doc(chatId);

      final chat = ChatModel(
        id: chatId,
        customerId: customerId,
        vendorId: vendorId,
        participantIds: [customerId, vendorId],
        lastMessage: '',
        lastMessageAt: null,
        createdAt: DateTime.now(),
      );

      try {
        await chatRef.set(chat.toMap());
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;

        final existing = await chatRef.get();
        final data = existing.data();

        if (!existing.exists ||
            data == null ||
            data['customerId'] != customerId ||
            data['vendorId'] != vendorId) {
          rethrow;
        }
      }

      return chatId;
    } catch (e) {
      throw Exception('Failed to create chat: $e');
    }
  }

  Stream<List<ChatModel>> getUserChats(String userId) {
    _requireCurrentUser(userId);

    return _chatsCollection
        .where('participantIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
          final chats = snapshot.docs
              .map((doc) => ChatModel.fromMap(doc.data(), doc.id))
              .toList();

          chats.sort((a, b) {
            final dateA = a.lastMessageAt ?? a.createdAt;
            final dateB = b.lastMessageAt ?? b.createdAt;
            return dateB.compareTo(dateA);
          });

          return chats;
        });
  }

  Future<ChatModel?> getChatById(String chatId) async {
    try {
      final doc = await _chatsCollection.doc(chatId).get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }

      final chat = ChatModel.fromMap(doc.data()!, doc.id);

      if (!chat.participantIds.contains(_currentUserId)) {
        throw StateError('Not authorized to access this chat.');
      }

      return chat;
    } catch (e) {
      throw Exception('Failed to get chat: $e');
    }
  }

  Future<String> sendMessage({
    required String chatId,
    required String senderId,
    required String receiverId,
    required String message,
  }) async {
    try {
      _requireCurrentUser(senderId);

      final trimmedMessage = message.trim();

      if (trimmedMessage.isEmpty) {
        throw ArgumentError('Message cannot be empty.');
      }

      final chatRef = _chatsCollection.doc(chatId);
      final chatDoc = await chatRef.get();

      if (!chatDoc.exists) {
        throw StateError('Chat does not exist.');
      }

      final chat = ChatModel.fromMap(chatDoc.data()!, chatDoc.id);

      if (!chat.participantIds.contains(senderId) ||
          !chat.participantIds.contains(receiverId) ||
          senderId == receiverId) {
        throw StateError('Invalid chat participants.');
      }

      final messageRef = _messagesCollection.doc();
      final now = DateTime.now();

      final messageModel = MessageModel(
        id: messageRef.id,
        chatId: chatId,
        senderId: senderId,
        receiverId: receiverId,
        content: trimmedMessage,
        messageType: 'text',
        createdAt: now,
        isRead: false,
      );

      final batch = _firestore.batch();

      batch.set(messageRef, messageModel.toMap());

      batch.update(chatRef, {
        'lastMessage': trimmedMessage,
        'lastMessageAt': Timestamp.fromDate(now),
      });

      await batch.commit();

      return messageRef.id;
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  Stream<List<MessageModel>> getMessages(String chatId) {
    final currentUserId = _currentUserId;

    if (currentUserId == null) {
      return Stream.error(StateError('User must be signed in.'));
    }

    return _chatsCollection.doc(chatId).snapshots().asyncExpand((chatSnapshot) {
      if (!chatSnapshot.exists || chatSnapshot.data() == null) {
        return Stream.error(StateError('Chat does not exist.'));
      }

      final chat = ChatModel.fromMap(chatSnapshot.data()!, chatSnapshot.id);

      if (!chat.participantIds.contains(currentUserId)) {
        return Stream.error(StateError('Not authorized to read messages.'));
      }

      return _messagesCollection
          .where('chatId', isEqualTo: chatId)
          .orderBy('createdAt')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => MessageModel.fromMap(doc.data(), doc.id))
                .toList(),
          );
    });
  }

  Future<void> markMessageAsRead(String messageId) async {
    try {
      final currentUserId = _currentUserId;

      if (currentUserId == null) {
        throw StateError('User must be signed in.');
      }

      final messageRef = _messagesCollection.doc(messageId);
      final messageDoc = await messageRef.get();

      if (!messageDoc.exists || messageDoc.data() == null) {
        return;
      }

      final data = messageDoc.data()!;

      if (data['receiverId'] != currentUserId) {
        throw StateError('Not authorized to mark message as read.');
      }

      if (data['isRead'] == true) {
        return;
      }

      await messageRef.update({'isRead': true});
    } catch (e) {
      throw Exception('Failed to mark message as read: $e');
    }
  }

  Future<void> markChatMessagesAsRead({
    required String chatId,
    required String receiverId,
  }) async {
    try {
      _requireCurrentUser(receiverId);

      final chat = await getChatById(chatId);

      if (chat == null || !chat.participantIds.contains(receiverId)) {
        throw StateError('Chat not found or access denied.');
      }

      // Read messages in pages to avoid exceeding batch limits.
      while (true) {
        final snapshot = await _messagesCollection
            .where('chatId', isEqualTo: chatId)
            .where('receiverId', isEqualTo: receiverId)
            .where('isRead', isEqualTo: false)
            .limit(400)
            .get();

        if (snapshot.docs.isEmpty) {
          break;
        }

        final batch = _firestore.batch();

        for (final doc in snapshot.docs) {
          batch.update(doc.reference, {'isRead': true});
        }

        await batch.commit();

        if (snapshot.docs.length < 400) {
          break;
        }
      }
    } catch (e) {
      throw Exception('Failed to mark chat messages as read: $e');
    }
  }
}
