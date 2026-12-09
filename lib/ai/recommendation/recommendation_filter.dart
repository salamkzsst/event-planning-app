import '../models/ai_input_model.dart';
import '../models/ai_service_model.dart';

class RecommendationFilter {
  /// Filters services based on availability,
  /// budget, and required categories.
  static List<AIServiceModel> filterServices(
    List<AIServiceModel> services,
    AIInputModel input,
  ) {
    // Invalid budget or empty services.
    if (input.budget <= 0 || services.isEmpty) {
      return [];
    }

    // Normalize required categories.
    final categories = input.requiredCategories
        .map((category) => category.trim().toLowerCase())
        .where((category) => category.isNotEmpty)
        .toSet();

    return services
        .where((service) {
          // 1. Exclude unavailable services.
          if (!service.isAvailable) {
            return false;
          }

          // 2. Exclude invalid or over-budget prices.
          if (service.price < 0 || service.price > input.budget) {
            return false;
          }

          // 3. Filter by selected service categories.
          if (categories.isNotEmpty &&
              !categories.contains(service.category.trim().toLowerCase())) {
            return false;
          }

          return true;
        })
        .toList(growable: false);
  }
}
