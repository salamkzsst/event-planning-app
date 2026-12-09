import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login_screen.dart';
import 'signup_screen.dart';
import 'phone_signup_screen.dart';
import 'home_screen.dart';

import '../provider/dashboard/dashboard_entry_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/meeaad_logo.dart';
import '../services/phone_signup_session.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final _authStream = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _StatusScreen(message: 'تعذر التحقق من تسجيل الدخول');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _StatusScreen(
            message: 'جاري تحميل الحساب...',
            loading: true,
            showSignOut: false,
          );
        }

        final user = snapshot.data;

        if (user == null) {
          PhoneSignupSession.clear();
          return const AuthWelcomeScreen();
        }

        return _UserProfileGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

class _UserProfileGate extends StatefulWidget {
  final String uid;

  const _UserProfileGate({super.key, required this.uid});

  @override
  State<_UserProfileGate> createState() => _UserProfileGateState();
}

class _UserProfileGateState extends State<_UserProfileGate> {
  late final _profileStream = FirebaseFirestore.instance
      .collection('users')
      .doc(widget.uid)
      .snapshots(includeMetadataChanges: true);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _StatusScreen(
            message:
                'تعذر تحميل بيانات الحساب. '
                'تحقق من الاتصال والصلاحيات.',
          );
        }

        final doc = snapshot.data;

        if (doc == null || doc.metadata.hasPendingWrites) {
          return const _StatusScreen(
            message: 'جاري تحميل بيانات الحساب...',
            loading: true,
            showSignOut: false,
          );
        }

        if (!doc.exists) {
          if (doc.metadata.isFromCache) {
            return const _StatusScreen(
              message: 'جاري التحقق من بيانات الحساب...',
              loading: true,
            );
          }

          final user = FirebaseAuth.instance.currentUser;

          final isPhoneAccount =
              user?.uid == widget.uid &&
              user?.phoneNumber?.isNotEmpty == true &&
              (user?.email ?? '').isEmpty;

          if (isPhoneAccount) {
            return PhoneSignupScreen(
              initialRole: PhoneSignupSession.selectedRole,
            );
          }

          return const _StatusScreen(
            message:
                'لم تكتمل بيانات الحساب بعد. '
                'إذا كنت تنشئ حسابًا، انتظر حفظ البيانات.',
            loading: true,
          );
        }

        final data = doc.data();

        final role = (data?['userType'] ?? data?['role'])
            ?.toString()
            .trim()
            .toLowerCase();

        if (role == 'customer') {
          PhoneSignupSession.clear();
          return const HomeScreen();
        }

        if (role == 'vendor') {
          PhoneSignupSession.clear();
          return const DashboardEntryScreen();
        }

        return const _StatusScreen(message: 'نوع الحساب غير مدعوم');
      },
    );
  }
}

class _StatusScreen extends StatelessWidget {
  final String message;
  final bool loading;
  final bool showSignOut;

  const _StatusScreen({
    required this.message,
    this.loading = false,
    this.showSignOut = true,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MeeaadLogo(width: 240, height: 120),
                  if (!loading)
                    const Icon(
                      Icons.info_outline,
                      size: 36,
                      color: AppColors.textSecondary,
                    ),

                  const SizedBox(height: 24),

                  if (loading)
                    const CircularProgressIndicator(color: AppColors.primary),

                  const SizedBox(height: 20),

                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.7,
                      color: AppColors.textSecondary,
                    ),
                  ),

                  if (showSignOut) ...[
                    const SizedBox(height: 24),

                    OutlinedButton(
                      onPressed: () async {
                        try {
                          await FirebaseAuth.instance.signOut();
                        } catch (e) {
                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تعذر تسجيل الخروج')),
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.primary),
                      ),
                      child: const Text('العودة لتسجيل الدخول'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthWelcomeScreen extends StatelessWidget {
  const AuthWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: MeeaadLogo(width: 300, height: 160)),

                    const SizedBox(height: 14),

                    const Text(
                      'كل مناسبة جميلة تبدأ بميعاد',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      'خطط لمناسبتك بكل سهولة، '
                      'واكتشف الخدمات التي تناسب '
                      'ذوقك وميزانيتك.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.8,
                        color: AppColors.textSecondary,
                      ),
                    ),

                    const SizedBox(height: 55),

                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LoginScreen(),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'تسجيل الدخول',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 17),

                    SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(
                            color: AppColors.primary,
                            width: 1.6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          'إنشاء حساب جديد',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 35),

                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: AppColors.primary,
                          size: 17,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'لأن مناسباتك تستحق الأفضل',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
