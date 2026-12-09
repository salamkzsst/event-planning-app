import 'package:cloud_firestore/cloud_firestore.dart';

class BudgetModel {
  final String id;
  final String eventId;
  final String userId;
  final double totalBudget;
  final double totalExpenses;
  final double remainingBudget;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BudgetModel({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.totalBudget,
    required this.totalExpenses,
    required this.remainingBudget,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BudgetModel.fromMap(Map<String, dynamic> map, String documentId) {
    return BudgetModel(
      id: documentId,
      eventId: map['eventId'] as String,
      userId: map['userId'] as String,
      totalBudget: (map['totalBudget'] as num).toDouble(),
      totalExpenses: (map['totalExpenses'] as num).toDouble(),
      remainingBudget: (map['remainingBudget'] as num).toDouble(),
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      updatedAt: (map['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'userId': userId,
      'totalBudget': totalBudget,
      'totalExpenses': totalExpenses,
      'remainingBudget': remainingBudget,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  BudgetModel copyWith({
    String? id,
    String? eventId,
    String? userId,
    double? totalBudget,
    double? totalExpenses,
    double? remainingBudget,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      userId: userId ?? this.userId,
      totalBudget: totalBudget ?? this.totalBudget,
      totalExpenses: totalExpenses ?? this.totalExpenses,
      remainingBudget: remainingBudget ?? this.remainingBudget,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
