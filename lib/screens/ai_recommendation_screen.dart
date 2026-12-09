import 'package:flutter/material.dart';

import '../ai/models/ai_input_model.dart';
import '../ai/models/ai_recommendation_model.dart';
import '../ai/services/ai_recommendation_service.dart';
import '../theme/app_colors.dart';

class AIRecommendationScreen extends StatefulWidget {
  const AIRecommendationScreen({super.key});

  @override
  State<AIRecommendationScreen> createState() => _AIRecommendationScreenState();
}

class _AIRecommendationScreenState extends State<AIRecommendationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _budgetController = TextEditingController();
  final _locationController = TextEditingController();
  final _guestController = TextEditingController();

  final _aiService = AIRecommendationService();

  String _eventType = 'Wedding';
  String _eventStyle = 'Elegant';
  String _venuePreference = 'No Preference';

  DateTime? _eventDate;
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _error;

  List<AIRecommendationModel> _results = [];

  static const _eventTypes = {
    'Wedding': 'زواج',
    'Graduation': 'تخرج',
    'Birthday': 'عيد ميلاد',
    'Engagement': 'خطوبة',
    'Corporate Event': 'مناسبة عمل',
    'Other': 'أخرى',
  };

  static const _styles = {
    'Elegant': 'أنيق',
    'Modern': 'عصري',
    'Classic': 'كلاسيكي',
    'Minimal': 'بسيط',
    'Luxury': 'فاخر',
    'Traditional': 'تراثي',
  };

  static const _venues = {
    'Indoor': 'داخلي',
    'Outdoor': 'خارجي',
    'No Preference': 'لا يوجد تفضيل',
  };

  @override
  void dispose() {
    _budgetController.dispose();
    _locationController.dispose();
    _guestController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _eventDate ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );

    if (selected != null) {
      setState(() => _eventDate = selected);
    }
  }

  Future<void> _getRecommendations() async {
    if (!_formKey.currentState!.validate()) return;

    if (_eventDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء تحديد تاريخ المناسبة')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _hasSearched = false;
      _error = null;
      _results = [];
    });

    try {
      final input = AIInputModel(
        eventType: _eventType,
        eventDate: _eventDate!,
        location: _locationController.text.trim(),
        guestCount: int.parse(_guestController.text.trim()),
        budget: double.parse(_budgetController.text.trim()),
        eventStyle: _eventStyle,
        venuePreference: _venuePreference,
        preferredServices: const [],
      );

      final recommendations = await _aiService.getRecommendationsFromFirestore(
        input: input,
      );

      if (!mounted) return;

      setState(() {
        _results = recommendations;
        _hasSearched = true;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'تعذر جلب التوصيات. تأكدي من الاتصال وحاولي مرة أخرى.';
      });
      debugPrint('AI recommendation error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: options.entries.map((entry) {
        return DropdownMenuItem(value: entry.key, child: Text(entry.value));
      }).toList(),
      onChanged: onChanged,
    );
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      validator: validator,
    );
  }

  Widget _recommendationCard(AIRecommendationModel recommendation) {
    final service = recommendation.service;

    return Card(
      color: AppColors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    service.serviceName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${recommendation.matchPercentage.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('السعر: ${service.price.toStringAsFixed(0)} ر.س'),
            const SizedBox(height: 5),
            Text(
              service.location.trim().isEmpty
                  ? 'المدينة: غير محددة'
                  : 'المدينة: ${service.location}',
            ),
            const SizedBox(height: 10),
            Text(
              recommendation.recommendationReason,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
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
          title: const Text('توصيات مِيعاد الذكية'),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.primary,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        color: AppColors.primary,
                        size: 34,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'خططي لمناسبتك بذكاء',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        'أخبرينا عن مناسبتك وسنساعدك في '
                        'اكتشاف الخدمات المناسبة لميزانيتك وذوقك.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('تفاصيل المناسبة'),
                _dropdown(
                  label: 'نوع المناسبة',
                  value: _eventType,
                  options: _eventTypes,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _eventType = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _selectDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    _eventDate == null
                        ? 'اختاري تاريخ المناسبة'
                        : '${_eventDate!.year}/'
                              '${_eventDate!.month}/'
                              '${_eventDate!.day}',
                  ),
                ),
                const SizedBox(height: 14),
                _textField(
                  label: 'المدينة',
                  controller: _locationController,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'الرجاء إدخال المدينة'
                      : null,
                ),
                const SizedBox(height: 14),
                _textField(
                  label: 'عدد الضيوف',
                  controller: _guestController,
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final count = int.tryParse(value ?? '');
                    if (count == null || count <= 0) {
                      return 'أدخلي عدد ضيوف صحيح';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _textField(
                  label: 'الميزانية بالريال',
                  controller: _budgetController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final budget = double.tryParse(value ?? '');
                    if (budget == null || !budget.isFinite || budget <= 0) {
                      return 'أدخلي ميزانية صحيحة';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _dropdown(
                  label: 'طابع المناسبة',
                  value: _eventStyle,
                  options: _styles,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _eventStyle = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                _dropdown(
                  label: 'مكان المناسبة',
                  value: _venuePreference,
                  options: _venues,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _venuePreference = value);
                    }
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _getRecommendations,
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('احصل على توصياتي'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator()),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                if (_hasSearched) ...[
                  _sectionTitle('التوصيات المناسبة لك (${_results.length})'),
                  if (_results.isEmpty)
                    const Text(
                      'لم نجد خدمات مطابقة حاليًا. '
                      'جربي زيادة الميزانية أو تغيير التفضيلات.',
                    ),
                  ..._results.map(_recommendationCard),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
