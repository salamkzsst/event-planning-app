
import 'package:flutter_test/flutter_test.dart';

import 'package:event_planner/ai/models/ai_input_model.dart';
import 'package:event_planner/ai/models/ai_service_model.dart';
import 'package:event_planner/ai/services/ai_recommendation_service.dart';

void main() {
  final recommendationService = AIRecommendationService();
  final input = AIInputModel(
    eventType: 'Wedding',
    eventDate: DateTime(2026, 12, 15),
    location: 'Hail',
    guestCount: 100,
    budget: 5000,
    eventStyle: 'Elegant',
    venuePreference: 'Indoor',
    preferredServices: ['Decoration'],
  );

  AIServiceModel createService({
    required String id,
    required double price,
    String category = 'Decoration',
    String location = 'Hail',
    bool isAvailable = true,
    double rating = 4.5,
    List<String> eventTypes = const ['Wedding'],
    List<String> themes = const ['Elegant'],
  }) {
    return AIServiceModel(
      serviceId: id,
      providerId: 'vendor_1',
      serviceName: 'Service $id',
      category: category,
      price: price,
      location: location,
      rating: rating,
      supportedEventTypes: eventTypes,
      supportedThemes: themes,
      isAvailable: isAvailable,
    );
  }

  group('Meeaad AI Recommendation Tests', () {
    test('1. Excludes unavailable services', () {
      final services = [
        createService(
          id: 'available',
          price: 2000,
        ),
        createService(
          id: 'unavailable',
          price: 1000,
          isAvailable: false,
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
      );

      expect(results.length, 1);
      expect(
        results.first.service.serviceId,
        'available',
      );
    });

    test('2. Excludes services exceeding budget', () {
      final services = [
        createService(
          id: 'within_budget',
          price: 3000,
        ),
        createService(
          id: 'over_budget',
          price: 7000,
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
      );

      expect(results.length, 1);
      expect(
        results.first.service.serviceId,
        'within_budget',
      );
    });

    test('3. Filters by required category', () {
      final services = [
        createService(
          id: 'decoration',
          price: 2000,
        ),
        createService(
          id: 'photography',
          price: 2000,
          category: 'Photography',
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
      );

      expect(results.length, 1);
      expect(
        results.first.service.category,
        'Decoration',
      );
    });

    test('4. Ranks better matches first', () {
      final services = [
        createService(
          id: 'poor_match',
          price: 2000,
          location: 'Riyadh',
          eventTypes: ['Birthday'],
          themes: ['Modern'],
        ),
        createService(
          id: 'best_match',
          price: 2000,
          location: 'Hail',
          eventTypes: ['Wedding'],
          themes: ['Elegant'],
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
      );

      expect(results.length, 2);

      expect(
        results.first.service.serviceId,
        'best_match',
      );

      expect(
        results.first.matchScore,
        greaterThan(results.last.matchScore),
      );
    });

    test('5. Respects recommendation limit', () {
      final services = [
        createService(
          id: 'service_1',
          price: 1000,
        ),
        createService(
          id: 'service_2',
          price: 2000,
        ),
        createService(
          id: 'service_3',
          price: 3000,
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
        limit: 2,
      );

      expect(results.length, 2);
    });

    test('6. Returns empty results for empty services', () {
      final results =
      recommendationService.getRecommendations(
        input: input,
        services: [],
      );

      expect(results, isEmpty);
    });

    test('7. Returns empty results when limit is zero', () {
      final services = [
        createService(
          id: 'service_1',
          price: 1000,
        ),
      ];

      final results =
      recommendationService.getRecommendations(
        input: input,
        services: services,
        limit: 0,
      );

      expect(results, isEmpty);
    });
  });
}
