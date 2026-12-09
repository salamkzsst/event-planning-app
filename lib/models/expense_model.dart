import 'package:cloud_firestore/cloud_firestore.dart';

class ExpenseModel {
  final String id;
  final String userId;
  final String budgetId;
  final String eventId;
  final String name;
  final String category;
  final double amount;
  final DateTime date;
  final String note;
  final DateTime createdAt;

  const ExpenseModel({
    required this.id,
    required this.userId,
    required this.budgetId,
    required this.eventId,
    required this.name,
    required this.category,
    required this.amount,
    required this.date,
    required this.note,
    required this.createdAt,
  });

  factory ExpenseModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ExpenseModel(
      id: documentId,
      userId: map['userId'] as String? ?? '',
      budgetId: map['budgetId'] as String,
      eventId: map['eventId'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: (map['date'] as Timestamp).toDate(),
      note: map['note'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'budgetId': budgetId,
      'eventId': eventId,
      'name': name,
      'category': category,
      'amount': amount,
      'date': Timestamp.fromDate(date),
      'note': note,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  ExpenseModel copyWith({
    String? id,
    String? userId,
    String? budgetId,
    String? eventId,
    String? name,
    String? category,
    double? amount,
    DateTime? date,
    String? note,
    DateTime? createdAt,
  }) {
    return ExpenseModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      budgetId: budgetId ?? this.budgetId,
      eventId: eventId ?? this.eventId,
      name: name ?? this.name,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
