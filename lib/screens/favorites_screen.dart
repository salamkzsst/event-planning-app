import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/service_model.dart';
import '../services/favorite_service.dart';
import '../services/service_service.dart';
import '../theme/app_colors.dart';
import 'service_details_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final FavoriteService _favoriteService = FavoriteService();
  final ServiceService _serviceService = ServiceService();

  late Future<List<ServiceModel>> _favoritesFuture;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  void _loadFavorites() {
    _favoritesFuture = _fetchFavoriteServices();
  }

  Future<List<ServiceModel>> _fetchFavoriteServices() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return [];
    }

    final favorites = await _favoriteService.getUserFavorites(userId);

    final serviceIds = favorites
        .where((item) => item['itemType'] == 'service')
        .map((item) => item['itemId'])
        .whereType<String>()
        .toSet();

    if (serviceIds.isEmpty) {
      return [];
    }

    final results = await Future.wait(
      serviceIds.map((id) => _serviceService.getServiceById(id)),
    );

    return results.whereType<ServiceModel>().toList();
  }

  Future<void> _refreshFavorites() async {
    final future = _fetchFavoriteServices();

    setState(() {
      _favoritesFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder will display the error.
    }
  }

  Future<void> _removeFavorite(ServiceModel service) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return;
    }

    try {
      await _favoriteService.removeFromFavorites(userId, service.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت إزالة الخدمة من المفضلة')),
      );

      await _refreshFavorites();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إزالة الخدمة من المفضلة')),
      );
    }
  }

  Future<void> _openDetails(ServiceModel service) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ServiceDetailsScreen(service: service),
      ),
    );

    if (!mounted) return;

    await _refreshFavorites();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'المفضلة',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث المفضلة',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _refreshFavorites,
            ),
          ],
        ),
        body: FutureBuilder<List<ServiceModel>>(
          future: _favoritesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snapshot.hasError) {
              return _messageView(
                Icons.error_outline_rounded,
                'تعذر تحميل المفضلة',
                'تأكدي من اتصال الإنترنت وحاولي مرة أخرى.',
                showRetry: true,
              );
            }

            final services = snapshot.data ?? [];

            if (services.isEmpty) {
              return _messageView(
                Icons.favorite_border_rounded,
                'مفضلتك فارغة حاليًا',
                'استكشفي الخدمات واضغطي على القلب لحفظ الخدمات التي تعجبك.',
              );
            }

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refreshFavorites,
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: services.length,
                itemBuilder: (context, index) {
                  return _favoriteCard(services[index]);
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _messageView(
    IconData icon,
    String title,
    String subtitle, {
    bool showRetry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Icon(icon, color: AppColors.primary, size: 55),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.7,
                color: AppColors.textSecondary,
              ),
            ),
            if (showRetry) ...[
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: _refreshFavorites,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _favoriteCard(ServiceModel service) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openDetails(service),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.celebration_outlined,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      service.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إزالة من المفضلة',
                    onPressed: () => _removeFavorite(service),
                    icon: const Icon(
                      Icons.favorite_rounded,
                      color: AppColors.primary,
                      size: 27,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Text(
                service.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: AppColors.primary,
                    size: 19,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      service.location.isEmpty
                          ? 'الموقع غير محدد'
                          : service.location,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  Text(
                    '${service.price.toStringAsFixed(0)} ر.س',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'عرض التفاصيل',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
