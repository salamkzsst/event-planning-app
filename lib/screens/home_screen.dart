import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';
import '../services/user_service.dart';
import '../theme/app_colors.dart';

import 'explore_screen.dart';
import 'favorites_screen.dart';
import 'my_events_screen.dart';
import 'my_chats_screen.dart';
import 'my_bookings_screen.dart';
import 'payments/my_payments_screen.dart';
import 'profile_screen.dart';
import 'notifications_screen.dart';
import 'ai_recommendation_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر تسجيل الخروج، حاولي مرة أخرى')),
      );
    }
  }

  void _openExplore(BuildContext context, {String? category}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ExploreScreen(initialCategory: category),
      ),
    );
  }

  void _openAIRecommendations(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const AIRecommendationScreen()),
    );
  }

  void _openFavorites(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const FavoritesScreen()));
  }

  void _openMyEvents(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const MyEventsScreen()));
  }

  void _openMyChats(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const MyChatsScreen()));
  }

  void _openMyBookings(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const MyBookingsScreen()));
  }

  void _openMyPayments(BuildContext context) {
    if (FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('يرجى تسجيل الدخول أولًا.')));
      return;
    }

    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const MyPaymentsScreen()));
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => const ProfileScreen()));
  }

  void _openNotifications(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
  }

  void _handleMenuSelection(BuildContext context, String value) {
    switch (value) {
      case 'bookings':
        _openMyBookings(context);
        break;
      case 'payments':
        _openMyPayments(context);
        break;
      case 'chats':
        _openMyChats(context);
        break;
      case 'events':
        _openMyEvents(context);
        break;
      case 'favorites':
        _openFavorites(context);
        break;
      case 'logout':
        _logout(context);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userId = user?.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          title: const Text(
            'ميعاد',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 29,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'الملف الشخصي',
              onPressed: () => _openProfile(context),
              icon: const Icon(
                Icons.account_circle_outlined,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            IconButton(
              tooltip: 'الإشعارات',
              onPressed: () => _openNotifications(context),
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'القائمة',
              icon: const Icon(
                Icons.menu_rounded,
                color: AppColors.primary,
                size: 28,
              ),
              onSelected: (value) {
                _handleMenuSelection(context, value);
              },
              itemBuilder: (context) => const [
                PopupMenuItem<String>(
                  value: 'bookings',
                  child: Row(
                    children: [
                      Icon(Icons.receipt_long_outlined),
                      SizedBox(width: 12),
                      Text('حجوزاتي'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'payments',
                  child: Row(
                    children: [
                      Icon(Icons.account_balance_wallet_outlined),
                      SizedBox(width: 12),
                      Text('مدفوعاتي'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'chats',
                  child: Row(
                    children: [
                      Icon(Icons.chat_bubble_outline_rounded),
                      SizedBox(width: 12),
                      Text('محادثاتي'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'events',
                  child: Row(
                    children: [
                      Icon(Icons.event_note_outlined),
                      SizedBox(width: 12),
                      Text('مناسباتي'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'favorites',
                  child: Row(
                    children: [
                      Icon(Icons.favorite_border_rounded),
                      SizedBox(width: 12),
                      Text('المفضلة'),
                    ],
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded),
                      SizedBox(width: 12),
                      Text('تسجيل الخروج'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (userId != null)
                  StreamBuilder<UserModel?>(
                    stream: UserService().watchUser(userId),
                    builder: (context, snapshot) {
                      final name = snapshot.data?.name.trim() ?? '';

                      final firstName = name.isEmpty
                          ? 'بك'
                          : 'يا ${name.split(RegExp(r'\s+')).first}';

                      return Text(
                        'أهلًا $firstName!',
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      );
                    },
                  )
                else
                  const Text(
                    'أهلًا بك!',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),

                const SizedBox(height: 8),

                const Text(
                  'كل مناسبة جميلة تبدأ بميعاد',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 28),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.celebration_outlined,
                        size: 43,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'خططي لمناسبتك بكل سهولة',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'اكتشفي الخدمات المناسبة لمناسبتك '
                        'واختاري ما يناسب ذوقك وميزانيتك.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.7,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () => _openExplore(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: const Text(
                            'استكشفي الخدمات',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              color: AppColors.primary,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'توصيات مِيعاد الذكية',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'حددي نوع مناسبتك وميزانيتك ومدينتك، '
                        'ودعي مِيعاد يساعدك في اكتشاف '
                        'الخدمات الأنسب لك.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: () => _openAIRecommendations(context),
                          icon: const Icon(Icons.auto_awesome),
                          label: const Text(
                            'اكتشفي توصياتي',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                const Text(
                  'مناسباتي',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 15),

                InkWell(
                  onTap: () => _openMyEvents(context),
                  borderRadius: BorderRadius.circular(22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.event_note_outlined,
                            color: AppColors.primary,
                            size: 33,
                          ),
                        ),
                        const SizedBox(width: 15),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'إدارة مناسباتي',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'تابعي مناسباتك وميزانياتها',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                const Text(
                  'اكتشفي خدمات المناسبات',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 17),

                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 13,
                  mainAxisSpacing: 13,
                  childAspectRatio: 1.25,
                  children: [
                    _categoryCard(
                      context,
                      'قاعات المناسبات',
                      Icons.maps_home_work_outlined,
                    ),
                    _categoryCard(
                      context,
                      'التصوير',
                      Icons.camera_alt_outlined,
                    ),
                    _categoryCard(
                      context,
                      'الضيافة',
                      Icons.restaurant_outlined,
                    ),
                    _categoryCard(
                      context,
                      'الورد والتنسيق',
                      Icons.local_florist_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: () => _openExplore(context),
                    icon: const Icon(Icons.search_rounded),
                    label: const Text(
                      'تصفحي جميع الخدمات',
                      style: TextStyle(fontSize: 17),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryCard(BuildContext context, String title, IconData icon) {
    return InkWell(
      onTap: () => _openExplore(context, category: title),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 38, color: AppColors.primary),
            const SizedBox(height: 13),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
