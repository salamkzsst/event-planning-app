import 'package:flutter/material.dart';

import '../models/service_model.dart';
import '../services/recommendation_service.dart';

class RecommendationTestScreen extends StatefulWidget {
  const RecommendationTestScreen({super.key});

  @override
  State<RecommendationTestScreen> createState() =>
      _RecommendationTestScreenState();
}

class _RecommendationTestScreenState extends State<RecommendationTestScreen> {
  final RecommendationService _recommendationService = RecommendationService();

  String _result = 'Press the button to run tests.';
  bool _isRunning = false;

  ServiceModel _createService({
    required String id,
    required String name,
    required String category,
    required double price,
    required String location,
    String description = '',
    bool isAvailable = true,
  }) {
    final now = DateTime.now();

    return ServiceModel(
      id: id,
      vendorId: 'test_vendor',
      name: name,
      description: description,
      category: category,
      price: price,
      location: location,
      imageUrl: '',
      isAvailable: isAvailable,
      createdAt: now,
      updatedAt: now,
    );
  }

  void _runTests() {
    if (_isRunning) return;

    setState(() {
      _isRunning = true;
      _result = 'Running recommendation tests...';
    });

    final results = <String>[];

    void check(String title, bool condition) {
      if (!condition) {
        throw StateError('FAILED: $title');
      }

      results.add('PASS: $title');
    }

    try {
      final services = [
        _createService(
          id: '1',
          name: 'Wedding Flowers',
          category: 'flowers',
          price: 800,
          location: 'Hail',
          description: 'Elegant wedding flowers',
        ),
        _createService(
          id: '2',
          name: 'Wedding Photography',
          category: 'photography',
          price: 1200,
          location: 'Hail',
          description: 'Professional wedding photos',
        ),
        _createService(
          id: '3',
          name: 'Birthday Flowers',
          category: 'flowers',
          price: 500,
          location: 'Riyadh',
          description: 'Colorful birthday decorations',
        ),
        _createService(
          id: '4',
          name: 'Unavailable Wedding Flowers',
          category: 'flowers',
          price: 300,
          location: 'Hail',
          description: 'Wedding decoration',
          isAvailable: false,
        ),
      ];

      // Test 1: Unavailable services are excluded.
      final availableResults = _recommendationService.getRecommendedServices(
        services: services,
        eventType: 'wedding',
        budget: 1500,
        location: 'Hail',
      );

      check(
        'Unavailable services are excluded',
        !availableResults.any((service) => service.id == '4'),
      );

      check(
        'All available services are returned',
        availableResults.length == 3,
      );

      // Test 2: Category matching increases priority.
      final categoryResults = _recommendationService.getRecommendedServices(
        services: services,
        eventType: 'wedding',
        budget: 1500,
        location: 'Hail',
        serviceCategory: 'flowers',
      );

      check(
        'Matching category receives higher priority',
        categoryResults.first.id == '1',
      );

      // Test 3: Location matching increases priority.
      final locationResults = _recommendationService.getRecommendedServices(
        services: [
          _createService(
            id: 'local',
            name: 'Decoration',
            category: 'decor',
            price: 700,
            location: 'Hail',
          ),
          _createService(
            id: 'other',
            name: 'Decoration',
            category: 'decor',
            price: 700,
            location: 'Riyadh',
          ),
        ],
        eventType: 'wedding',
        budget: 1000,
        location: 'Hail',
      );

      check(
        'Matching location receives higher priority',
        locationResults.first.id == 'local',
      );

      // Test 4: Budget scoring.
      final budgetResults = _recommendationService.getRecommendedServices(
        services: [
          _createService(
            id: 'within',
            name: 'Service A',
            category: 'general',
            price: 900,
            location: 'Hail',
          ),
          _createService(
            id: 'slightly_over',
            name: 'Service B',
            category: 'general',
            price: 1050,
            location: 'Hail',
          ),
          _createService(
            id: 'over',
            name: 'Service C',
            category: 'general',
            price: 1500,
            location: 'Hail',
          ),
        ],
        eventType: 'wedding',
        budget: 1000,
        location: 'Hail',
      );

      check(
        'Services within budget rank higher',
        budgetResults.map((s) => s.id).join(',') == 'within,slightly_over,over',
      );

      // Test 5: Preferences affect ranking.
      final preferenceResults = _recommendationService.getRecommendedServices(
        services: [
          _createService(
            id: 'preferred',
            name: 'Luxury Flowers',
            category: 'flowers',
            price: 600,
            location: 'Hail',
            description: 'Elegant luxury designs',
          ),
          _createService(
            id: 'standard',
            name: 'Simple Flowers',
            category: 'flowers',
            price: 600,
            location: 'Hail',
            description: 'Simple arrangements',
          ),
        ],
        eventType: 'wedding',
        budget: 1000,
        location: 'Hail',
        preferences: ['luxury'],
      );

      check(
        'Preferences affect ranking',
        preferenceResults.first.id == 'preferred',
      );

      // Test 6: Lower price wins when scores tie.
      final tieResults = _recommendationService.getRecommendedServices(
        services: [
          _createService(
            id: 'expensive',
            name: 'Service A',
            category: 'general',
            price: 800,
            location: 'Hail',
          ),
          _createService(
            id: 'cheaper',
            name: 'Service B',
            category: 'general',
            price: 500,
            location: 'Hail',
          ),
        ],
        eventType: 'wedding',
        budget: 1000,
        location: 'Hail',
      );

      check(
        'Lower price wins when scores tie',
        tieResults.first.id == 'cheaper',
      );

      // Test 7: Empty input.
      final emptyResults = _recommendationService.getRecommendedServices(
        services: [],
        eventType: 'wedding',
        budget: 1000,
        location: 'Hail',
      );

      check('Empty services list is handled correctly', emptyResults.isEmpty);

      setState(() {
        _result =
            '''
SUCCESS!

${results.join('\n')}

All recommendation tests passed.
''';
      });
    } catch (e) {
      setState(() {
        _result =
            '''
TEST FAILED!

${results.join('\n')}

$e
''';
      });
    } finally {
      setState(() {
        _isRunning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recommendation Backend Test')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.auto_awesome, size: 80, color: Color(0xFF767F9E)),
            const SizedBox(height: 24),
            const Text(
              'Recommendation System Test',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isRunning ? null : _runTests,
              child: const Text('Run Recommendation Test'),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(
                  _result,
                  style: const TextStyle(fontSize: 16, height: 1.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
