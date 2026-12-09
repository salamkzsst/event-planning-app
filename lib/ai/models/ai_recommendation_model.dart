import 'ai_service_model.dart';

class AIRecommendationModel {
  final AIServiceModel service;

  final double matchScore;
  final double budgetScore;
  final double locationScore;
  final double eventScore;
  final double themeScore;
  final double ratingScore;

  final String recommendationReason;

  const AIRecommendationModel({
    required this.service,
    required this.matchScore,
    required this.budgetScore,
    required this.locationScore,
    required this.eventScore,
    required this.themeScore,
    required this.ratingScore,
    required this.recommendationReason,
  });

  // Display the overall matching percentage.
  double get matchPercentage => matchScore.clamp(0.0, 100.0).toDouble();

  // Convert recommendation into a Map.
  Map<String, dynamic> toMap() {
    return {
      'service': service.toMap(),
      'matchScore': matchScore,
      'budgetScore': budgetScore,
      'locationScore': locationScore,
      'eventScore': eventScore,
      'themeScore': themeScore,
      'ratingScore': ratingScore,
      'recommendationReason': recommendationReason,
    };
  }

  // Restore recommendation from a Map.
  factory AIRecommendationModel.fromMap(Map<String, dynamic> map) {
    double readScore(dynamic value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '') ?? 0.0;
    }

    return AIRecommendationModel(
      service: AIServiceModel.fromMap(
        Map<String, dynamic>.from(map['service'] as Map),
      ),
      matchScore: readScore(map['matchScore']),
      budgetScore: readScore(map['budgetScore']),
      locationScore: readScore(map['locationScore']),
      eventScore: readScore(map['eventScore']),
      themeScore: readScore(map['themeScore']),
      ratingScore: readScore(map['ratingScore']),
      recommendationReason: (map['recommendationReason'] ?? '').toString(),
    );
  }
}
