import '../../models/service_model.dart';
import '../../services/service_service.dart';

import '../models/ai_input_model.dart';
import '../models/ai_service_model.dart';
import '../models/ai_recommendation_model.dart';
import '../recommendation/recommendation_engine.dart';

class AIRecommendationService {
  ServiceService? _serviceService;

  AIRecommendationService({this._serviceService});

  // Generate recommendations without Firebase.
  List<AIRecommendationModel> getRecommendations({
    required AIInputModel input,
    required List<AIServiceModel> services,
    int limit = 10,
  }) {
    if (limit <= 0) {
      return [];
    }

    return RecommendationEngine.generateRecommendations(
      input: input,
      services: services,
      limit: limit,
    );
  }

  // Recommend services from a supplied list.
  List<AIRecommendationModel> recommendFromServices({
    required AIInputModel input,
    required List<AIServiceModel> services,
    int limit = 10,
  }) {
    return getRecommendations(input: input, services: services, limit: limit);
  }

  // Fetch real services from Firestore.
  Future<List<AIRecommendationModel>> getRecommendationsFromFirestore({
    required AIInputModel input,
    int limit = 10,
  }) async {
    if (limit <= 0) {
      return [];
    }

    // Create ServiceService only when needed.
    final serviceService = _serviceService ??= ServiceService();

    // Fetch services from Firestore.
    final List<ServiceModel> services = await serviceService.getServices();

    // Convert to AI service models.
    final List<AIServiceModel> aiServices = services
        .map((service) => AIServiceModel.fromServiceModel(service))
        .toList();

    // Generate ranked recommendations.
    return getRecommendations(input: input, services: aiServices, limit: limit);
  }
}
