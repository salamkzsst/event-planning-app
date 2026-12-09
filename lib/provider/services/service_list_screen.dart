import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/storage_service.dart';

class ServiceListScreen extends StatefulWidget {
  const ServiceListScreen({super.key});

  static const Color peach = Color(0xFFFFBE98);
  static const Color background = Color(0xFFFEECE2);
  static const Color softPeach = Color(0xFFF7DED0);
  static const Color borderColor = Color(0xFFE2BFB3);
  static const Color darkText = Color(0xFF473B37);

  static String readImageUrl(Map<String, dynamic> data) {
    final url = data['imageUrl']?.toString().trim() ?? '';

    if (url.isNotEmpty) return url;

    final images = data['imageUrls'];

    if (images is List) {
      for (final image in images) {
        final value = image?.toString().trim() ?? '';

        if (value.isNotEmpty) return value;
      }
    }

    return '';
  }

  @override
  State<ServiceListScreen> createState() => _ServiceListScreenState();
}

class _ServiceListScreenState extends State<ServiceListScreen> {
  static const peach = ServiceListScreen.peach;
  static const background = ServiceListScreen.background;
  static const softPeach = ServiceListScreen.softPeach;
  static const borderColor = ServiceListScreen.borderColor;
  static const darkText = ServiceListScreen.darkText;

  final Set<String> _deletingIds = {};

  CollectionReference<Map<String, dynamic>> get _services =>
      FirebaseFirestore.instance.collection('services');

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // =========================================
  // Delete service using Cloud Functions
  // =========================================

  Future<void> _deleteService(String id) async {
    if (_deletingIds.contains(id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الخدمة'),
        content: const Text(
          'هل أنتِ متأكدة من حذف الخدمة وصورها؟\n'
          'لا يمكن التراجع عن هذه العملية.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    if (_deletingIds.contains(id)) return;

    setState(() => _deletingIds.add(id));

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) {
        _showMessage('يرجى تسجيل الدخول أولًا');
        return;
      }

      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('deleteVendorService');

      final result = await callable.call({'serviceId': id});

      final data = result.data;

      if (data is! Map || data['success'] != true) {
        throw Exception('Invalid deletion response');
      }

      final imagesDeleted = data['imagesDeleted'] == true;

      _showMessage(
        imagesDeleted
            ? 'تم حذف الخدمة وصورها بنجاح'
            : 'تم حذف الخدمة، وتعذر تنظيف الصور من التخزين',
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Delete service error: ${e.code} - ${e.message}');

      _showMessage(e.message ?? 'تعذر حذف الخدمة');
    } catch (e) {
      debugPrint('Delete service error: $e');

      _showMessage('تعذر حذف الخدمة');
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(id));
      }
    }
  }

  // =========================================
  // Toggle service availability
  // =========================================

  Future<void> _toggleAvailability(String id, bool currentValue) async {
    if (_deletingIds.contains(id)) return;

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) return;

      final ref = _services.doc(id);
      final snapshot = await ref.get();

      if (!snapshot.exists || snapshot.data()?['providerId'] != uid) {
        throw Exception('لا يمكن تعديل هذه الخدمة');
      }

      await ref.update({
        'isAvailable': !currentValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Toggle availability error: $e');

      _showMessage('تعذر تحديث حالة الخدمة');
    }
  }

  Widget _imagePlaceholder() {
    return Container(
      height: 150,
      width: double.infinity,
      color: softPeach,
      child: const Icon(Icons.image_outlined, size: 48, color: darkText),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          title: const Text('إدارة الخدمات'),
          backgroundColor: peach,
          foregroundColor: darkText,
        ),
        floatingActionButton: uid == null
            ? null
            : FloatingActionButton.extended(
                backgroundColor: peach,
                foregroundColor: darkText,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ServiceFormScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('إضافة خدمة'),
              ),
        body: uid == null
            ? const Center(child: Text('يرجى تسجيل الدخول'))
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _services
                    .where('providerId', isEqualTo: uid)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(child: Text('تعذر تحميل الخدمات'));
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs;

                  if (docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'لا توجد خدمات حتى الآن.\n'
                        'اضغطي إضافة خدمة للبدء.',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data();

                      final name = data['name']?.toString() ?? 'خدمة';

                      final category = data['category']?.toString() ?? '';

                      final price =
                          double.tryParse(data['price'].toString()) ?? 0.0;

                      final available = data['isAvailable'] == true;

                      final rawPercentage = data['depositPercentage'];

                      final depositPercentage = rawPercentage is int
                          ? rawPercentage
                          : 0;

                      final depositEnabled =
                          data['depositEnabled'] == true &&
                          depositPercentage >= 1 &&
                          depositPercentage <= 99;

                      final imageUrl = ServiceListScreen.readImageUrl(data);

                      final deleting = _deletingIds.contains(doc.id);

                      return Card(
                        key: ValueKey(doc.id),
                        color: Colors.white,
                        clipBehavior: Clip.antiAlias,
                        margin: const EdgeInsets.only(bottom: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (imageUrl.isNotEmpty)
                              Image.network(
                                imageUrl,
                                height: 170,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stack) =>
                                    _imagePlaceholder(),
                              )
                            else
                              _imagePlaceholder(),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(category),
                                  Text('${price.toStringAsFixed(2)} ر.س'),

                                  const SizedBox(height: 8),

                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: softPeach,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      depositEnabled
                                          ? 'عربون $depositPercentage% أو دفع كامل'
                                          : 'دفع كامل فقط',
                                      style: const TextStyle(
                                        color: darkText,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),

                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      available
                                          ? 'الخدمة متاحة'
                                          : 'الخدمة غير متاحة',
                                    ),
                                    value: available,
                                    activeThumbColor: peach,
                                    onChanged: deleting
                                        ? null
                                        : (_) => _toggleAvailability(
                                            doc.id,
                                            available,
                                          ),
                                  ),
                                  Row(
                                    children: [
                                      TextButton.icon(
                                        onPressed: deleting
                                            ? null
                                            : () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        ServiceFormScreen(
                                                          serviceId: doc.id,
                                                          initialData: data,
                                                        ),
                                                  ),
                                                );
                                              },
                                        icon: const Icon(
                                          Icons.edit,
                                          color: darkText,
                                        ),
                                        label: const Text(
                                          'تعديل',
                                          style: TextStyle(color: darkText),
                                        ),
                                      ),
                                      TextButton.icon(
                                        onPressed: deleting
                                            ? null
                                            : () => _deleteService(doc.id),
                                        icon: deleting
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.delete_outline,
                                                color: Colors.red,
                                              ),
                                        label: Text(
                                          deleting ? 'جاري الحذف...' : 'حذف',
                                          style: const TextStyle(
                                            color: Colors.red,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}

// =========================================
// Add and edit service screen
// =========================================

class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({super.key, this.serviceId, this.initialData});

  final String? serviceId;
  final Map<String, dynamic>? initialData;

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();

  final _depositPercentage = TextEditingController(text: '30');

  bool _depositEnabled = false;

  final ImagePicker _picker = ImagePicker();
  final StorageService _storageService = StorageService();

  XFile? _selectedImage;
  Uint8List? _imageBytes;

  String _existingImageUrl = '';

  bool _saving = false;
  bool _picking = false;
  bool _available = true;

  @override
  void initState() {
    super.initState();

    final data = widget.initialData;

    if (data != null) {
      _name.text = data['name']?.toString() ?? '';
      _description.text = data['description']?.toString() ?? '';
      _category.text = data['category']?.toString() ?? '';
      _price.text = data['price']?.toString() ?? '';
      _available = data['isAvailable'] == true;

      final percentage = data['depositPercentage'];

      _depositEnabled = data['depositEnabled'] == true;

      _depositPercentage.text =
          percentage is int && percentage >= 1 && percentage <= 99
          ? percentage.toString()
          : '30';

      _existingImageUrl = ServiceListScreen.readImageUrl(data);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // =========================================
  // Select image
  // =========================================

  Future<void> _pickImage() async {
    if (_saving || _picking) return;

    setState(() => _picking = true);

    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      if (bytes.length > 5 * 1024 * 1024) {
        _showMessage('حجم الصورة يجب ألا يتجاوز 5 MB');
        return;
      }

      final name = image.name.toLowerCase();

      if (!name.endsWith('.jpg') &&
          !name.endsWith('.jpeg') &&
          !name.endsWith('.png') &&
          !name.endsWith('.webp')) {
        _showMessage('صيغة الصورة غير مدعومة');
        return;
      }

      setState(() {
        _selectedImage = image;
        _imageBytes = bytes;
      });
    } catch (e) {
      debugPrint('Pick image error: $e');

      _showMessage('تعذر اختيار الصورة');
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  // =========================================
  // Save service
  // =========================================

  Future<void> _save() async {
    if (_saving || _picking) return;

    if (!_formKey.currentState!.validate()) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      _showMessage('يرجى تسجيل الدخول أولًا');
      return;
    }

    setState(() => _saving = true);

    try {
      final collection = FirebaseFirestore.instance.collection('services');

      final isNew = widget.serviceId == null;

      final ref = isNew ? collection.doc() : collection.doc(widget.serviceId);

      if (!isNew) {
        final existing = await ref.get();

        if (!existing.exists || existing.data()?['providerId'] != uid) {
          throw Exception('ليس لديك صلاحية تعديل الخدمة');
        }
      }

      String imageUrl = _existingImageUrl;

      if (_selectedImage != null) {
        imageUrl = await _storageService.uploadServiceImage(
          image: _selectedImage!,
          serviceId: ref.id,
        );
      }

      final data = <String, dynamic>{
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'category': _category.text.trim(),
        'price': double.parse(_price.text.trim()),
        'isAvailable': _available,

        'depositEnabled': _depositEnabled,

        'depositPercentage': _depositEnabled
            ? int.parse(_depositPercentage.text.trim())
            : 0,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (isNew || _selectedImage != null) {
        data['imageUrl'] = imageUrl;

        data['imageUrls'] = imageUrl.isEmpty ? <String>[] : <String>[imageUrl];
      }

      if (isNew) {
        await ref.set({
          ...data,
          'serviceId': ref.id,
          'vendorId': uid,
          'providerId': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.update(data);
      }

      debugPrint('Service saved successfully: ${ref.id}');

      if (!mounted) return;

      setState(() => _saving = false);

      Navigator.pop(context);
    } catch (e) {
      debugPrint('Save service error: $e');

      _showMessage('تعذر حفظ الخدمة. تحققي من الاتصال والصلاحيات.');
    } finally {
      if (mounted && _saving) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _imagePlaceholder() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 48,
            color: ServiceListScreen.darkText,
          ),
          SizedBox(height: 10),
          Text(
            'إضافة صورة الخدمة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 5),
          Text('اختيار صورة من معرض الصور'),
        ],
      ),
    );
  }

  Widget _imageSection() {
    return Column(
      children: [
        InkWell(
          onTap: _saving || _picking ? null : _pickImage,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 200,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: ServiceListScreen.softPeach,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ServiceListScreen.borderColor),
            ),
            child: _picking
                ? const Center(child: CircularProgressIndicator())
                : _imageBytes != null
                ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                : _existingImageUrl.isNotEmpty
                ? Image.network(
                    _existingImageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
                        _imagePlaceholder(),
                  )
                : _imagePlaceholder(),
          ),
        ),
        if (_imageBytes != null || _existingImageUrl.isNotEmpty)
          TextButton.icon(
            onPressed: _saving || _picking ? null : _pickImage,
            icon: const Icon(Icons.image_outlined),
            label: const Text('تغيير الصورة'),
          ),
        if (_selectedImage != null)
          TextButton(
            onPressed: _saving || _picking
                ? null
                : () {
                    setState(() {
                      _selectedImage = null;
                      _imageBytes = null;
                    });
                  },
            child: const Text('إلغاء اختيار الصورة'),
          ),
        const SizedBox(height: 8),
        const Text(
          'JPG, PNG, WEBP — الحد الأقصى 5 MB',
          style: TextStyle(fontSize: 12, color: ServiceListScreen.darkText),
        ),
      ],
    );
  }

  Widget _paymentSettings() {
    final price = double.tryParse(_price.text.trim()) ?? 0.0;

    final percentage = int.tryParse(_depositPercentage.text.trim()) ?? 0;

    final total = price.isFinite && price > 0 && price <= 10000000
        ? (price * 100).round()
        : 0;

    final deposit = percentage >= 1 && percentage <= 99
        ? (total * percentage + 50) ~/ 100
        : 0;

    final validDeposit = deposit > 0 && deposit < total;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ServiceListScreen.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: ServiceListScreen.darkText,
              ),
              SizedBox(width: 8),
              Text(
                'إعدادات الدفع',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: ServiceListScreen.darkText,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('السماح بدفع العربون'),
            subtitle: const Text(
              'يمكن للعميل دفع جزء من قيمة الخدمة '
              'لتأكيد الحجز',
            ),
            value: _depositEnabled,
            activeThumbColor: ServiceListScreen.peach,
            onChanged: _saving
                ? null
                : (value) {
                    setState(() {
                      _depositEnabled = value;
                    });
                  },
          ),

          if (_depositEnabled) ...[
            const SizedBox(height: 12),

            TextFormField(
              controller: _depositPercentage,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              decoration: _decoration('نسبة العربون (%)'),
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (!_depositEnabled) return null;

                final percent = int.tryParse(value?.trim() ?? '');

                if (percent == null || percent < 1 || percent > 99) {
                  return 'أدخلي نسبة صحيحة من 1 إلى 99';
                }

                if (!validDeposit) {
                  return 'قيمة العربون غير صالحة';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            if (validDeposit)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ServiceListScreen.softPeach,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _paymentAmountRow('إجمالي السعر', total),
                    const Divider(),
                    _paymentAmountRow('قيمة العربون', deposit),
                    const SizedBox(height: 8),
                    _paymentAmountRow('المبلغ المتبقي', total - deposit),
                  ],
                ),
              )
            else
              const Text(
                'أدخلي سعر الخدمة ونسبة العربون '
                'لعرض المبالغ.',
                style: TextStyle(
                  color: ServiceListScreen.darkText,
                  fontSize: 13,
                ),
              ),

            const SizedBox(height: 12),

            const Text(
              'يمكن للعميل اختيار دفع العربون '
              'أو دفع كامل قيمة الخدمة.',
              style: TextStyle(fontSize: 12, color: ServiceListScreen.darkText),
            ),
          ] else
            const Text(
              'الدفع الكامل هو الخيار المتاح '
              'لهذه الخدمة.',
              style: TextStyle(color: ServiceListScreen.darkText, fontSize: 13),
            ),
        ],
      ),
    );
  }

  Widget _paymentAmountRow(String label, int amount) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          '${(amount / 100).toStringAsFixed(2)} ر.س',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: ServiceListScreen.darkText,
          ),
        ),
      ],
    );
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ServiceListScreen.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ServiceListScreen.darkText),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _category.dispose();
    _price.dispose();
    _depositPercentage.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: !_saving,
        child: Scaffold(
          backgroundColor: ServiceListScreen.background,
          appBar: AppBar(
            backgroundColor: ServiceListScreen.peach,
            foregroundColor: ServiceListScreen.darkText,
            title: Text(
              widget.serviceId == null ? 'إضافة خدمة' : 'تعديل الخدمة',
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  _imageSection(),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    decoration: _decoration('اسم الخدمة'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'أدخلي اسم الخدمة'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _description,
                    enabled: !_saving,
                    maxLines: 3,
                    decoration: _decoration('وصف الخدمة'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'أدخلي وصف الخدمة'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _category,
                    enabled: !_saving,
                    decoration: _decoration('تصنيف الخدمة'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'أدخلي التصنيف'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _price,
                    onChanged: (_) => setState(() {}),
                    enabled: !_saving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _decoration('السعر بالريال'),
                    validator: (value) {
                      final price = double.tryParse(value?.trim() ?? '');

                      if (price == null ||
                          !price.isFinite ||
                          price <= 0 ||
                          price > 10000000) {
                        return 'أدخلي سعرًا صحيحًا بين 0.01 و10 ملايين ريال';
                      }

                      final total = (price * 100).round();

                      if (total <= 0 ||
                          (price * 100 - total).abs() > 0.000001) {
                        return 'السعر يجب ألا يتجاوز منزلتين عشريتين';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  _paymentSettings(),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    title: const Text('الخدمة متاحة'),
                    value: _available,
                    activeThumbColor: ServiceListScreen.peach,
                    onChanged: _saving
                        ? null
                        : (value) {
                            setState(() => _available = value);
                          },
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ServiceListScreen.peach,
                        foregroundColor: ServiceListScreen.darkText,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _saving || _picking ? null : _save,
                      child: _saving
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('جاري حفظ الخدمة...'),
                              ],
                            )
                          : const Text(
                              'حفظ الخدمة',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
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
