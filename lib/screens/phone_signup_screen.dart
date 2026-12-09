import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/phone_auth_service.dart';
import '../theme/app_colors.dart';

class PhoneSignupScreen extends StatefulWidget {
  final String? initialRole;

  const PhoneSignupScreen({super.key, this.initialRole});

  @override
  State<PhoneSignupScreen> createState() => _PhoneSignupScreenState();
}

class _PhoneSignupScreenState extends State<PhoneSignupScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _businessNameController = TextEditingController();

  final _phoneAuth = PhoneAuthService();

  String? _selectedRole;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    if (widget.initialRole == 'customer' || widget.initialRole == 'vendor') {
      _selectedRole = widget.initialRole;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _completeSignup() async {
    if (_isLoading) return;

    final role = _selectedRole;

    if (role == null || (role != 'customer' && role != 'vendor')) {
      _showMessage('يرجى اختيار نوع الحساب أولًا');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final name = _nameController.text.trim();

    final businessName = _businessNameController.text.trim();

    if (role == 'vendor' && businessName.isEmpty) {
      _showMessage('يرجى إدخال اسم النشاط التجاري');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      debugPrint('PHONE SIGNUP ROLE: $role');

      await _phoneAuth.createPhoneProfile(
        name: name,
        userType: role,
        businessName: role == 'vendor' ? businessName : '',
      );

      try {
        await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
      } catch (e) {
        debugPrint('DISPLAY NAME WARNING: $e');
      }

      if (!mounted) return;

      _showMessage(
        role == 'vendor'
            ? 'تم إنشاء حساب مزود الخدمة بنجاح'
            : 'تم إنشاء حساب العميل بنجاح',
      );

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      _showMessage(PhoneAuthService.getErrorMessage(e));
    } on StateError catch (e) {
      _showMessage(e.message);
    } on ArgumentError catch (e) {
      _showMessage(e.message.toString());
    } catch (e) {
      debugPrint('PHONE SIGNUP ERROR: $e');

      _showMessage('تعذر حفظ بيانات الحساب، حاول مرة أخرى');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancelSignup() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await _phoneAuth.signOut();

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      _showMessage('تعذر تسجيل الخروج');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  InputDecoration _decoration({required String label, required IconData icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.muted),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.all(18),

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
    );
  }

  Widget _roleCard({
    required String role,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _selectedRole == role;

    return Semantics(
      selected: selected,
      button: true,

      child: Material(
        color: selected ? AppColors.secondary : AppColors.white,

        borderRadius: BorderRadius.circular(16),

        child: InkWell(
          borderRadius: BorderRadius.circular(16),

          onTap: _isLoading
              ? null
              : () {
                  setState(() {
                    _selectedRole = role;
                  });
                },

          child: Container(
            constraints: const BoxConstraints(minHeight: 155),

            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),

              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,

                width: selected ? 2 : 1,
              ),
            ),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Icon(icon, size: 34, color: AppColors.textPrimary),

                const SizedBox(height: 10),

                Text(
                  title,
                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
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

                const SizedBox(height: 10),

                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,

                  color: selected ? AppColors.success : AppColors.muted,

                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectedRoleNotice() {
    final role = _selectedRole;

    final String message;

    if (role == 'vendor') {
      message = 'سيتم إنشاء حساب مزود خدمة';
    } else if (role == 'customer') {
      message = 'سيتم إنشاء حساب عميل';
    } else {
      message = 'اختيار نوع الحساب مطلوب للمتابعة';
    }

    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        children: [
          Icon(
            role == null ? Icons.info_outline : Icons.check_circle_outline,

            color: role == null ? AppColors.textSecondary : AppColors.success,

            size: 22,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,

              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _businessNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = FirebaseAuth.instance.currentUser?.phoneNumber ?? '';

    final isVendor = _selectedRole == 'vendor';

    final canSubmit = !_isLoading && _selectedRole != null;

    return PopScope(
      canPop: false,

      child: Directionality(
        textDirection: TextDirection.rtl,

        child: Scaffold(
          backgroundColor: AppColors.accent,

          appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            centerTitle: true,
            title: const Text('استكمال التسجيل'),
          ),

          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),

                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),

                  child: Column(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 75,
                        color: AppColors.success,
                      ),

                      const SizedBox(height: 16),

                      const Text(
                        'أهلًا بك في ميعاد',

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'تم التحقق من رقم جوالك بنجاح، '
                        'اختر نوع حسابك وأكمل بياناتك',

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          fontSize: 15,
                          height: 1.7,
                          color: AppColors.textSecondary,
                        ),
                      ),

                      const SizedBox(height: 25),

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
                              Container(
                                padding: const EdgeInsets.all(14),

                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(14),
                                ),

                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.verified,
                                      color: AppColors.success,
                                    ),

                                    const SizedBox(width: 10),

                                    Expanded(
                                      child: Text(
                                        phone,
                                        textDirection: TextDirection.ltr,

                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),

                                    const Text(
                                      'رقم موثق',

                                      style: TextStyle(
                                        color: AppColors.success,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 24),

                              const Text(
                                'اختر نوع حسابك *',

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

                              const SizedBox(height: 14),

                              _selectedRoleNotice(),

                              const SizedBox(height: 24),

                              TextFormField(
                                controller: _nameController,
                                enabled: !_isLoading,

                                textInputAction: isVendor
                                    ? TextInputAction.next
                                    : TextInputAction.done,

                                decoration: _decoration(
                                  label: 'الاسم الكامل',
                                  icon: Icons.person_outline,
                                ),

                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'يرجى إدخال الاسم الكامل';
                                  }

                                  return null;
                                },
                              ),

                              if (isVendor) ...[
                                const SizedBox(height: 16),

                                TextFormField(
                                  controller: _businessNameController,

                                  enabled: !_isLoading,

                                  textInputAction: TextInputAction.done,

                                  decoration: _decoration(
                                    label: 'اسم النشاط التجاري',
                                    icon: Icons.storefront_outlined,
                                  ),

                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'يرجى إدخال اسم النشاط التجاري';
                                    }

                                    return null;
                                  },
                                ),

                                const SizedBox(height: 12),

                                const Text(
                                  'سيتم إنشاء ملف لنشاطك التجاري '
                                  'لتتمكن من إضافة الخدمات '
                                  'واستقبال الحجوزات.',

                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.6,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),

                              SizedBox(
                                height: 55,

                                child: ElevatedButton(
                                  onPressed: canSubmit ? _completeSignup : null,

                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,

                                    foregroundColor: AppColors.textPrimary,

                                    disabledBackgroundColor: AppColors.border,

                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),

                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 23,
                                          height: 23,

                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: AppColors.textPrimary,
                                          ),
                                        )
                                      : Text(
                                          _selectedRole == null
                                              ? 'اختر نوع الحساب'
                                              : isVendor
                                              ? 'إنشاء حساب مزود خدمة'
                                              : 'إنشاء حساب عميل',

                                          textAlign: TextAlign.center,

                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(height: 12),

                              TextButton(
                                onPressed: _isLoading ? null : _cancelSignup,

                                child: const Text(
                                  'إلغاء التسجيل',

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
