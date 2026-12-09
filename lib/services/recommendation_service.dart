import '../models/service_model.dart';

class RecommendationService {
  List<ServiceModel> getRecommendedServices({
    required List<ServiceModel> services,
    required String eventType,
    required double budget,
    required String location,
    List<String> preferences = const [],
    String? serviceCategory,
  }) {
    final normalizedEventType = eventType.trim().toLowerCase();

    final normalizedLocation = location.trim().toLowerCase();

    final normalizedPreferences = preferences
        .map((preference) => preference.trim().toLowerCase())
        .where((preference) => preference.isNotEmpty)
        .toSet();

    final scoredServices = <_ScoredService>[];

    for (final service in services) {
      if (!service.isAvailable) {
        continue;
      }

      final category = service.category.trim().toLowerCase();

      final serviceLocation = service.location.trim().toLowerCase();

      final serviceName = service.name.trim().toLowerCase();

      final description = service.description.trim().toLowerCase();

      double score = 0;

      if (serviceCategory != null &&
          serviceCategory.trim().isNotEmpty &&
          category == serviceCategory.trim().toLowerCase()) {
        score += 30;
      }

      if (category.contains(normalizedEventType) ||
          serviceName.contains(normalizedEventType) ||
          description.contains(normalizedEventType)) {
        score += 20;
      }

      if (normalizedLocation.isNotEmpty &&
          serviceLocation.contains(normalizedLocation)) {
        score += 25;
      }

      if (budget > 0) {
        if (service.price <= budget) {
          score += 20;
        } else if (service.price <= budget * 1.10) {
          score += 10;
        }
      }

      for (final preference in normalizedPreferences) {
        if (category.contains(preference) ||
            serviceName.contains(preference) ||
            description.contains(preference) ||
            serviceLocation.contains(preference)) {
          score += 5;
        }
      }

      scoredServices.add(_ScoredService(service: service, score: score));
    }

    scoredServices.sort((a, b) {
      final scoreComparison = b.score.compareTo(a.score);

      if (scoreComparison != 0) {
        return scoreComparison;
      }

      return a.service.price.compareTo(b.service.price);
    });

    return scoredServices.map((item) => item.service).toList(growable: false);
  }
}

class _ScoredService {
  final ServiceModel service;
  final double score;

  _ScoredService({required this.service, required this.score});
}
