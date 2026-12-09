import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/phone_auth_service.dart';
import '../services/phone_signup_session.dart';
import '../theme/app_colors.dart';

class PhoneLoginScreen extends StatefulWidget {
  final String? initialRole;

  const PhoneLoginScreen({super.key, this.initialRole});
  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  final _phoneAuth = PhoneAuthService();

  bool _isLoading = false;
  bool _isVerifying = false;
  bool _codeSent = false;
  bool _completed = false;

  String? _verificationId;
  String? _phoneNumber;
  int? _resendToken;

  int _requestId = 0;
  int _remainingSeconds = 0;

  Timer? _resendTimer;

  bool get _busy => _isLoading || _isVerifying;

  String _normalizeOtp(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    String result = value.trim();

    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabic[i], '$i');
      result = result.replaceAll(persian[i], '$i');
    }

    return result;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  void _startResendTimer() {
    _resendTimer?.cancel();

    setState(() {
      _remainingSeconds = 60;
    });

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        }

        if (_remainingSeconds == 0) {
          timer.cancel();
        }
      });
    });
  }

  bool _isActiveRequest(int requestId) {
    return mounted && requestId == _requestId && !_completed;
  }

  Future<void> _sendOtp({bool resend = false}) async {
    if (_busy || _completed) return;

    if (_remainingSeconds > 0) return;

    if (!resend && !_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    final requestId = ++_requestId;

    setState(() {
      _isLoading = true;
    });

    try {
      final phone = resend
          ? _phoneNumber!
          : PhoneAuthService.normalizePhoneNumber(_phoneController.text);

      _phoneNumber = phone;

      await _phoneAuth.sendOtp(
        phoneNumber: phone,

        resendToken: resend ? _resendToken : null,

        onVerificationCompleted: (credential) async {
          if (!_isActiveRequest(requestId)) return;

          await _authenticate(credential);
        },

        onVerificationFailed: (message) {
          if (!_isActiveRequest(requestId) || _isVerifying) {
            return;
          }

          setState(() {
            _isLoading = false;
          });

          _showMessage(message);
        },

        onCodeSent: (verificationId, resendToken) {
          if (!_isActiveRequest(requestId)) return;

          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _codeSent = true;
            _isLoading = false;
            _otpController.clear();
          });

          _startResendTimer();

          _showMessage('تم إرسال رمز التحقق');
        },

        onTimeout: (verificationId) {
          if (!_isActiveRequest(requestId)) return;

          setState(() {
            _verificationId = verificationId;
            _isLoading = false;
          });
        },
      );
    } on FirebaseAuthException catch (e) {
      if (!_isActiveRequest(requestId)) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(PhoneAuthService.getErrorMessage(e));
    } on FormatException catch (e) {
      if (!_isActiveRequest(requestId)) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(e.message);
    } catch (e) {
      if (!_isActiveRequest(requestId)) return;

      setState(() {
        _isLoading = false;
      });

      debugPrint('PHONE OTP ERROR: $e');

      _showMessage('تعذر إرسال رمز التحقق');
    }
  }

  Future<void> _verifyOtp() async {
    if (_busy || _completed) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final verificationId = _verificationId;

    if (verificationId == null) {
      _showMessage('يرجى طلب رمز تحقق جديد');
      return;
    }

    FocusScope.of(context).unfocus();

    try {
      final credential = _phoneAuth.createCredential(
        verificationId: verificationId,
        smsCode: _normalizeOtp(_otpController.text),
      );

      await _authenticate(credential);
    } on FormatException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _authenticate(PhoneAuthCredential credential) async {
    if (!mounted || _isVerifying || _completed) {
      return;
    }

    setState(() {
      _isVerifying = true;
      _isLoading = false;
    });

    try {
      PhoneSignupSession.start(widget.initialRole);
      final result = await _phoneAuth.signInWithPhone(credential: credential);

      if (result.user == null) {
        throw StateError('تعذر الحصول على بيانات الحساب');
      }

      _completed = true;
      _requestId++;

      _resendTimer?.cancel();

      if (!mounted) return;

      // SplashScreen determines whether the user
      // has an existing profile or needs registration.

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      PhoneSignupSession.clear();
      _showMessage(PhoneAuthService.getErrorMessage(e));
    } catch (e) {
      PhoneSignupSession.clear();
      debugPrint('PHONE LOGIN ERROR: $e');

      _showMessage('تعذر تسجيل الدخول، حاول مرة أخرى');
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _isLoading = false;
        });
      }
    }
  }

  void _changePhoneNumber() {
    if (_busy || _completed) return;

    _requestId++;

    setState(() {
      _codeSent = false;
      _verificationId = null;
      _resendToken = null;
      _phoneNumber = null;

      _otpController.clear();
    });
  }

  InputDecoration _decoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textSecondary),
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.error, width: 2),
      ),
    );
  }

  Widget _buildPhoneField() {
    return TextFormField(
      controller: _phoneController,
      enabled: !_busy,
      keyboardType: TextInputType.phone,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      autofillHints: const [AutofillHints.telephoneNumber],
      decoration: _decoration(
        hint: '05XXXXXXXX',
        icon: Icons.phone_android_outlined,
      ),
      validator: (value) {
        try {
          PhoneAuthService.normalizePhoneNumber(value ?? '');

          return null;
        } on FormatException catch (e) {
          return e.message;
        }
      },
    );
  }

  Widget _buildOtpField() {
    return TextFormField(
      controller: _otpController,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLength: 6,
      autofillHints: const [AutofillHints.oneTimeCode],
      style: const TextStyle(
        fontSize: 26,
        letterSpacing: 8,
        fontWeight: FontWeight.bold,
      ),
      decoration: _decoration(
        hint: '000000',
        icon: Icons.lock_outline,
      ).copyWith(counterText: ''),
      validator: (value) {
        final code = _normalizeOtp(value ?? '');

        if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
          return 'أدخل رمز التحقق المكون من 6 أرقام';
        }

        return null;
      },
    );
  }

  @override
  void dispose() {
    _requestId++;

    _resendTimer?.cancel();

    _phoneController.dispose();
    _otpController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit =
        !_busy && !_completed && (_codeSent || _remainingSeconds == 0);

    return PopScope(
      canPop: !_busy,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.accent,
          appBar: AppBar(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            centerTitle: true,
            title: Text(
              _codeSent ? 'التحقق من رقم الجوال' : 'المتابعة برقم الجوال',
            ),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    children: [
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          borderRadius: BorderRadius.circular(32),
                        ),
                        child: Icon(
                          _codeSent
                              ? Icons.verified_user_outlined
                              : Icons.phone_android_rounded,
                          size: 60,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'ميعاد',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 30),

                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(26),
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
                              Text(
                                _codeSent
                                    ? 'أدخل رمز التحقق'
                                    : 'مرحبًا بك في ميعاد',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),

                              const SizedBox(height: 12),

                              Text(
                                _codeSent
                                    ? 'تم إرسال رمز التحقق إلى رقم جوالك'
                                    : 'أدخل رقم جوالك لتسجيل الدخول أو إنشاء حساب جديد',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.7,
                                  color: AppColors.textSecondary,
                                ),
                              ),

                              if (_codeSent && _phoneNumber != null) ...[
                                const SizedBox(height: 12),

                                Text(
                                  _phoneNumber!,
                                  textDirection: TextDirection.ltr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],

                              const SizedBox(height: 26),

                              if (_codeSent)
                                _buildOtpField()
                              else
                                _buildPhoneField(),

                              const SizedBox(height: 24),

                              SizedBox(
                                height: 55,
                                child: ElevatedButton(
                                  onPressed: canSubmit
                                      ? () {
                                          if (_codeSent) {
                                            _verifyOtp();
                                          } else {
                                            _sendOtp();
                                          }
                                        }
                                      : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: AppColors.textPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: _busy
                                      ? const SizedBox(
                                          width: 23,
                                          height: 23,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: AppColors.textPrimary,
                                          ),
                                        )
                                      : Text(
                                          _codeSent
                                              ? 'تحقق ومتابعة'
                                              : _remainingSeconds > 0
                                              ? 'انتظر $_remainingSeconds ثانية'
                                              : 'إرسال رمز التحقق',
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              if (_codeSent) ...[
                                TextButton(
                                  onPressed: _busy || _remainingSeconds > 0
                                      ? null
                                      : () => _sendOtp(resend: true),
                                  child: Text(
                                    _remainingSeconds > 0
                                        ? 'إعادة الإرسال بعد $_remainingSeconds ثانية'
                                        : 'إعادة إرسال الرمز',
                                  ),
                                ),

                                TextButton(
                                  onPressed: _busy ? null : _changePhoneNumber,
                                  child: const Text(
                                    'تغيير رقم الجوال',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ] else ...[
                                const Text(
                                  'إذا كان لديك حساب بالبريد الإلكتروني، '
                                  'سجل الدخول إليه أولًا واربط رقم جوالك '
                                  'حتى تحتفظ ببيانات حسابك.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.7,
                                    color: AppColors.textSecondary,
                                  ),
                                ),

                                const SizedBox(height: 8),

                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () {
                                          Navigator.of(context).pop();
                                        },
                                  child: const Text(
                                    'العودة للتسجيل بالبريد الإلكتروني',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.security_outlined,
                            color: AppColors.textSecondary,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'التحقق من رقم الجوال',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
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
      ),
    );
  }
}
