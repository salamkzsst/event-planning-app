import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/service_list_screen.dart';
import '../bookings/booking_requests_screen.dart';
import '../payments/vendor_payments_screen.dart';
import '../chats/vendor_chats_screen.dart';
import '../profile/vendor_profile_screen.dart';

import '../../screens/profile_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../theme/app_colors.dart';

class DashboardEntryScreen extends StatelessWidget {
  const DashboardEntryScreen({super.key});

  static const Color peach = AppColors.primary;
  static const Color background = AppColors.background;
  static const Color darkText = AppColors.textPrimary;

  // Logout

  Future<void> _logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذر تسجيل الخروج')));
    }
  }

  // Personal Profile

  void _openProfile(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  // Business Profile

  void _openBusinessProfile(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const VendorProfileScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,

        appBar: AppBar(
          backgroundColor: peach,
          foregroundColor: darkText,
          elevation: 0,

          title: const Text(
            'لوحة تحكم مزود الخدمة',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),

          actions: [
            IconButton(
              tooltip: 'الملف الشخصي',
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: user == null ? null : () => _openProfile(context),
            ),

            IconButton(
              tooltip: 'تسجيل الخروج',
              icon: const Icon(Icons.logout),
              onPressed: () => _logout(context),
            ),
          ],
        ),

        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Welcome Section

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: peach,
                  borderRadius: BorderRadius.circular(20),
                ),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مرحبًا بك في مِيعاد!',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),

                    if (user?.displayName?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 8),

                      Text(
                        user!.displayName!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: darkText,
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),

                    const Text(
                      'من هنا يمكنك إدارة خدماتك '
                      'ومتابعة نشاطك.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Account Security
              if (user != null)
                StreamBuilder<User?>(
                  stream: FirebaseAuth.instance.userChanges(),

                  builder: (context, snapshot) {
                    final authUser = FirebaseAuth.instance.currentUser;

                    final isVerified =
                        authUser?.uid == user.uid &&
                        authUser?.phoneNumber?.isNotEmpty == true;

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),

                      child: Row(
                        children: [
                          Icon(
                            isVerified
                                ? Icons.verified_user_outlined
                                : Icons.phonelink_lock_outlined,
                            size: 32,
                            color: isVerified ? AppColors.success : darkText,
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isVerified
                                      ? 'رقم الجوال موثق'
                                      : 'اربط رقم جوالك',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: darkText,
                                  ),
                                ),

                                const SizedBox(height: 6),

                                Text(
                                  isVerified
                                      ? 'يمكنك الدخول باستخدام '
                                            'رمز التحقق'
                                      : 'فعّل تسجيل الدخول '
                                            'برقم الجوال',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          TextButton(
                            onPressed: () => _openProfile(context),
                            child: Text(
                              isVerified ? 'عرض' : 'ربط',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: darkText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

              const SizedBox(height: 26),

              // Statistics
              const Text(
                'نظرة عامة',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 12),

              if (user == null)
                const Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'الخدمات',
                        value: '—',
                        icon: Icons.design_services_outlined,
                      ),
                    ),

                    SizedBox(width: 8),

                    Expanded(
                      child: _StatCard(
                        title: 'الحجوزات',
                        value: '—',
                        icon: Icons.calendar_month_outlined,
                      ),
                    ),

                    SizedBox(width: 8),

                    Expanded(
                      child: _StatCard(
                        title: 'قيد الانتظار',
                        value: '—',
                        icon: Icons.pending_actions_outlined,
                      ),
                    ),
                  ],
                )
              else
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('services')
                      .where('providerId', isEqualTo: user.uid)
                      .snapshots(),

                  builder: (context, serviceSnapshot) {
                    final serviceCount = serviceSnapshot.hasData
                        ? serviceSnapshot.data!.docs.length.toString()
                        : '—';

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('bookings')
                          .where('vendorId', isEqualTo: user.uid)
                          .snapshots(),

                      builder: (context, bookingSnapshot) {
                        String bookingCount = '—';
                        String pendingCount = '—';

                        if (bookingSnapshot.hasData) {
                          final bookings = bookingSnapshot.data!.docs;

                          bookingCount = bookings.length.toString();

                          pendingCount = bookings
                              .where((doc) => doc.data()['status'] == 'pending')
                              .length
                              .toString();
                        }

                        return Row(
                          children: [
                            Expanded(
                              child: _StatCard(
                                title: 'الخدمات',
                                value: serviceCount,
                                icon: Icons.design_services_outlined,
                              ),
                            ),

                            const SizedBox(width: 8),

                            Expanded(
                              child: _StatCard(
                                title: 'الحجوزات',
                                value: bookingCount,
                                icon: Icons.calendar_month_outlined,
                              ),
                            ),

                            const SizedBox(width: 8),

                            Expanded(
                              child: _StatCard(
                                title: 'قيد الانتظار',
                                value: pendingCount,
                                icon: Icons.pending_actions_outlined,
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),

              const SizedBox(height: 28),

              // Management Section
              const Text(
                'إدارة حساب المزود',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),

              const SizedBox(height: 12),

              // Business Profile
              _SectionTile(
                title: 'الملف التجاري',
                subtitle:
                    'إدارة اسم النشاط والصورة والتصنيف '
                    'وبيانات التواصل التجاري',
                icon: Icons.store_mall_directory_outlined,
                onTap: user == null
                    ? null
                    : () => _openBusinessProfile(context),
              ),

              const SizedBox(height: 10),

              // Personal Profile
              _SectionTile(
                title: 'الملف الشخصي وأمان الحساب',
                subtitle: 'إدارة معلومات الحساب وربط رقم الجوال',
                icon: Icons.manage_accounts_outlined,
                onTap: user == null ? null : () => _openProfile(context),
              ),

              const SizedBox(height: 10),

              // Services
              _SectionTile(
                title: 'إدارة الخدمات',
                subtitle: 'إضافة وتعديل وحذف الخدمات',
                icon: Icons.storefront_outlined,

                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ServiceListScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 10),

              // Booking Requests
              _SectionTile(
                title: 'طلبات الحجز',
                subtitle: 'متابعة حجوزات العملاء',
                icon: Icons.event_note_outlined,

                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BookingRequestsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 10),

              // Vendor Payments
              _SectionTile(
                title: 'المدفوعات المستلمة',
                subtitle:
                    'متابعة المدفوعات التجريبية '
                    'والعربون والمبالغ المستلمة',
                icon: Icons.account_balance_wallet_outlined,
                onTap: user == null
                    ? null
                    : () {
                        if (FirebaseAuth.instance.currentUser?.uid !=
                            user.uid) {
                          return;
                        }

                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const VendorPaymentsScreen(),
                          ),
                        );
                      },
              ),

              const SizedBox(height: 10),

              // Vendor Chats
              _SectionTile(
                title: 'المحادثات',
                subtitle: 'التواصل مع العملاء',
                icon: Icons.chat_bubble_outline,

                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const VendorChatsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 10),

              // Notifications
              _SectionTile(
                title: 'الإشعارات',
                subtitle: 'متابعة الحجوزات والمدفوعات وآخر التحديثات',
                icon: Icons.notifications_none,
                onTap: user == null
                    ? null
                    : () {
                        if (FirebaseAuth.instance.currentUser?.uid !=
                            user.uid) {
                          return;
                        }

                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        );
                      },
              ),

              const SizedBox(height: 28),

              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.favorite_rounded,
                    size: 17,
                    color: AppColors.primary,
                  ),

                  SizedBox(width: 8),

                  Text(
                    'ميعاد، شريك نجاح مناسباتك',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// Statistics Card

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),

      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        children: [
          Icon(icon, color: AppColors.textPrimary, size: 26),

          const SizedBox(height: 10),

          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// Management Section Tile

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),

      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),

        child: Container(
          padding: const EdgeInsets.all(16),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),

          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(icon, color: AppColors.textPrimary, size: 25),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              if (onTap != null)
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
