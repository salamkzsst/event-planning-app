import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/vendor_model.dart';
import '../../services/vendor_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';

class VendorProfileScreen extends StatefulWidget {
  const VendorProfileScreen({super.key});

  @override
  State<VendorProfileScreen> createState() => _VendorProfileScreenState();
}

class _VendorProfileScreenState extends State<VendorProfileScreen> {
  final VendorService _vendorService = VendorService();
  final StorageService _storageService = StorageService();
  final ImagePicker _imagePicker = ImagePicker();

  final _formKey = GlobalKey<FormState>();

  final _businessNameController = TextEditingController();

  final _locationController = TextEditingController();

  final _descriptionController = TextEditingController();

  final _phoneController = TextEditingController();

  final _emailController = TextEditingController();

  final String? _initialUid = FirebaseAuth.instance.currentUser?.uid;

  VendorModel? _vendor;

  String? _selectedCategory;
  String? _errorMessage;

  String _profileImageUrl = '';

  XFile? _selectedImage;
  Uint8List? _imageBytes;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPicking = false;

  static const List<String> _categories = [
    'قاعات المناسبات',
    'التصوير',
    'الضيافة',
    'الأطعمة والحلويات',
    'تنسيق المناسبات',
    'الديكور والتجهيزات',
    'الورد والهدايا',
    'الشوكولاتة والتوزيعات',
    'خدمات أخرى',
  ];

  bool get _sameAccount =>
      _initialUid != null &&
      FirebaseAuth.instance.currentUser?.uid == _initialUid;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Load Existing Business Profile

  Future<void> _loadProfile() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (!_sameAccount) {
        throw Exception('يرجى تسجيل الدخول أولًا');
      }

      final vendor = await _vendorService.getMyVendorProfile();

      if (!mounted) return;

      if (!_sameAccount) {
        throw Exception('تغير حساب المستخدم');
      }

      if (vendor == null) {
        throw Exception('لم يتم العثور على الملف التجاري');
      }

      _businessNameController.text = vendor.businessName;

      _locationController.text = vendor.location;

      _descriptionController.text = vendor.description;

      _phoneController.text = vendor.phone;

      _emailController.text = vendor.email;

      setState(() {
        _vendor = vendor;

        _selectedCategory = vendor.category.trim().isEmpty
            ? null
            : vendor.category.trim();

        _profileImageUrl = vendor.profileImageUrl;

        _selectedImage = null;
        _imageBytes = null;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('VENDOR PROFILE LOAD ERROR: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // Pick Business Image

  Future<void> _pickImage() async {
    if (_isSaving || _isPicking) return;

    setState(() {
      _isPicking = true;
    });

    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (image == null || !mounted) return;

      if (!_sameAccount) {
        throw Exception('تغير حساب المستخدم');
      }

      final name = image.name.toLowerCase();

      final validExtension =
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.png') ||
          name.endsWith('.webp');

      if (!validExtension) {
        _showMessage('صيغة الصورة غير مدعومة');
        return;
      }

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      if (bytes.isEmpty) {
        _showMessage('ملف الصورة فارغ');
        return;
      }

      if (bytes.length > StorageService.maxImageSize) {
        _showMessage('حجم الصورة يجب ألا يتجاوز 5 MB');
        return;
      }

      setState(() {
        _selectedImage = image;
        _imageBytes = bytes;
      });
    } catch (e) {
      debugPrint('IMAGE PICK ERROR: $e');
      _showMessage('تعذر اختيار الصورة');
    } finally {
      if (mounted) {
        setState(() {
          _isPicking = false;
        });
      }
    }
  }

  // Save Business Profile

  Future<void> _saveProfile() async {
    if (_isSaving || _isPicking) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final vendor = _vendor;

    if (vendor == null || !_sameAccount) {
      _showMessage('تعذر التحقق من حساب مزود الخدمة');
      return;
    }

    final category = _selectedCategory;

    if (category == null || category.trim().isEmpty) {
      _showMessage('يرجى اختيار تصنيف النشاط');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
    });

    try {
      String? newImageUrl;

      final selectedImage = _selectedImage;

      if (selectedImage != null) {
        newImageUrl = await _storageService.uploadVendorProfileImage(
          image: selectedImage,
        );
      }

      if (!_sameAccount) {
        throw Exception('تغير حساب المستخدم');
      }

      await _vendorService.updateBusinessProfile(
        vendorId: vendor.id,
        businessName: _businessNameController.text,
        category: category,
        location: _locationController.text,
        description: _descriptionController.text,
        phone: _phoneController.text,
        email: _emailController.text,
        profileImageUrl: newImageUrl,
      );

      if (!mounted) return;

      setState(() {
        if (newImageUrl != null) {
          _profileImageUrl = newImageUrl;
        }

        _selectedImage = null;
        _imageBytes = null;
      });

      _showMessage('تم تحديث الملف التجاري بنجاح');
    } catch (e) {
      debugPrint('VENDOR PROFILE SAVE ERROR: $e');

      _showMessage(
        'تعذر حفظ الملف التجاري: '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Input Decoration

  InputDecoration _decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.muted),
      filled: true,
      fillColor: AppColors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
    );
  }

  // Required Field Validation

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'هذا الحقل مطلوب';
    }

    return null;
  }

  // Phone Validation

  String? _phoneValidator(String? value) {
    final phone = value?.trim() ?? '';

    if (phone.isEmpty) return null;

    final valid = RegExp(r'^(05[0-9]{8}|\+9665[0-9]{8})$').hasMatch(phone);

    if (!valid) {
      return 'أدخلي رقم جوال سعودي صحيح';
    }

    return null;
  }

  // Email Validation

  String? _emailValidator(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) return null;

    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

    if (!valid) {
      return 'البريد الإلكتروني غير صحيح';
    }

    return null;
  }

  // Business Profile Image

  Widget _buildProfileImage() {
    Widget imageContent;

    final bytes = _imageBytes;

    if (bytes != null) {
      imageContent = Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: 120,
        height: 120,
        errorBuilder: (_, error, stackTrace) => _defaultImage(),
      );
    } else if (_profileImageUrl.isNotEmpty) {
      imageContent = Image.network(
        _profileImageUrl,
        fit: BoxFit.cover,
        width: 120,
        height: 120,
        errorBuilder: (_, error, stackTrace) => _defaultImage(),
      );
    } else {
      imageContent = _defaultImage();
    }

    return Column(
      children: [
        Stack(
          children: [
            Container(
              width: 126,
              height: 126,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary, width: 2),
              ),
              child: ClipOval(child: imageContent),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'تغيير صورة النشاط',
                  onPressed: _isSaving || _isPicking ? null : _pickImage,
                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        TextButton(
          onPressed: _isSaving || _isPicking ? null : _pickImage,
          child: const Text(
            'تغيير صورة النشاط',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        if (_selectedImage != null)
          TextButton(
            onPressed: _isSaving
                ? null
                : () {
                    setState(() {
                      _selectedImage = null;
                      _imageBytes = null;
                    });
                  },
            child: const Text('إلغاء اختيار الصورة الجديدة'),
          ),

        const Text(
          'JPG, PNG, WEBP — حتى 5 MB',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _defaultImage() {
    return Container(
      color: AppColors.accent,
      alignment: Alignment.center,
      child: const Icon(
        Icons.storefront_outlined,
        size: 60,
        color: AppColors.muted,
      ),
    );
  }

  // Section Title

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, top: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  // Privacy Notice

  Widget _privacyNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.privacy_tip_outlined, color: AppColors.textPrimary),

          SizedBox(width: 10),

          Expanded(
            child: Text(
              'بيانات التواصل التجاري مخصصة '
              'للتعريف بنشاطك لدى العملاء. '
              'تعديلها لا يغير رقم جوال تسجيل '
              'الدخول أو البريد المرتبط بحسابك.',
              style: TextStyle(
                fontSize: 13,
                height: 1.7,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Main Form

  Widget _buildForm() {
    final categories = <String>{..._categories, ?_selectedCategory}.toList();

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 10),

          _buildProfileImage(),

          const SizedBox(height: 20),

          const Text(
            'الملف التجاري لنشاطك',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'عرّف العملاء بنشاطك وخدماتك',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),

          const SizedBox(height: 28),

          _sectionTitle('معلومات النشاط'),

          TextFormField(
            controller: _businessNameController,
            enabled: !_isSaving,
            maxLength: 100,
            decoration: _decoration(
              'اسم النشاط التجاري *',
              Icons.storefront_outlined,
            ),
            validator: _requiredValidator,
          ),

          const SizedBox(height: 14),

          DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            isExpanded: true,
            decoration: _decoration('تصنيف النشاط *', Icons.category_outlined),
            items: categories.map((category) {
              return DropdownMenuItem<String>(
                value: category,
                child: Text(category, overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: _isSaving
                ? null
                : (value) {
                    setState(() {
                      _selectedCategory = value;
                    });
                  },
            validator: _requiredValidator,
          ),

          const SizedBox(height: 20),

          TextFormField(
            controller: _locationController,
            enabled: !_isSaving,
            maxLength: 80,
            decoration: _decoration(
              'المدينة *',
              Icons.location_on_outlined,
              hint: 'مثال: حائل',
            ),
            validator: _requiredValidator,
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller: _descriptionController,
            enabled: !_isSaving,
            maxLines: 5,
            maxLength: 500,
            decoration: _decoration(
              'وصف النشاط',
              Icons.description_outlined,
              hint: 'اكتب نبذة عن نشاطك وخدماتك',
            ),
          ),

          const SizedBox(height: 20),

          _sectionTitle('معلومات التواصل التجاري'),

          TextFormField(
            controller: _phoneController,
            enabled: !_isSaving,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: _decoration(
              'رقم التواصل التجاري',
              Icons.phone_outlined,
              hint: '05XXXXXXXX',
            ),
            validator: _phoneValidator,
          ),

          const SizedBox(height: 20),

          TextFormField(
            controller: _emailController,
            enabled: !_isSaving,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: _decoration(
              'البريد الإلكتروني التجاري',
              Icons.email_outlined,
              hint: 'example@email.com',
            ),
            validator: _emailValidator,
          ),

          const SizedBox(height: 22),

          _privacyNotice(),

          const SizedBox(height: 28),

          SizedBox(
            height: 55,
            child: ElevatedButton(
              onPressed: _isSaving || _isPicking ? null : _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 23,
                      height: 23,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.textPrimary,
                      ),
                    )
                  : const Text(
                      'حفظ التعديلات',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 12),

          TextButton(
            onPressed: _isSaving || _isPicking
                ? null
                : () {
                    Navigator.of(context).pop();
                  },
            child: const Text(
              'العودة إلى لوحة التحكم',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // Error View

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 55, color: AppColors.error),

            const SizedBox(height: 16),

            Text(
              _errorMessage ?? 'تعذر تحميل الملف التجاري',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _loadProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving && !_isPicking,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text(
              'الملف التجاري',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            centerTitle: true,
            elevation: 0,
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.textPrimary,
          ),
          body: SafeArea(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _errorMessage != null
                ? _buildError()
                : _buildForm(),
          ),
        ),
      ),
    );
  }
}
