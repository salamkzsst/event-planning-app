import 'package:flutter/material.dart';

import 'main_navigation_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  bool _obscurePassword = true;

  static const Color peach = Color(0xFFF9B48E);
  static const Color darkPeach = Color(0xFFF0A27A);

  static const Color backgroundTop = Color(0xFFFFF4EE);
  static const Color backgroundBottom = Color(0xFFFDE3D5);

  static const Color textDark = Color(0xFF3A2E2A);
  static const Color textSecondary = Color(0xFF7A6A63);

  static const Color white = Color(0xFFFFFFFF);
  static const Color errorColor = Color(0xFFD32F2F);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => const MainNavigationScreen(),
      ),
    );
  }

  void _openSignup() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SignupScreen(),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: textSecondary,
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        color: darkPeach,
        size: 22,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: peach,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: errorColor,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: errorColor,
        ),
      ),
      errorStyle: const TextStyle(
        color: errorColor,
        fontSize: 12,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                backgroundTop,
                backgroundBottom,
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 430,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        children: [
                          const Text(
                            'ميعاد',
                            style: TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w300,
                              color: darkPeach,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.access_time_rounded,
                            size: 28,
                            color: darkPeach,
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'خطّط مناسبتك بذكاء',
                        style: TextStyle(
                          fontSize: 14,
                          color: textSecondary,
                        ),
                      ),

                      const SizedBox(height: 28),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: white.withValues(alpha: 0.75),
                          borderRadius:
                              BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: darkPeach.withValues(
                                alpha: 0.12,
                              ),
                              blurRadius: 25,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: peach,
                                        borderRadius:
                                            BorderRadius.circular(
                                          16,
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'تسجيل الدخول',
                                          style: TextStyle(
                                            color: white,
                                            fontSize: 14,
                                            fontWeight:
                                                FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Material(
                                      color:
                                          white.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius:
                                          BorderRadius.circular(
                                        16,
                                      ),
                                      child: InkWell(
                                        onTap: _openSignup,
                                        borderRadius:
                                            BorderRadius.circular(
                                          16,
                                        ),
                                        child: const SizedBox(
                                          height: 48,
                                          child: Center(
                                            child: Text(
                                              'إنشاء حساب',
                                              style: TextStyle(
                                                color: textDark,
                                                fontSize: 14,
                                                fontWeight:
                                                    FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              TextFormField(
                                controller: _emailController,
                                keyboardType:
                                    TextInputType.emailAddress,
                                textDirection:
                                    TextDirection.rtl,
                                decoration: _inputDecoration(
                                  hintText:
                                      'البريد الإلكتروني',
                                  icon:
                                      Icons.email_outlined,
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return
                                        'البريد الإلكتروني مطلوب';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller:
                                    _passwordController,
                                obscureText:
                                    _obscurePassword,
                                textDirection:
                                    TextDirection.rtl,
                                onFieldSubmitted: (_) =>
                                    _login(),
                                decoration: _inputDecoration(
                                  hintText: 'كلمة المرور',
                                  icon:
                                      Icons.lock_outline,
                                  suffixIcon: IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword =
                                            !_obscurePassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons
                                              .visibility_outlined
                                          : Icons
                                              .visibility_off_outlined,
                                      color: darkPeach,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return
                                        'كلمة المرور مطلوبة';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 22),

                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _login,
                                  style:
                                      ElevatedButton.styleFrom(
                                    backgroundColor: peach,
                                    foregroundColor: white,
                                    elevation: 0,
                                    shape:
                                        RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(
                                        16,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'تسجيل الدخول',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight:
                                          FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 24),

                              Row(
                                children: [
                                  const Expanded(
                                    child: Divider(
                                      color:
                                          Color(0xFFD9D2CE),
                                    ),
                                  ),
                                  const Padding(
                                    padding:
                                        EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'أو',
                                      style: TextStyle(
                                        color: textSecondary,
                                      ),
                                    ),
                                  ),
                                  const Expanded(
                                    child: Divider(
                                      color:
                                          Color(0xFFD9D2CE),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 18),

                              SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  onPressed: () {},
                                  style:
                                      OutlinedButton.styleFrom(
                                    backgroundColor: white,
                                    foregroundColor: textDark,
                                    side: BorderSide.none,
                                    shape:
                                        RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(
                                        16,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'متابعة مع Google',
                                  ),
                                ),
                              ),

                              const SizedBox(height: 10),

                              SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  onPressed: () {},
                                  style:
                                      OutlinedButton.styleFrom(
                                    backgroundColor: white,
                                    foregroundColor: textDark,
                                    side: BorderSide.none,
                                    shape:
                                        RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(
                                        16,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'متابعة مع Apple',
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