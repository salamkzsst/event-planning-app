import '../models/ai_input_model.dart';
import '../models/ai_service_model.dart';

class RecommendationScoring {
  static const double budgetWeight = 0.30;
  static const double eventWeight = 0.25;
  static const double locationWeight = 0.20;
  static const double themeWeight = 0.15;
  static const double ratingWeight = 0.10;

  // Neutral score when optional information is missing.
  static const double neutralScore = 50.0;

  static double _clamp(double value) {
    return value.clamp(0.0, 100.0).toDouble();
  }

  static bool _same(String a, String b) {
    return a.trim().toLowerCase() == b.trim().toLowerCase();
  }

  static bool _containsIgnoreCase(List<String> values, String target) {
    return values.any((value) => _same(value, target));
  }

  // 1. Budget matching score.
  static double calculateBudgetScore(
    AIServiceModel service,
    AIInputModel input,
  ) {
    if (input.budget <= 0) return 0;

    if (service.price > input.budget) return 0;

    final ratio = service.price / input.budget;

    if (ratio <= 0.8) return 100;
    if (ratio <= 1.0) return 90;

    return 0;
  }

  // 2. Location matching score.
  static double calculateLocationScore(
    AIServiceModel service,
    AIInputModel input,
  ) {
    if (input.location.trim().isEmpty || service.location.trim().isEmpty) {
      return neutralScore;
    }

    return _same(service.location, input.location) ? 100 : 0;
  }

  // 3. Event type matching score.
  static double calculateEventScore(
    AIServiceModel service,
    AIInputModel input,
  ) {
    if (service.supportedEventTypes.isEmpty) {
      return neutralScore;
    }

    return _containsIgnoreCase(service.supportedEventTypes, input.eventType)
        ? 100
        : 0;
  }

  // 4. Theme matching score.
  static double calculateThemeScore(
    AIServiceModel service,
    AIInputModel input,
  ) {
    if (input.preferredTheme.trim().isEmpty ||
        service.supportedThemes.isEmpty) {
      return neutralScore;
    }

    return _containsIgnoreCase(service.supportedThemes, input.preferredTheme)
        ? 100
        : 0;
  }

  // 5. Rating score.
  static double calculateRatingScore(AIServiceModel service) {
    if (service.rating <= 0) {
      return neutralScore;
    }

    return _clamp((service.rating / 5.0) * 100);
  }

  // 6. Final weighted matching score.
  static double calculateMatchScore({
    required double budgetScore,
    required double eventScore,
    required double locationScore,
    required double themeScore,
    required double ratingScore,
  }) {
    final score =
        (budgetScore * budgetWeight) +
        (eventScore * eventWeight) +
        (locationScore * locationWeight) +
        (themeScore * themeWeight) +
        (ratingScore * ratingWeight);

    return _clamp(score);
  }
}
