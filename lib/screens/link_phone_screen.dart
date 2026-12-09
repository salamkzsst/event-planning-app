import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/phone_auth_service.dart';
import '../theme/app_colors.dart';

class LinkPhoneScreen extends StatefulWidget {
  const LinkPhoneScreen({super.key});

  @override
  State<LinkPhoneScreen> createState() => _LinkPhoneScreenState();
}

class _LinkPhoneScreenState extends State<LinkPhoneScreen> {
  final _formKey = GlobalKey<FormState>();

  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  final _phoneAuth = PhoneAuthService();

  final String? _initialUid = FirebaseAuth.instance.currentUser?.uid;

  bool _isSending = false;
  bool _isVerifying = false;
  bool _codeSent = false;
  bool _isLinked = false;
  bool _syncPending = false;

  String? _verificationId;
  String? _phoneNumber;
  int? _resendToken;

  int _requestId = 0;
  int _remainingSeconds = 0;

  Timer? _timer;

  bool get _busy => _isSending || _isVerifying;

  bool get _sameAccount =>
      _initialUid != null &&
      FirebaseAuth.instance.currentUser?.uid == _initialUid;

  @override
  void initState() {
    super.initState();

    final phone = FirebaseAuth.instance.currentUser?.phoneNumber;

    if (phone != null && phone.isNotEmpty) {
      _phoneNumber = phone;
      _isLinked = true;
      _syncPending = true;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 4)),
    );
  }

  String _normalizeDigits(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    String result = value;

    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabic[i], '$i');
      result = result.replaceAll(persian[i], '$i');
    }

    return result.trim();
  }

  void _startTimer() {
    _timer?.cancel();

    setState(() {
      _remainingSeconds = 60;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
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

  Future<void> _sendOtp({bool resend = false}) async {
    if (_busy || _isLinked) return;

    if (!_sameAccount) {
      _showMessage('يرجى تسجيل الدخول مجددًا');
      return;
    }

    if (resend && _remainingSeconds > 0) {
      return;
    }

    if (!resend && !_formKey.currentState!.validate()) {
      return;
    }

    final requestId = ++_requestId;

    setState(() {
      _isSending = true;
      _verificationId = null;
      _otpController.clear();
    });

    try {
      final phone = PhoneAuthService.normalizePhoneNumber(
        _phoneController.text,
      );

      _phoneNumber = phone;

      await _phoneAuth.sendOtp(
        phoneNumber: phone,
        resendToken: resend ? _resendToken : null,

        onVerificationCompleted: (credential) async {
          if (!mounted || requestId != _requestId || _isLinked) {
            return;
          }

          await _linkPhone(credential);
        },

        onVerificationFailed: (message) {
          if (!mounted || requestId != _requestId || _isLinked) {
            return;
          }

          setState(() {
            _isSending = false;
          });

          _showMessage(message);
        },

        onCodeSent: (verificationId, resendToken) {
          if (!mounted || requestId != _requestId || _isLinked) {
            return;
          }

          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _codeSent = true;
            _isSending = false;
          });

          _startTimer();

          _showMessage('تم إرسال رمز التحقق');
        },

        onTimeout: (verificationId) {
          if (!mounted || requestId != _requestId || _isLinked) {
            return;
          }

          setState(() {
            _verificationId = verificationId;
            _isSending = false;
            _codeSent = true;
          });
        },
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isSending = false;
      });

      _showMessage(PhoneAuthService.getErrorMessage(e));
    } on FormatException catch (e) {
      if (!mounted) return;

      setState(() {
        _isSending = false;
      });

      _showMessage(e.message);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSending = false;
      });

      debugPrint('LINK PHONE OTP ERROR: $e');

      _showMessage('تعذر إرسال رمز التحقق');
    }
  }

  Future<void> _verifyOtp() async {
    if (_busy || _isLinked) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final verificationId = _verificationId;

    if (verificationId == null) {
      _showMessage('يرجى طلب رمز تحقق جديد');
      return;
    }

    try {
      final credential = _phoneAuth.createCredential(
        verificationId: verificationId,
        smsCode: _normalizeDigits(_otpController.text),
      );

      await _linkPhone(credential);
    } on FormatException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _linkPhone(PhoneAuthCredential credential) async {
    if (_isVerifying || _isLinked) return;

    if (!_sameAccount) {
      _showMessage('تغير الحساب الحالي');
      return;
    }

    setState(() {
      _isVerifying = true;
      _isSending = false;
    });

    try {
      await _phoneAuth.linkPhoneNumber(credential: credential);

      if (!mounted) return;

      _timer?.cancel();

      setState(() {
        _isLinked = true;
        _syncPending = false;
        _phoneNumber = FirebaseAuth.instance.currentUser?.phoneNumber;
      });

      _showMessage('تم ربط رقم الجوال بحسابك بنجاح');
    } on FirebaseAuthException catch (e) {
      await _handleLinkFailure(PhoneAuthService.getErrorMessage(e));
    } catch (e) {
      debugPrint('LINK PHONE ERROR: $e');

      await _handleLinkFailure('تعذر ربط رقم الجوال، حاول مرة أخرى');
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _isSending = false;
        });
      }
    }
  }

  Future<void> _handleLinkFailure(String message) async {
    if (!_sameAccount) {
      _showMessage('تغير الحساب الحالي');
      return;
    }

    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (e) {
      debugPrint('RELOAD USER ERROR: $e');
    }

    if (!mounted) return;

    if (!_sameAccount) {
      _showMessage('تغير الحساب الحالي');
      return;
    }

    final linkedPhone = FirebaseAuth.instance.currentUser?.phoneNumber;

    if (linkedPhone != null && linkedPhone.isNotEmpty) {
      _timer?.cancel();

      setState(() {
        _isLinked = true;
        _syncPending = true;
        _phoneNumber = linkedPhone;
      });

      _showMessage(
        'تم ربط الجوال، لكن تعذر تحديث '
        'بيانات الملف الشخصي. '
        'يرجى إعادة المزامنة.',
      );
    } else {
      _showMessage(message);
    }
  }

  Future<void> _retrySync() async {
    if (_busy) return;

    if (!_sameAccount) {
      _showMessage('يرجى تسجيل الدخول مجددًا');
      return;
    }

    setState(() {
      _isVerifying = true;
    });

    try {
      await _phoneAuth.syncVerifiedPhone();

      if (!mounted) return;

      setState(() {
        _syncPending = false;
        _isLinked = true;
        _phoneNumber = FirebaseAuth.instance.currentUser?.phoneNumber;
      });

      _showMessage('تم تحديث بيانات رقم الجوال بنجاح');
    } catch (e) {
      debugPrint('PHONE SYNC ERROR: $e');

      _showMessage('تعذر تحديث البيانات، حاول مرة أخرى');
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  void _changePhoneNumber() {
    if (_busy || _isLinked) return;

    _requestId++;
    _timer?.cancel();

    setState(() {
      _codeSent = false;
      _verificationId = null;
      _resendToken = null;
      _phoneNumber = null;
      _remainingSeconds = 0;
      _otpController.clear();
    });
  }

  InputDecoration _decoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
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
    );
  }

  Widget _primaryButton({
    required String title,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton(
        onPressed: _busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _busy
            ? const SizedBox(
                height: 23,
                width: 23,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.textPrimary,
                ),
              )
            : Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _buildLinkedContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 70,
          color: AppColors.success,
        ),

        const SizedBox(height: 18),

        const Text(
          'رقم الجوال مرتبط بحسابك',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 12),

        Text(
          _phoneNumber ?? '',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'يمكنك تسجيل الدخول باستخدام رقم '
          'جوالك أو طريقة تسجيل الدخول الحالية.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            height: 1.7,
            color: AppColors.textSecondary,
          ),
        ),

        if (_syncPending) ...[
          const SizedBox(height: 20),

          const Text(
            'يرجى مزامنة رقم الجوال مع '
            'بيانات الملف الشخصي.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),

          const SizedBox(height: 16),

          _primaryButton(title: 'مزامنة بيانات الجوال', onPressed: _retrySync),
        ],

        const SizedBox(height: 20),

        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('العودة للملف الشخصي'),
        ),
      ],
    );
  }

  Widget _buildVerificationContent() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _codeSent ? 'التحقق من رقم الجوال' : 'ربط رقم الجوال بحسابك',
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
                ? 'أدخل رمز التحقق المرسل إلى جوالك'
                : 'أضف رقم جوالك لتتمكن من '
                      'تسجيل الدخول بسهولة دون '
                      'تغيير حسابك الحالي.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.7,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 24),

          if (!_codeSent)
            TextFormField(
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
            )
          else ...[
            Text(
              _phoneNumber ?? '',
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 18),

            TextFormField(
              controller: _otpController,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              style: const TextStyle(
                fontSize: 25,
                letterSpacing: 8,
                fontWeight: FontWeight.bold,
              ),
              decoration: _decoration(
                hint: '000000',
                icon: Icons.lock_outline,
              ).copyWith(counterText: ''),
              validator: (value) {
                final code = _normalizeDigits(value ?? '');

                if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
                  return 'أدخل رمز التحقق الصحيح';
                }

                return null;
              },
            ),
          ],

          const SizedBox(height: 24),

          _primaryButton(
            title: _codeSent ? 'تحقق وربط الجوال' : 'إرسال رمز التحقق',
            onPressed: () {
              if (_codeSent) {
                _verifyOtp();
              } else {
                _sendOtp();
              }
            },
          ),

          if (_codeSent) ...[
            const SizedBox(height: 12),

            TextButton(
              onPressed: _busy || _remainingSeconds > 0
                  ? null
                  : () => _sendOtp(resend: true),
              child: Text(
                _remainingSeconds > 0
                    ? 'إعادة الإرسال بعد '
                          '$_remainingSeconds ثانية'
                    : 'إعادة إرسال الرمز',
              ),
            ),

            TextButton(
              onPressed: _busy ? null : _changePhoneNumber,
              child: const Text('تغيير رقم الجوال'),
            ),
          ],

          const SizedBox(height: 16),

          const Text(
            'لن يؤثر ربط رقم الجوال على '
            'حجوزاتك أو خدماتك أو محادثاتك.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _requestId++;
    _timer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            title: const Text('ربط رقم الجوال'),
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
                        child: const Icon(
                          Icons.phonelink_lock_outlined,
                          size: 60,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 20),

                      const Text(
                        'ميعاد',
                        style: TextStyle(
                          fontSize: 45,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 25),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),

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

                        child: !_sameAccount
                            ? const Text(
                                'يرجى تسجيل الدخول '
                                'أولًا لربط رقم الجوال.',
                                textAlign: TextAlign.center,
                              )
                            : _isLinked
                            ? _buildLinkedContent()
                            : _buildVerificationContent(),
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
