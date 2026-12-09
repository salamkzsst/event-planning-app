import '../../models/service_model.dart';

class AIServiceModel {
  final String serviceId;
  final String providerId;
  final String serviceName;
  final String category;
  final double price;
  final String location;
  final double rating;
  final List<String> supportedEventTypes;
  final List<String> supportedThemes;
  final bool isAvailable;

  const AIServiceModel({
    required this.serviceId,
    required this.providerId,
    required this.serviceName,
    required this.category,
    required this.price,
    required this.location,
    required this.rating,
    required this.supportedEventTypes,
    required this.supportedThemes,
    required this.isAvailable,
  });

  // Convert existing Meeaad services into AI services.
  factory AIServiceModel.fromServiceModel(ServiceModel service) {
    return AIServiceModel(
      serviceId: service.id,
      providerId: service.vendorId,
      serviceName: service.name,
      category: service.category,
      price: service.price,
      location: service.location,
      rating: 0.0,
      supportedEventTypes: const [],
      supportedThemes: const [],
      isAvailable: service.isAvailable,
    );
  }

  factory AIServiceModel.fromMap(Map<String, dynamic> data) {
    double readDouble(dynamic value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '') ?? 0.0;
    }

    List<String> readStringList(dynamic value) {
      if (value is List) {
        return value.map((item) => item.toString()).toList();
      }
      return [];
    }

    return AIServiceModel(
      serviceId: (data['serviceId'] ?? data['id'] ?? '').toString(),
      providerId: (data['providerId'] ?? data['vendorId'] ?? '').toString(),
      serviceName: (data['serviceName'] ?? data['name'] ?? '').toString(),
      category: (data['category'] ?? '').toString(),
      price: readDouble(data['price']),
      location: (data['location'] ?? data['city'] ?? '').toString(),
      rating: readDouble(data['rating']),
      supportedEventTypes: readStringList(data['supportedEventTypes']),
      supportedThemes: readStringList(data['supportedThemes']),
      isAvailable: data['isAvailable'] is bool
          ? data['isAvailable'] as bool
          : true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'serviceId': serviceId,
      'providerId': providerId,
      'serviceName': serviceName,
      'category': category,
      'price': price,
      'location': location,
      'rating': rating,
      'supportedEventTypes': supportedEventTypes,
      'supportedThemes': supportedThemes,
      'isAvailable': isAvailable,
    };
  }
}
