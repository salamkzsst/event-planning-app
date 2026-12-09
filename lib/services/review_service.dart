import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/review_model.dart';

class ReviewService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ReviewService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _reviewsCollection =>
      _firestore.collection('reviews');

  CollectionReference<Map<String, dynamic>> get _bookingsCollection =>
      _firestore.collection('bookings');

  // إضافة تقييم لحجز مؤكد بعد موعده
  Future<void> addReview({
    required String bookingId,
    required int rating,
    String comment = '',
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please log in first.');
    }

    if (bookingId.trim().isEmpty) {
      throw ArgumentError('Booking ID is required.');
    }

    if (rating < 1 || rating > 5) {
      throw ArgumentError('Rating must be between 1 and 5.');
    }

    final reviewRef = _reviewsCollection.doc(bookingId);
    final bookingRef = _bookingsCollection.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      final reviewSnapshot = await transaction.get(reviewRef);

      if (!bookingSnapshot.exists) {
        throw StateError('Booking not found.');
      }

      if (reviewSnapshot.exists) {
        throw StateError('This booking has already been reviewed.');
      }

      final booking = bookingSnapshot.data()!;

      if (booking['customerId'] != user.uid) {
        throw StateError('You cannot review this booking.');
      }

      if (booking['status'] != 'confirmed') {
        throw StateError('Booking must be confirmed.');
      }

      final rawDate = booking['bookingDate'];

      if (rawDate is! Timestamp) {
        throw StateError('Invalid booking date.');
      }

      if (rawDate.toDate().isAfter(DateTime.now())) {
        throw StateError('Booking date has not passed yet.');
      }

      final review = ReviewModel(
        id: bookingId,
        bookingId: bookingId,
        customerId: user.uid,
        vendorId: booking['vendorId']?.toString() ?? '',
        serviceId: booking['serviceId']?.toString() ?? '',
        rating: rating,
        comment: comment.trim(),
        createdAt: DateTime.now().toUtc(),
      );

      transaction.set(reviewRef, review.toMap());
    });
  }

  // عرض تقييمات خدمة محددة
  Stream<List<ReviewModel>> getServiceReviews(String serviceId) {
    return _reviewsCollection
        .where('serviceId', isEqualTo: serviceId)
        .snapshots()
        .map((snapshot) {
          final reviews = snapshot.docs
              .map((doc) => ReviewModel.fromMap(doc.data(), doc.id))
              .toList();

          reviews.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return reviews;
        });
  }

  // التحقق من وجود تقييم للحجز
  Future<bool> hasReviewed(String bookingId) async {
    final snapshot = await _reviewsCollection.doc(bookingId).get();

    return snapshot.exists;
  }

  // حساب متوسط تقييمات الخدمة
  Future<double> getAverageRating(String serviceId) async {
    final snapshot = await _reviewsCollection
        .where('serviceId', isEqualTo: serviceId)
        .get();

    if (snapshot.docs.isEmpty) return 0.0;

    final total = snapshot.docs.fold<int>(
      0,
      (totalRating, doc) =>
          totalRating + ((doc.data()['rating'] as num?)?.toInt() ?? 0),
    );

    return total / snapshot.docs.length;
  }
}
