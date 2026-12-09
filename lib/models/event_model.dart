import 'package:cloud_firestore/cloud_firestore.dart';

class EventModel {
  final String id;
  final String userId;
  final String name;
  final String eventType;
  final DateTime date;
  final String location;
  final double budget;
  final int guestCount;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.eventType,
    required this.date,
    required this.location,
    required this.budget,
    required this.guestCount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EventModel.fromMap(Map<String, dynamic> map, String documentId) {
    return EventModel(
      id: documentId,
      userId: map['userId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      eventType: map['eventType'] as String? ?? '',
      date: _dateTimeFromValue(map['date']),
      location: map['location'] as String? ?? '',
      budget: _doubleFromValue(map['budget']),
      guestCount: _intFromValue(map['guestCount']),
      status: map['status'] as String? ?? '',
      createdAt: _dateTimeFromValue(map['createdAt']),
      updatedAt: _dateTimeFromValue(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'eventType': eventType,
      'date': Timestamp.fromDate(date),
      'location': location,
      'budget': budget,
      'guestCount': guestCount,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  EventModel copyWith({
    String? id,
    String? userId,
    String? name,
    String? eventType,
    DateTime? date,
    String? location,
    double? budget,
    int? guestCount,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      eventType: eventType ?? this.eventType,
      date: date ?? this.date,
      location: location ?? this.location,
      budget: budget ?? this.budget,
      guestCount: guestCount ?? this.guestCount,
      status: status ?? this.status,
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

  static double _doubleFromValue(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _intFromValue(dynamic value) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
