import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/service_model.dart';
import '../models/vendor_model.dart';
import '../models/review_model.dart';
import '../services/chat_service.dart';
import '../services/favorite_service.dart';
import '../services/vendor_service.dart';
import '../services/review_service.dart';
import 'booking_screen.dart';
import 'chat_screen.dart';

class ServiceDetailsScreen extends StatefulWidget {
  final ServiceModel service;

  const ServiceDetailsScreen({super.key, required this.service});

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  static const Color peach = Color(0xFFFFBC9B);
  static const Color background = Color(0xFFFFF8F5);
  static const Color cardColor = Color(0xFFFFEDE4);
  static const Color textColor = Color(0xFF292525);
  static const Color starColor = Color(0xFFFFB400);

  final VendorService _vendorService = VendorService();
  final FavoriteService _favoriteService = FavoriteService();
  final ChatService _chatService = ChatService();
  final ReviewService _reviewService = ReviewService();

  late Future<VendorModel?> _vendorFuture;
  late Stream<List<ReviewModel>> _reviewsStream;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _vendorReviewsStream;

  bool _isFavorite = false;
  bool _favoriteLoading = true;
  bool _favoriteSaving = false;
  bool _chatLoading = false;

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();

    _loadVendor();
    _initializeReviewStreams();
    _loadFavoriteStatus();
  }

  void _initializeReviewStreams() {
    _reviewsStream = _reviewService.getServiceReviews(widget.service.id);

    _vendorReviewsStream = FirebaseFirestore.instance
        .collection('reviews')
        .where('vendorId', isEqualTo: widget.service.vendorId.trim())
        .snapshots();
  }

  @override
  void didUpdateWidget(covariant ServiceDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.service.id != widget.service.id ||
        oldWidget.service.vendorId != widget.service.vendorId) {
      _loadVendor();
      _initializeReviewStreams();

      _isFavorite = false;
      _favoriteLoading = true;

      _loadFavoriteStatus();
    }
  }

  void _loadVendor() {
    final vendorId = widget.service.vendorId.trim();

    if (vendorId.isEmpty) {
      _vendorFuture = Future<VendorModel?>.value(null);
      return;
    }

    _vendorFuture = _vendorService.getVendorById(vendorId);
  }

  void _retryVendor() {
    setState(_loadVendor);
  }

  Future<void> _loadFavoriteStatus() async {
    final userId = _userId;
    final serviceId = widget.service.id;

    debugPrint('FAVORITES: Loading status for service $serviceId');

    if (userId == null) {
      if (!mounted) return;

      setState(() {
        _isFavorite = false;
        _favoriteLoading = false;
      });

      return;
    }

    try {
      final result = await _favoriteService.isFavorite(userId, serviceId);

      debugPrint('FAVORITES: Initial status = $result');

      if (!mounted || widget.service.id != serviceId) {
        return;
      }

      setState(() {
        _isFavorite = result;
        _favoriteLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('========== FAVORITES LOAD ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('==========================================');

      if (!mounted || widget.service.id != serviceId) {
        return;
      }

      setState(() {
        _favoriteLoading = false;
      });

      _showMessage('تعذر تحميل حالة المفضلة: $e');
    }
  }

  Future<void> _toggleFavorite() async {
    final userId = _userId;

    if (userId == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    if (_favoriteSaving || _favoriteLoading) {
      debugPrint(
        'FAVORITES: Button blocked. '
        'saving=$_favoriteSaving, '
        'loading=$_favoriteLoading',
      );
      return;
    }

    final serviceId = widget.service.id;
    final wasFavorite = _isFavorite;

    debugPrint('========== FAVORITES DEBUG ==========');
    debugPrint('User ID: $userId');
    debugPrint('Service ID: $serviceId');
    debugPrint('Currently favorite: $wasFavorite');

    setState(() {
      _favoriteSaving = true;
    });

    try {
      if (wasFavorite) {
        debugPrint('FAVORITES: Removing service...');

        await _favoriteService.removeFromFavorites(userId, serviceId);

        debugPrint('FAVORITES: Removal successful.');
      } else {
        debugPrint('FAVORITES: Adding service...');

        await _favoriteService.addToFavorites(userId, serviceId, 'service');

        debugPrint('FAVORITES: Addition successful.');
      }

      if (!mounted || widget.service.id != serviceId) {
        return;
      }

      setState(() {
        _isFavorite = !wasFavorite;
      });

      _showMessage(
        _isFavorite
            ? 'تمت إضافة الخدمة إلى المفضلة'
            : 'تمت إزالة الخدمة من المفضلة',
      );
    } catch (e, stackTrace) {
      debugPrint('========== FAVORITES ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('=====================================');

      if (!mounted) return;

      _showMessage('خطأ المفضلة: $e');
    } finally {
      if (mounted) {
        setState(() {
          _favoriteSaving = false;
        });
      }
    }
  }

  Future<void> _openChat(VendorModel vendor) async {
    final userId = _userId;
    final vendorUserId = vendor.userId.trim();

    if (_chatLoading) return;

    if (userId == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    if (vendorUserId.isEmpty) {
      _showMessage('حساب مقدم الخدمة غير مرتبط بمستخدم');
      return;
    }

    if (vendorUserId == userId) {
      _showMessage('لا يمكنك مراسلة حسابك نفسه');
      return;
    }

    setState(() {
      _chatLoading = true;
    });

    try {
      final chatId = await _chatService.createChat(
        customerId: userId,
        vendorId: vendorUserId,
      );

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (context) => ChatScreen(
            chatId: chatId,
            receiverId: vendorUserId,
            receiverName: vendor.businessName.trim().isEmpty
                ? 'مقدم الخدمة'
                : vendor.businessName,
          ),
        ),
      );
    } catch (e) {
      debugPrint('CHAT ERROR: $e');

      if (!mounted) return;

      _showMessage('تعذر فتح المحادثة: $e');
    } finally {
      if (mounted) {
        setState(() {
          _chatLoading = false;
        });
      }
    }
  }

  Future<void> _openBooking() async {
    if (_userId == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    if (!widget.service.isAvailable) {
      _showMessage('هذه الخدمة غير متاحة حاليًا');
      return;
    }

    if (widget.service.vendorId.trim().isEmpty) {
      _showMessage('بيانات مقدم الخدمة غير مكتملة');
      return;
    }

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => BookingScreen(service: widget.service),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          elevation: 0,
          centerTitle: true,
          foregroundColor: textColor,
          title: const Text(
            'تفاصيل الخدمة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            if (_favoriteLoading || _favoriteSaving)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: peach,
                  ),
                ),
              )
            else
              IconButton(
                tooltip: _isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                onPressed: _toggleFavorite,
                icon: Icon(
                  _isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: peach,
                  size: 29,
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  height: 220,
                  color: cardColor,
                  child: service.imageUrl.trim().isNotEmpty
                      ? Image.network(
                          service.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.image_outlined,
                            size: 75,
                            color: peach,
                          ),
                        )
                      : const Icon(
                          Icons.image_outlined,
                          size: 75,
                          color: peach,
                        ),
                ),
              ),

              const SizedBox(height: 24),

              Text(
                service.name,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                service.description.trim().isEmpty
                    ? 'لا يوجد وصف لهذه الخدمة.'
                    : service.description,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.8,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    _detailRow(
                      Icons.category_outlined,
                      'الفئة',
                      service.category,
                    ),
                    const Divider(height: 28),
                    _detailRow(
                      Icons.location_on_outlined,
                      'الموقع',
                      service.location,
                    ),
                    const Divider(height: 28),
                    _detailRow(
                      Icons.check_circle_outline,
                      'حالة الخدمة',
                      service.isAvailable ? 'متاحة' : 'غير متاحة',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'مقدم الخدمة',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),

              const SizedBox(height: 12),

              FutureBuilder<VendorModel?>(
                future: _vendorFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _vendorMessage(
                      const Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: peach,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text('جارٍ تحميل معلومات مقدم الخدمة...'),
                          ),
                        ],
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return _vendorMessage(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('تعذر تحميل معلومات مقدم الخدمة.'),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _retryVendor,
                            icon: const Icon(Icons.refresh),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    );
                  }

                  final vendor = snapshot.data;

                  if (vendor == null) {
                    return _vendorMessage(
                      const Text('معلومات مقدم الخدمة غير متوفرة حاليًا.'),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _vendorCard(vendor),

                      const SizedBox(height: 16),

                      SizedBox(
                        height: 54,
                        child: OutlinedButton.icon(
                          onPressed: _chatLoading
                              ? null
                              : () => _openChat(vendor),
                          icon: _chatLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: peach,
                                  ),
                                )
                              : const Icon(Icons.chat_bubble_outline_rounded),
                          label: Text(
                            _chatLoading
                                ? 'جارٍ فتح المحادثة...'
                                : 'مراسلة مقدم الخدمة',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: const BorderSide(color: peach, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'سعر الخدمة',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      '${service.price.toStringAsFixed(2)} ر.س',
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: peach,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              _buildReviewsSection(),

              const SizedBox(height: 30),

              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: service.isAvailable ? _openBooking : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: peach,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    service.isAvailable
                        ? 'احجزي الخدمة الآن'
                        : 'الخدمة غير متاحة',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // متوسط تقييم مقدم الخدمة من جميع خدماته
  Widget _vendorRating() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _vendorReviewsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Vendor reviews error: ${snapshot.error}');

          return const Text(
            'تعذر تحميل التقييم',
            style: TextStyle(fontSize: 13),
          );
        }

        if (!snapshot.hasData) {
          return const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: peach),
          );
        }

        final reviews = snapshot.data!.docs;

        double total = 0;
        int count = 0;

        for (final doc in reviews) {
          final rating = doc.data()['rating'];

          if (rating is num && rating >= 1 && rating <= 5) {
            total += rating.toDouble();
            count++;
          }
        }

        if (count == 0) {
          return const Text(
            'لا توجد تقييمات بعد',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          );
        }

        final average = total / count;

        return Text(
          '${average.toStringAsFixed(1)} ($count تقييم)',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        );
      },
    );
  }

  Widget _vendorCard(VendorModel vendor) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Container(
                  width: 65,
                  height: 65,
                  color: cardColor,
                  child: vendor.profileImageUrl.trim().isNotEmpty
                      ? Image.network(
                          vendor.profileImageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.storefront_outlined,
                            color: peach,
                            size: 32,
                          ),
                        )
                      : const Icon(
                          Icons.storefront_outlined,
                          color: peach,
                          size: 32,
                        ),
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendor.businessName.trim().isEmpty
                          ? 'مقدم خدمة'
                          : vendor.businessName,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: starColor,
                          size: 20,
                        ),
                        const SizedBox(width: 5),
                        Flexible(child: _vendorRating()),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (vendor.description.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              vendor.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.7,
                color: Colors.black87,
              ),
            ),
          ],

          const SizedBox(height: 16),

          _detailRow(
            Icons.category_outlined,
            'تخصص مقدم الخدمة',
            vendor.category,
          ),

          const Divider(height: 26),

          _detailRow(
            Icons.location_on_outlined,
            'موقع مقدم الخدمة',
            vendor.location,
          ),

          if (vendor.phone.trim().isNotEmpty) ...[
            const Divider(height: 26),
            _detailRow(Icons.phone_outlined, 'رقم التواصل', vendor.phone),
          ],

          if (vendor.email.trim().isNotEmpty) ...[
            const Divider(height: 26),
            _detailRow(Icons.email_outlined, 'البريد الإلكتروني', vendor.email),
          ],
        ],
      ),
    );
  }

  // تقييمات العملاء للخدمة الحالية
  Widget _buildReviewsSection() {
    return StreamBuilder<List<ReviewModel>>(
      stream: _reviewsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _reviewContainer(
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(color: peach),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Reviews loading error: ${snapshot.error}');

          return _reviewContainer(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تقييمات العملاء',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 12),
                Text('تعذر تحميل التقييمات حاليًا.'),
              ],
            ),
          );
        }

        final reviews = snapshot.data ?? [];

        final double average = reviews.isEmpty
            ? 0
            : reviews.fold<int>(
                    0,
                    (accumulator, review) => accumulator + review.rating,
                  ) /
                  reviews.length;

        return _reviewContainer(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'تقييمات العملاء',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  const Icon(Icons.star_rounded, color: starColor, size: 32),
                  const SizedBox(width: 8),
                  Text(
                    reviews.isEmpty
                        ? 'لا توجد تقييمات بعد'
                        : average.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${reviews.length} تقييم',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),

              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 10),
                _ratingStars(average),
                const Divider(height: 32),
                ...reviews.map(_buildReviewItem),
              ] else ...[
                const SizedBox(height: 14),
                const Text(
                  'كوني أول من يقيّم هذه الخدمة بعد إتمام الحجز.',
                  style: TextStyle(color: Colors.grey, height: 1.6),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _reviewContainer(Widget child) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: child,
    );
  }

  Widget _ratingStars(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final value = index + 1;

        IconData icon;

        if (rating >= value) {
          icon = Icons.star_rounded;
        } else if (rating >= value - 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_border_rounded;
        }

        return Icon(icon, size: 23, color: starColor);
      }),
    );
  }

  Widget _buildReviewItem(ReviewModel review) {
    final date = review.createdAt.toLocal();

    final dateText = '${date.day}/${date.month}/${date.year}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ratingStars(review.rating.toDouble()),
              const Spacer(),
              Text(
                dateText,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),

          if (review.comment.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment,
              style: const TextStyle(
                fontSize: 15,
                height: 1.7,
                color: textColor,
              ),
            ),
          ],

          const Divider(height: 20),
        ],
      ),
    );
  }

  Widget _vendorMessage(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardColor),
      ),
      child: child,
    );
  }

  Widget _detailRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: peach, size: 25),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 5),
              Text(
                value.trim().isEmpty ? 'غير محدد' : value,
                style: const TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
