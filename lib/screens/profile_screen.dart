import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/user_service.dart';
import '../theme/app_colors.dart';
import 'link_phone_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserService _userService = UserService();
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  bool _isEditing = false;
  bool _isSaving = false;

  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  String get _verifiedPhone =>
      FirebaseAuth.instance.currentUser?.phoneNumber ?? '';

  bool get _isPhoneVerified => _verifiedPhone.isNotEmpty;

  late final Stream<UserModel?>? _userStream = _userId == null
      ? null
      : _userService.watchUser(_userId!);

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _startEditing(UserModel user) {
    _nameController.text = user.name;

    setState(() {
      _isEditing = true;
    });
  }

  void _cancelEditing() {
    setState(() {
      _isEditing = false;
    });
  }

  Future<void> _saveProfile(UserModel user) async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }

    final currentUserId = _userId;

    if (currentUserId == null || currentUserId != user.id) {
      _showMessage('تعذر التحقق من حساب المستخدم');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
    });

    try {
      final name = _nameController.text.trim();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserId)
          .update({'name': name, 'updatedAt': FieldValue.serverTimestamp()});

      try {
        final authUser = FirebaseAuth.instance.currentUser;

        if (authUser?.uid == currentUserId) {
          await authUser?.updateDisplayName(name);
        }
      } catch (e) {
        debugPrint('DISPLAY NAME WARNING: $e');
      }

      if (!mounted) return;

      setState(() {
        _isEditing = false;
      });

      _showMessage('تم تحديث الملف الشخصي بنجاح');
    } catch (e) {
      debugPrint('PROFILE UPDATE ERROR: $e');

      _showMessage('تعذر حفظ التعديلات');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _openLinkPhone() async {
    if (_isSaving || _isEditing) return;

    final uid = _userId;

    if (uid == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const LinkPhoneScreen()));

    if (!mounted) return;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user?.uid == uid) {
        await user?.reload();
      }
    } catch (e) {
      debugPrint('PROFILE RELOAD ERROR: $e');
    }

    if (!mounted) return;

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final userId = _userId;

    return PopScope(
      canPop: !_isSaving,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('الملف الشخصي'),
            centerTitle: true,
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
          ),
          body: userId == null
              ? _messageView('يجب تسجيل الدخول أولًا')
              : StreamBuilder<UserModel?>(
                  stream: _userStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      debugPrint('PROFILE ERROR: ${snapshot.error}');

                      return _messageView('تعذر تحميل بيانات المستخدم');
                    }

                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }

                    final user = snapshot.data;

                    if (user == null || user.id != userId) {
                      return _messageView('لم يتم العثور على الملف الشخصي');
                    }

                    return _profileContent(user);
                  },
                ),
        ),
      ),
    );
  }

  Widget _profileContent(UserModel user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            const SizedBox(height: 20),

            Container(
              width: 105,
              height: 105,
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                user.userType == 'vendor'
                    ? Icons.storefront_outlined
                    : Icons.person_rounded,
                size: 58,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              user.name.isEmpty ? 'مستخدم ميعاد' : user.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              user.userType == 'vendor' ? 'حساب مزود خدمة' : 'حساب عميل',
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
              ),
            ),

            const SizedBox(height: 30),

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'معلومات الحساب',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 22),

                  if (_isEditing) ...[
                    TextFormField(
                      controller: _nameController,
                      enabled: !_isSaving,
                      decoration: _inputDecoration(
                        'الاسم الكامل',
                        Icons.person_outline,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'يرجى إدخال الاسم';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 20),
                  ] else
                    _infoTile(Icons.person_outline, 'الاسم الكامل', user.name),

                  _infoTile(
                    Icons.email_outlined,
                    'البريد الإلكتروني',
                    user.email.isEmpty ? 'غير مضاف' : user.email,
                  ),

                  _infoTile(
                    Icons.phone_outlined,
                    'رقم جوال تسجيل الدخول',
                    _isPhoneVerified ? _verifiedPhone : 'لم يتم ربط رقم الجوال',
                  ),

                  if (!_isPhoneVerified && user.phone.isNotEmpty)
                    _infoTile(
                      Icons.phone_in_talk_outlined,
                      'رقم الجوال المسجل سابقًا',
                      '${user.phone} (غير موثق)',
                    ),

                  _infoTile(
                    Icons.badge_outlined,
                    'نوع الحساب',
                    user.userType == 'vendor' ? 'مزود خدمة' : 'عميل',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            _buildPhoneSecurityCard(user),

            const SizedBox(height: 25),

            if (_isEditing) ...[
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : () => _saveProfile(user),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.textPrimary,
                          ),
                        )
                      : const Text('حفظ التعديلات'),
                ),
              ),

              const SizedBox(height: 10),

              TextButton(
                onPressed: _isSaving ? null : _cancelEditing,
                child: const Text('إلغاء'),
              ),
            ] else
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => _startEditing(user),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('تعديل الملف الشخصي'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneSecurityCard(UserModel user) {
    final verified = _isPhoneVerified;

    final needsSync = verified && user.phone != _verifiedPhone;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                verified
                    ? Icons.verified_user_outlined
                    : Icons.phonelink_lock_outlined,
                color: verified ? AppColors.success : AppColors.textPrimary,
                size: 30,
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Text(
                  'أمان الحساب',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  verified ? 'موثق' : 'غير مرتبط',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: verified
                        ? AppColors.success
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Text(
            needsSync
                ? 'رقم جوالك موثق، لكن بيانات '
                      'الملف الشخصي تحتاج إلى مزامنة.'
                : verified
                ? 'رقم جوالك مرتبط بحسابك ويمكنك '
                      'استخدامه لتسجيل الدخول.'
                : 'اربط رقم جوالك بحسابك لتتمكن '
                      'من تسجيل الدخول باستخدام '
                      'رمز التحقق OTP.',
            style: const TextStyle(
              fontSize: 14,
              height: 1.8,
              color: AppColors.textSecondary,
            ),
          ),

          if (verified) ...[
            const SizedBox(height: 15),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.success,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      _verifiedPhone,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _isEditing || _isSaving ? null : _openLinkPhone,
              icon: Icon(verified ? Icons.security_outlined : Icons.link),
              label: Text(
                needsSync
                    ? 'مزامنة رقم الجوال'
                    : verified
                    ? 'إدارة رقم الجوال'
                    : 'ربط رقم الجوال',
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.muted),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),

          if (!verified) ...[
            const SizedBox(height: 12),

            const Text(
              'لن تتغير بيانات حسابك أو حجوزاتك '
              'أو محادثاتك عند ربط الجوال.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 25),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  value.isEmpty ? 'غير مضاف' : value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.primary),
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
    );
  }

  Widget _messageView(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
