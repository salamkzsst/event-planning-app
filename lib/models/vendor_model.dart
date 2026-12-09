import 'package:cloud_firestore/cloud_firestore.dart';

class VendorModel {
  final String id;
  final String userId;
  final String businessName;
  final String description;
  final String category;
  final String location;
  final String phone;
  final String email;
  final String profileImageUrl;
  final double rating;
  final DateTime createdAt;
  final DateTime updatedAt;

  VendorModel({
    required this.id,
    required this.userId,
    required this.businessName,
    required this.description,
    required this.category,
    required this.location,
    required this.phone,
    required this.email,
    required this.profileImageUrl,
    required this.rating,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VendorModel.fromMap(Map<String, dynamic> map, String documentId) {
    return VendorModel(
      id: documentId,
      userId: map['userId'] ?? '',
      businessName: map['businessName'] ?? '',
      description: map['description'] ?? '',
      category: map['category'] ?? '',
      location: map['location'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      profileImageUrl: map['profileImageUrl'] ?? '',
      rating: (map['rating'] ?? 0.0).toDouble(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'businessName': businessName,
      'description': description,
      'category': category,
      'location': location,
      'phone': phone,
      'email': email,
      'profileImageUrl': profileImageUrl,
      'rating': rating,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  VendorModel copyWith({
    String? id,
    String? userId,
    String? businessName,
    String? description,
    String? category,
    String? location,
    String? phone,
    String? email,
    String? profileImageUrl,
    double? rating,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VendorModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      businessName: businessName ?? this.businessName,
      description: description ?? this.description,
      category: category ?? this.category,
      location: location ?? this.location,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      rating: rating ?? this.rating,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
