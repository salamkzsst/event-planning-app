import 'package:cloud_firestore/cloud_firestore.dart';

class ReviewModel {
  final String id;
  final String bookingId;
  final String customerId;
  final String vendorId;
  final String serviceId;
  final int rating;
  final String comment;
  final DateTime createdAt;

  const ReviewModel({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.vendorId,
    required this.serviceId,
    required this.rating,
    this.comment = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bookingId': bookingId,
      'customerId': customerId,
      'vendorId': vendorId,
      'serviceId': serviceId,
      'rating': rating,
      'comment': comment,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory ReviewModel.fromMap(Map<String, dynamic> map, String id) {
    final rawDate = map['createdAt'];

    return ReviewModel(
      id: id,
      bookingId: map['bookingId']?.toString() ?? '',
      customerId: map['customerId']?.toString() ?? '',
      vendorId: map['vendorId']?.toString() ?? '',
      serviceId: map['serviceId']?.toString() ?? '',
      rating: (map['rating'] as num?)?.toInt() ?? 0,
      comment: map['comment']?.toString() ?? '',
      createdAt: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
    );
  }
}
