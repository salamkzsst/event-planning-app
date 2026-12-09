import '../models/ai_recommendation_model.dart';

class RecommendationRanker {
  /// Sort recommendations by matching score.
  ///
  /// Higher scores come first.
  /// If scores are equal, cheaper services come first.
  static List<AIRecommendationModel> rankRecommendations(
    List<AIRecommendationModel> recommendations,
  ) {
    final ranked = List<AIRecommendationModel>.from(recommendations);

    ranked.sort((a, b) {
      // 1. Compare overall matching scores.
      final scoreComparison = b.matchScore.compareTo(a.matchScore);

      if (scoreComparison != 0) {
        return scoreComparison;
      }

      // 2. Prefer the cheaper service when tied.
      final priceComparison = a.service.price.compareTo(b.service.price);

      if (priceComparison != 0) {
        return priceComparison;
      }

      // 3. Keep deterministic ordering.
      return a.service.serviceId.compareTo(b.service.serviceId);
    });

    return ranked;
  }

  /// Return only the top recommendations.
  static List<AIRecommendationModel> getTopRecommendations(
    List<AIRecommendationModel> recommendations, {
    int limit = 5,
  }) {
    if (limit <= 0) {
      return [];
    }

    final ranked = rankRecommendations(recommendations);

    return ranked.take(limit).toList(growable: false);
  }
}
