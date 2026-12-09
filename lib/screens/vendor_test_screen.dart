import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/vendor_model.dart';
import '../services/vendor_service.dart';

class VendorTestScreen extends StatefulWidget {
  const VendorTestScreen({super.key});

  @override
  State<VendorTestScreen> createState() => _VendorTestScreenState();
}

class _VendorTestScreenState extends State<VendorTestScreen> {
  final VendorService _vendorService = VendorService();

  static const Color peach = Color(0xFFFFBC9B);
  static const Color background = Color(0xFFFFF8F5);
  static const Color darkText = Color(0xFF473B37);

  bool _isLoading = false;
  String _result = 'لم يتم إجراء الاختبار بعد.';

  Future<void> _testVendor() async {
    if (_isLoading) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _result = 'فشل الاختبار: يجب تسجيل الدخول أولًا.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _result = 'جارٍ التحقق من بيانات مزود الخدمة...';
    });

    try {
      // Read the existing vendor profile.
      // No new documents are created.
      final VendorModel? vendor = await _vendorService.getVendorByUserId(
        user.uid,
      );

      if (!mounted) return;

      if (vendor == null) {
        setState(() {
          _result =
              'لم يتم العثور على سجل مزود خدمة مرتبط بهذا الحساب.\n\n'
              'تأكدي أنك سجلتِ الدخول بحساب مزود خدمة '
              'وأن بياناته موجودة في مجموعة vendors.';
        });
        return;
      }

      // Verify that the vendor belongs to this user.
      final bool correctOwner = vendor.userId == user.uid;

      // Verify that essential business data exists.
      final bool hasBusinessName = vendor.businessName.trim().isNotEmpty;

      // Verify that the vendor has a document ID.
      final bool hasVendorId = vendor.id.trim().isNotEmpty;

      final bool success = correctOwner && hasBusinessName && hasVendorId;

      setState(() {
        if (success) {
          _result =
              'SUCCESS! ✅\n\n'
              'تم اجتياز اختبار مزود الخدمة بنجاح.\n\n'
              '✓ المستخدم مسجل الدخول\n'
              '✓ تم العثور على سجل مزود الخدمة\n'
              '✓ معرف المستخدم متطابق\n'
              '✓ اسم النشاط التجاري موجود\n'
              '✓ معرف سجل المزود موجود\n\n'
              'اسم النشاط: ${vendor.businessName}\n'
              'معرف المزود: ${vendor.id}\n'
              'المدينة: ${vendor.location}\n'
              'التصنيف: ${vendor.category}\n\n'
              'لم يتم إنشاء أو تعديل أي بيانات.';
        } else {
          _result =
              'TEST FAILED ❌\n\n'
              'توجد مشكلة في بيانات مزود الخدمة.\n\n'
              'تطابق المستخدم: ${correctOwner ? "نجح" : "فشل"}\n'
              'اسم النشاط: ${hasBusinessName ? "موجود" : "مفقود"}\n'
              'معرف المزود: ${hasVendorId ? "موجود" : "مفقود"}';
        }
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;

      setState(() {
        _result =
            'فشل الوصول إلى Firestore.\n\n'
            'رمز الخطأ: ${e.code}\n'
            'التفاصيل: ${e.message ?? "غير متوفرة"}';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = 'TEST FAILED ❌\n\n$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          title: const Text(
            'اختبار بيانات مزود الخدمة',
            style: TextStyle(color: darkText, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          backgroundColor: peach,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 80,
                    color: darkText,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Vendor & Firestore Test',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: darkText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'اختبار قراءة بيانات مزود الخدمة '
                    'والتحقق من ارتباطها بالحساب الحالي.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: darkText),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _testVendor,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.fact_check_outlined),
                      label: Text(
                        _isLoading
                            ? 'جارٍ الاختبار...'
                            : 'اختبار بيانات المزود',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: peach,
                        foregroundColor: darkText,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF1E5DF)),
                    ),
                    child: SelectableText(
                      _result,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.8,
                        color: darkText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
