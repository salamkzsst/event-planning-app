import 'package:cloud_firestore/cloud_firestore.dart';

class ChatModel {
  final String id;
  final String customerId;
  final String vendorId;
  final List<String> participantIds;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  const ChatModel({
    required this.id,
    required this.customerId,
    required this.vendorId,
    required this.participantIds,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.createdAt,
  });

  factory ChatModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ChatModel(
      id: documentId,
      customerId: map['customerId'] as String? ?? '',
      vendorId: map['vendorId'] as String? ?? '',
      participantIds: List<String>.from(map['participantIds'] ?? []),
      lastMessage: map['lastMessage'] as String? ?? '',
      lastMessageAt: _dateTimeFromFirestore(map['lastMessageAt']),
      createdAt: _dateTimeFromFirestore(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'vendorId': vendorId,
      'participantIds': participantIds,
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt == null
          ? null
          : Timestamp.fromDate(lastMessageAt!),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  ChatModel copyWith({
    String? id,
    String? customerId,
    String? vendorId,
    List<String>? participantIds,
    String? lastMessage,
    DateTime? lastMessageAt,
    DateTime? createdAt,
  }) {
    return ChatModel(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      vendorId: vendorId ?? this.vendorId,
      participantIds: participantIds ?? this.participantIds,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime? _dateTimeFromFirestore(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }
}
