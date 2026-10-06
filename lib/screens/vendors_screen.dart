import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'vendor_details_screen.dart';

class VendorsScreen extends StatelessWidget {
  const VendorsScreen({super.key});

  static const List<Map<String, String>> vendors = [
    {
      'name': 'Rose Events',
      'category': 'تنسيق وديكور',
      'price': '١٥٠٠ ريال',
      'rating': '4.8',
    },
    {
      'name': 'Moon Catering',
      'category': 'ضيافة وتموين',
      'price': '٢٠٠٠ ريال',
      'rating': '4.7',
    },
    {
      'name': 'Golden Moments',
      'category': 'تصوير مناسبات',
      'price': '١٨٠٠ ريال',
      'rating': '4.9',
    },
    {
      'name': 'Elegant Tables',
      'category': 'تجهيز الحفلات',
      'price': '١٢٠٠ ريال',
      'rating': '4.6',
    },
  ];

  void _openVendorDetails(
    BuildContext context,
    Map<String, String> vendor,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VendorDetailsScreen(
          vendorName: vendor['name']!,
          category: vendor['category']!,
          price: vendor['price']!,
          rating: vendor['rating']!,
        ),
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
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          title: const Text(
            'مزودو الخدمات',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
          children: [
            const Text(
              'اختر مزود الخدمة المناسب لمناسبتك',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),

            const SizedBox(height: 20),

            // Search
            TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن مزود خدمة',
                hintStyle: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.logo,
                ),
                filled: true,
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Categories
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                children: const [
                  _CategoryChip(
                    title: 'الكل',
                    selected: true,
                  ),
                  _CategoryChip(
                    title: 'ديكور',
                  ),
                  _CategoryChip(
                    title: 'ضيافة',
                  ),
                  _CategoryChip(
                    title: 'تصوير',
                  ),
                  _CategoryChip(
                    title: 'تجهيز',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'مزودو الخدمات',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 14),

            ...vendors.map(
              (vendor) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _VendorCard(
                  vendor: vendor,
                  onTap: () => _openVendorDetails(
                    context,
                    vendor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String title;
  final bool selected;

  const _CategoryChip({
    required this.title,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary
            : AppColors.softBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Text(
          title,
          style: TextStyle(
            color: selected
                ? AppColors.white
                : AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  final Map<String, String> vendor;
  final VoidCallback onTap;

  const _VendorCard({
    required this.vendor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.logo.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.softBackground,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.logo,
                  size: 34,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendor['name']!,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      vendor['category']!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: AppColors.star,
                          size: 17,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          vendor['rating']!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'ابتداءً من',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    vendor['price']!,
                    style: const TextStyle(
                      color: AppColors.logo,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppColors.logo,
                    size: 15,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}