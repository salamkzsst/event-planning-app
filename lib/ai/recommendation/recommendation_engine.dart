import '../models/ai_input_model.dart';
import '../models/ai_service_model.dart';
import '../models/ai_recommendation_model.dart';

import 'recommendation_filter.dart';
import 'recommendation_scorin.dart';
import 'recommendation_ranker.dart';

class RecommendationEngine {
  /// Generate ranked recommendations based on user preferences.
  static List<AIRecommendationModel> generateRecommendations({
    required AIInputModel input,
    required List<AIServiceModel> services,
    int? limit,
  }) {
    // Step 1: Filter unavailable or unsuitable services.
    final filteredServices = RecommendationFilter.filterServices(
      services,
      input,
    );

    // Step 2: Calculate matching scores.
    final recommendations = <AIRecommendationModel>[];

    for (final service in filteredServices) {
      final budgetScore = RecommendationScoring.calculateBudgetScore(
        service,
        input,
      );

      final eventScore = RecommendationScoring.calculateEventScore(
        service,
        input,
      );

      final locationScore = RecommendationScoring.calculateLocationScore(
        service,
        input,
      );

      final themeScore = RecommendationScoring.calculateThemeScore(
        service,
        input,
      );

      final ratingScore = RecommendationScoring.calculateRatingScore(service);

      // Step 3: Calculate final weighted score.
      final matchScore = RecommendationScoring.calculateMatchScore(
        budgetScore: budgetScore,
        eventScore: eventScore,
        locationScore: locationScore,
        themeScore: themeScore,
        ratingScore: ratingScore,
      );

      // Step 4: Generate an explanation.
      final reason = _generateRecommendationReason(
        budgetScore: budgetScore,
        eventScore: eventScore,
        locationScore: locationScore,
        themeScore: themeScore,
        ratingScore: ratingScore,
      );

      recommendations.add(
        AIRecommendationModel(
          service: service,
          matchScore: matchScore,
          budgetScore: budgetScore,
          locationScore: locationScore,
          eventScore: eventScore,
          themeScore: themeScore,
          ratingScore: ratingScore,
          recommendationReason: reason,
        ),
      );
    }

    // Step 5: Rank recommendations.
    final ranked = RecommendationRanker.rankRecommendations(recommendations);

    // Step 6: Optionally limit the number of results.
    if (limit != null) {
      if (limit <= 0) {
        return [];
      }

      return ranked.take(limit).toList(growable: false);
    }

    return ranked;
  }

  /// Explain why a service was recommended.
  static String _generateRecommendationReason({
    required double budgetScore,
    required double eventScore,
    required double locationScore,
    required double themeScore,
    required double ratingScore,
  }) {
    final reasons = <String>[];

    if (budgetScore >= 90) {
      reasons.add('Fits your budget');
    }

    if (eventScore == 100) {
      reasons.add('Matches your event type');
    }

    if (locationScore == 100) {
      reasons.add('Available in your location');
    }

    if (themeScore == 100) {
      reasons.add('Matches your preferred theme');
    }

    if (ratingScore >= 80) {
      reasons.add('Highly rated service');
    }

    if (reasons.isEmpty) {
      return 'Suggested based on your event preferences';
    }

    return reasons.join(' • ');
  }
}
