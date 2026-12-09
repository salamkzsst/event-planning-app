import 'package:flutter/material.dart';

import '../models/service_model.dart';
import '../services/service_service.dart';
import '../theme/app_colors.dart';
import 'service_details_screen.dart';

class ExploreScreen extends StatefulWidget {
  final String? initialCategory;

  const ExploreScreen({super.key, this.initialCategory});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final ServiceService _serviceService = ServiceService();

  final TextEditingController _searchController = TextEditingController();

  late Future<List<ServiceModel>> _servicesFuture;

  late String _selectedCategory;
  String _selectedLocation = 'الكل';
  double? _maxPrice;

  static const Map<String, List<String>> _categoryAliases = {
    'قاعات المناسبات': [
      'قاعات المناسبات',
      'قاعات',
      'قاعة',
      'قاعات افراح',
      'قاعات أفراح',
      'قاعة افراح',
      'قاعة أفراح',
      'صالات',
      'صالة',
      'venues',
      'venue',
      'event halls',
      'event hall',
      'halls',
      'hall',
      'wedding halls',
      'wedding hall',
    ],
    'التصوير': [
      'التصوير',
      'تصوير',
      'مصور',
      'مصورات',
      'مصورين',
      'تصوير فوتوغرافي',
      'photography',
      'photographer',
      'photographers',
      'photo',
      'photos',
      'videography',
    ],
    'الضيافة': [
      'الضيافة',
      'ضيافة',
      'الطعام',
      'طعام',
      'اكل',
      'أكل',
      'بوفيه',
      'بوفيهات',
      'كيترنق',
      'catering',
      'food',
      'buffet',
      'hospitality',
    ],
    'الورد والتنسيق': [
      'الورد والتنسيق',
      'ورد وتنسيق',
      'الورد',
      'ورد',
      'تنسيق',
      'تنسيق حفلات',
      'ديكور',
      'زينة',
      'flowers',
      'flower',
      'florist',
      'decoration',
      'decor',
      'event decoration',
      'event styling',
    ],
  };

  @override
  void initState() {
    super.initState();

    _selectedCategory = widget.initialCategory ?? 'الكل';

    _loadServices();
    _searchController.addListener(_updateSearch);
  }

  void _loadServices() {
    _servicesFuture = _serviceService.getServices();
  }

  void _refreshServices() {
    setState(_loadServices);
  }

  void _updateSearch() {
    setState(() {});
  }

  @override
  void dispose() {
    _searchController.removeListener(_updateSearch);
    _searchController.dispose();
    super.dispose();
  }

  String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  String _canonicalCategory(String category) {
    final normalized = _normalize(category);

    for (final entry in _categoryAliases.entries) {
      final matches = entry.value.any(
        (alias) => _normalize(alias) == normalized,
      );

      if (matches) {
        return entry.key;
      }
    }

    return category.trim();
  }

  bool _matchesCategory(String serviceCategory, String selectedCategory) {
    if (selectedCategory == 'الكل') {
      return true;
    }

    return _normalize(_canonicalCategory(serviceCategory)) ==
        _normalize(_canonicalCategory(selectedCategory));
  }

  List<ServiceModel> _filterServices(List<ServiceModel> services) {
    final query = _normalize(_searchController.text);

    return services.where((service) {
      final searchableText = _normalize(
        '${service.name} '
        '${service.description} '
        '${service.category} '
        '${_canonicalCategory(service.category)}',
      );

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      final matchesCategory = _matchesCategory(
        service.category,
        _selectedCategory,
      );

      final matchesLocation =
          _selectedLocation == 'الكل' ||
          _normalize(service.location) == _normalize(_selectedLocation);

      final matchesPrice = _maxPrice == null || service.price <= _maxPrice!;

      return matchesSearch &&
          matchesCategory &&
          matchesLocation &&
          matchesPrice;
    }).toList();
  }

  void _openServiceDetails(ServiceModel service) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ServiceDetailsScreen(service: service),
      ),
    );
  }

  void _showFilters(List<ServiceModel> services) {
    final categories = <String>[
      'الكل',
      ...{
        ..._categoryAliases.keys,
        ...services
            .map((service) => _canonicalCategory(service.category))
            .where((value) => value.isNotEmpty),
      },
    ];

    final locations = <String>[
      'الكل',
      ...services
          .map((service) => service.location.trim())
          .where((value) => value.isNotEmpty)
          .toSet(),
    ];

    String tempCategory = categories.contains(_selectedCategory)
        ? _selectedCategory
        : 'الكل';

    String tempLocation = locations.contains(_selectedLocation)
        ? _selectedLocation
        : 'الكل';

    final priceController = TextEditingController(
      text: _maxPrice?.toStringAsFixed(0) ?? '',
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (context, updateSheet) {
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  MediaQuery.viewInsetsOf(context).bottom + 28,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                        child: Text(
                          'تصفية الخدمات',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 25),
                      const Text(
                        'التصنيف',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: tempCategory,
                        isExpanded: true,
                        decoration: _filterDecoration(),
                        items: categories.map((category) {
                          return DropdownMenuItem<String>(
                            value: category,
                            child: Text(category),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() {
                              tempCategory = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'المدينة',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: tempLocation,
                        isExpanded: true,
                        decoration: _filterDecoration(),
                        items: locations.map((location) {
                          return DropdownMenuItem<String>(
                            value: location,
                            child: Text(location),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() {
                              tempLocation = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'الحد الأعلى للسعر (ر.س)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: priceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _filterDecoration().copyWith(
                          hintText: 'مثال: 2000',
                          prefixIcon: const Icon(Icons.payments_outlined),
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: () {
                            final priceText = priceController.text.trim();

                            final parsedPrice = priceText.isEmpty
                                ? null
                                : double.tryParse(priceText);

                            if (priceText.isNotEmpty &&
                                (parsedPrice == null ||
                                    !parsedPrice.isFinite ||
                                    parsedPrice < 0)) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                const SnackBar(
                                  content: Text('أدخلي سعرًا صحيحًا'),
                                ),
                              );
                              return;
                            }

                            setState(() {
                              _selectedCategory = tempCategory;
                              _selectedLocation = tempLocation;
                              _maxPrice = parsedPrice;
                            });

                            Navigator.pop(sheetContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'عرض النتائج',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: () {
                            setState(() {
                              _selectedCategory = 'الكل';
                              _selectedLocation = 'الكل';
                              _maxPrice = null;
                            });

                            Navigator.pop(sheetContext);
                          },
                          child: const Text(
                            'إعادة ضبط الفلاتر',
                            style: TextStyle(color: AppColors.primary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    ).whenComplete(priceController.dispose);
  }

  InputDecoration _filterDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppColors.border),
      ),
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

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          foregroundColor: AppColors.textPrimary,
          title: Text(
            _selectedCategory == 'الكل' ? 'استكشاف الخدمات' : _selectedCategory,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث الخدمات',
              onPressed: _refreshServices,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: FutureBuilder<List<ServiceModel>>(
          future: _servicesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 55,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        'تعذر تحميل الخدمات',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _refreshServices,
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final allServices = snapshot.data ?? [];
            final filteredServices = _filterServices(allServices);

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'ابحثي عن خدمة...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppColors.primary,
                            ),
                            filled: true,
                            fillColor: AppColors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 55,
                        width: 55,
                        child: IconButton.filled(
                          tooltip: 'تصفية الخدمات',
                          onPressed: () => _showFilters(allServices),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_selectedCategory != 'الكل' ||
                    _selectedLocation != 'الكل' ||
                    _maxPrice != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (_selectedCategory != 'الكل')
                            Chip(
                              label: Text(_selectedCategory),
                              onDeleted: () {
                                setState(() {
                                  _selectedCategory = 'الكل';
                                });
                              },
                            ),
                          if (_selectedLocation != 'الكل')
                            Chip(
                              label: Text(_selectedLocation),
                              onDeleted: () {
                                setState(() {
                                  _selectedLocation = 'الكل';
                                });
                              },
                            ),
                          if (_maxPrice != null)
                            Chip(
                              label: Text(
                                'حتى ${_maxPrice!.toStringAsFixed(0)} ر.س',
                              ),
                              onDeleted: () {
                                setState(() {
                                  _maxPrice = null;
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'الخدمات المتاحة (${filteredServices.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: filteredServices.isEmpty
                      ? Center(
                          child: Text(
                            allServices.isEmpty
                                ? 'لا توجد خدمات حاليًا'
                                : 'لا توجد خدمات تطابق التصنيف أو البحث',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: () async {
                            final future = _serviceService.getServices();

                            setState(() {
                              _servicesFuture = future;
                            });

                            try {
                              await future;
                            } catch (_) {
                              // FutureBuilder displays errors.
                            }
                          },
                          child: ListView.builder(
                            padding: const EdgeInsets.all(20),
                            itemCount: filteredServices.length,
                            itemBuilder: (context, index) {
                              return _serviceCard(filteredServices[index]);
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _serviceCard(ServiceModel service) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _openServiceDetails(service),
      child: Container(
        margin: const EdgeInsets.only(bottom: 17),
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.celebration_outlined,
                    color: AppColors.primary,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    service.name,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 13),
            Text(
              service.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _infoChip(
                  Icons.category_outlined,
                  _canonicalCategory(service.category),
                ),
                _infoChip(Icons.location_on_outlined, service.location),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${service.price.toStringAsFixed(0)} ر.س',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: service.isAvailable
                        ? const Color(0xFFE7F5E9)
                        : const Color(0xFFFFE7E7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    service.isAvailable ? 'متاحة' : 'غير متاحة',
                    style: TextStyle(
                      color: service.isAvailable
                          ? const Color(0xFF278247)
                          : const Color(0xFFB33A3A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'عرض التفاصيل',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                SizedBox(width: 5),
                Icon(
                  Icons.arrow_back_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}
