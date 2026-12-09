import 'package:cloud_firestore/cloud_firestore.dart';

class RequirementModel {
  final String id;
  final String eventId;
  final String name;
  final String description;
  final String category;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RequirementModel({
    required this.id,
    required this.eventId,
    required this.name,
    required this.description,
    required this.category,
    required this.isCompleted,
    required this.createdAt,
    required this.updatedAt,
  });

  factory RequirementModel.fromMap(
    Map<String, dynamic> map,
    String documentId,
  ) {
    return RequirementModel(
      id: documentId,
      eventId: map['eventId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? '',
      isCompleted: map['isCompleted'] as bool? ?? false,
      createdAt: _dateTimeFromValue(map['createdAt']),
      updatedAt: _dateTimeFromValue(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'name': name,
      'description': description,
      'category': category,
      'isCompleted': isCompleted,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  RequirementModel copyWith({
    String? id,
    String? eventId,
    String? name,
    String? description,
    String? category,
    bool? isCompleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RequirementModel(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _dateTimeFromValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
