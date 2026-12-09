import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_colors.dart';
import '../widgets/meeaad_logo.dart';
import 'phone_login_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _businessNameController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  String _selectedRole = 'customer';

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signup() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    final auth = FirebaseAuth.instance;
    final firestore = FirebaseFirestore.instance;

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final businessName = _businessNameController.text.trim();
    final role = _selectedRole;

    User? createdUser;
    bool profileSaved = false;

    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw StateError('تعذر إنشاء الحساب');
      }

      createdUser = user;

      final uid = user.uid;

      final batch = firestore.batch();
      final timestamp = FieldValue.serverTimestamp();

      final userRef = firestore.collection('users').doc(uid);

      final vendorRef = firestore.collection('vendors').doc(uid);

      batch.set(userRef, {
        'id': uid,
        'name': name,
        'email': email,
        'phone': '',
        'userType': role,
        'profileImageUrl': null,
        'createdAt': timestamp,
        'updatedAt': timestamp,
      });

      if (role == 'vendor') {
        batch.set(vendorRef, {
          'userId': uid,
          'businessName': businessName,
          'email': email,
          'category': '',
          'description': '',
          'location': '',
          'phone': '',
          'profileImageUrl': '',
          'rating': 0,
          'createdAt': timestamp,
          'updatedAt': timestamp,
        });
      }

      await batch.commit();

      profileSaved = true;

      try {
        await user.updateDisplayName(name);
      } catch (e) {
        debugPrint('DISPLAY NAME WARNING: $e');
      }

      if (!mounted) return;

      _showMessage('تم إنشاء الحساب بنجاح');

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'email-already-in-use':
          message = 'البريد الإلكتروني مسجل مسبقًا';
          break;

        case 'weak-password':
          message = 'كلمة المرور ضعيفة';
          break;

        case 'invalid-email':
          message = 'البريد الإلكتروني غير صحيح';
          break;

        case 'network-request-failed':
          message = 'تحقق من اتصالك بالإنترنت';
          break;

        case 'operation-not-allowed':
          message = 'التسجيل بالبريد الإلكتروني غير مفعّل';
          break;

        default:
          message = 'تعذر إنشاء الحساب';
      }

      _showMessage(message);
    } on FirebaseException catch (e) {
      debugPrint('SIGNUP FIRESTORE ERROR: ${e.code}');

      _showMessage('تعذر حفظ بيانات الحساب');
    } catch (e) {
      debugPrint('SIGNUP ERROR: $e');

      _showMessage('حدث خطأ أثناء إنشاء الحساب');
    } finally {
      if (!profileSaved &&
          createdUser != null &&
          auth.currentUser?.uid == createdUser.uid) {
        try {
          await auth.signOut();
        } catch (e) {
          debugPrint('SIGNOUT ERROR: $e');
        }
      }

      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openPhoneSignup() {
    if (_isLoading) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PhoneLoginScreen(initialRole: _selectedRole),
      ),
    );
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error, width: 2),
      ),
    );
  }

  Widget _roleCard({
    required String role,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _selectedRole == role;

    return InkWell(
      onTap: _isLoading
          ? null
          : () {
              setState(() {
                _selectedRole = role;
              });
            },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 130),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.secondary : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 30, color: AppColors.textPrimary),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: selected ? AppColors.success : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneButton() {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: OutlinedButton.icon(
        onPressed: _isLoading ? null : _openPhoneSignup,
        icon: const Icon(Icons.phone_android_outlined),
        label: const Text(
          'إنشاء حساب برقم الجوال',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.textSecondary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _businessNameController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.accent,
          appBar: AppBar(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            centerTitle: true,
            title: const Text('إنشاء حساب'),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    children: [
                      const MeeaadLogo(width: 250, height: 130),
                      const SizedBox(height: 10),
                      const Text(
                        'أنشئ حسابك وابدأ رحلتك مع ميعاد',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.shadow,
                              blurRadius: 18,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'إنشاء حساب جديد',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),

                              const SizedBox(height: 24),

                              _buildPhoneButton(),

                              const SizedBox(height: 10),

                              const Text(
                                'سجل باستخدام رمز التحقق '
                                'دون الحاجة إلى بريد إلكتروني',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.7,
                                  color: AppColors.textSecondary,
                                ),
                              ),

                              const SizedBox(height: 22),

                              const Row(
                                children: [
                                  Expanded(
                                    child: Divider(color: AppColors.border),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'أو التسجيل بالبريد',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(color: AppColors.border),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              const Text(
                                'نوع الحساب',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),

                              const SizedBox(height: 12),

                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _roleCard(
                                      role: 'customer',
                                      title: 'عميل',
                                      subtitle: 'تخطيط المناسبات',
                                      icon: Icons.person_outline,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _roleCard(
                                      role: 'vendor',
                                      title: 'مزود خدمة',
                                      subtitle: 'عرض وإدارة الخدمات',
                                      icon: Icons.storefront_outlined,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 22),

                              TextFormField(
                                controller: _nameController,
                                enabled: !_isLoading,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(
                                  hint: 'الاسم الكامل',
                                  icon: Icons.person_outline,
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'يرجى إدخال الاسم الكامل';
                                  }

                                  return null;
                                },
                              ),

                              if (_selectedRole == 'vendor') ...[
                                const SizedBox(height: 16),

                                TextFormField(
                                  controller: _businessNameController,
                                  enabled: !_isLoading,
                                  textInputAction: TextInputAction.next,
                                  decoration: _decoration(
                                    hint: 'اسم النشاط التجاري',
                                    icon: Icons.storefront_outlined,
                                  ),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'يرجى إدخال اسم النشاط التجاري';
                                    }

                                    return null;
                                  },
                                ),
                              ],

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _emailController,
                                enabled: !_isLoading,
                                keyboardType: TextInputType.emailAddress,
                                textDirection: TextDirection.ltr,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(
                                  hint: 'البريد الإلكتروني',
                                  icon: Icons.email_outlined,
                                ),
                                validator: (value) {
                                  final email = value?.trim() ?? '';

                                  if (email.isEmpty) {
                                    return 'أدخل البريد الإلكتروني';
                                  }

                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(email)) {
                                    return 'البريد الإلكتروني غير صحيح';
                                  }

                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _passwordController,
                                enabled: !_isLoading,
                                obscureText: _obscurePassword,
                                textDirection: TextDirection.ltr,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(
                                  hint: 'كلمة المرور',
                                  icon: Icons.lock_outline,
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.length < 6) {
                                    return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                                  }

                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _confirmPasswordController,
                                enabled: !_isLoading,
                                obscureText: _obscureConfirmPassword,
                                textDirection: TextDirection.ltr,
                                textInputAction: TextInputAction.done,
                                decoration: _decoration(
                                  hint: 'تأكيد كلمة المرور',
                                  icon: Icons.lock_reset_outlined,
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _obscureConfirmPassword =
                                            !_obscureConfirmPassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscureConfirmPassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'يرجى تأكيد كلمة المرور';
                                  }

                                  if (value != _passwordController.text) {
                                    return 'كلمتا المرور غير متطابقتين';
                                  }

                                  return null;
                                },
                              ),

                              const SizedBox(height: 24),

                              SizedBox(
                                height: 55,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _signup,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: AppColors.textPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          height: 23,
                                          width: 23,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: AppColors.textPrimary,
                                          ),
                                        )
                                      : const Text(
                                          'إنشاء حساب بالبريد',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              TextButton(
                                onPressed: _isLoading
                                    ? null
                                    : () {
                                        Navigator.of(context).pop();
                                      },
                                child: const Text(
                                  'لديك حساب بالفعل؟ العودة',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
