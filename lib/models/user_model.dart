import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String userType;
  final String? profileImageUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.userType,
    required this.profileImageUrl,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, {String? documentId}) {
    final String? mapId = map['id'] as String?;
    final String resolvedId = mapId ?? documentId ?? '';

    if (resolvedId.isEmpty) {
      throw const FormatException('User ID is missing.');
    }

    final String name = map['name'] as String? ?? '';
    final String email = map['email'] as String? ?? '';
    final String phone = map['phone'] as String? ?? '';
    final String userType = map['userType'] as String? ?? 'customer';

    if (userType != 'customer' && userType != 'vendor') {
      throw FormatException('Invalid userType: $userType');
    }

    return UserModel(
      id: resolvedId,
      name: name,
      email: email,
      phone: phone,
      userType: userType,
      profileImageUrl: map['profileImageUrl'] as String?,
      createdAt: _dateTimeFromFirestore(map['createdAt']),
      updatedAt: _dateTimeFromFirestore(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'userType': userType,
      'profileImageUrl': profileImageUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? userType,
    String? profileImageUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      userType: userType ?? this.userType,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _dateTimeFromFirestore(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      final DateTime? parsedDate = DateTime.tryParse(value);

      if (parsedDate != null) {
        return parsedDate;
      }
    }

    throw const FormatException('Invalid Firestore date value.');
  }
}
