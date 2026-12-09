import 'package:cloud_firestore/cloud_firestore.dart';

class ServiceModel {
  final String id;
  final String vendorId;
  final String name;
  final String description;
  final String category;
  final double price;
  final String location;
  final String imageUrl;
  final bool isAvailable;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Payment settings.
  final bool depositEnabled;
  final int depositPercentage;

  ServiceModel({
    required this.id,
    required this.vendorId,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    required this.location,
    required this.imageUrl,
    required this.isAvailable,
    required this.createdAt,
    required this.updatedAt,
    this.depositEnabled = false,
    this.depositPercentage = 0,
  });

  // =========================================
  // Payment getters
  // =========================================

  int get totalAmount {
    if (!price.isFinite || price <= 0) {
      return 0;
    }

    return (price * 100).round();
  }

  int get depositAmount {
    if (!depositEnabled || depositPercentage < 1 || depositPercentage > 99) {
      return 0;
    }

    return (totalAmount * depositPercentage + 50) ~/ 100;
  }

  bool get supportsDeposit =>
      depositEnabled &&
      depositPercentage >= 1 &&
      depositPercentage <= 99 &&
      depositAmount > 0 &&
      depositAmount < totalAmount;

  double get depositAmountInSAR => supportsDeposit ? depositAmount / 100 : 0.0;

  double get remainingAmountInSAR =>
      supportsDeposit ? (totalAmount - depositAmount) / 100 : totalAmount / 100;

  // =========================================
  // Read Firestore values
  // =========================================

  static String _readString(dynamic value) {
    return value?.toString().trim() ?? '';
  }

  static String _readVendorId(Map<String, dynamic> map) {
    final providerId = _readString(map['providerId']);

    if (providerId.isNotEmpty) {
      return providerId;
    }

    return _readString(map['vendorId']);
  }

  static String _readImageUrl(Map<String, dynamic> map) {
    final imageUrl = _readString(map['imageUrl']);

    if (imageUrl.isNotEmpty) {
      return imageUrl;
    }

    final imageUrls = map['imageUrls'];

    if (imageUrls is List) {
      for (final image in imageUrls) {
        final url = _readString(image);

        if (url.isNotEmpty) {
          return url;
        }
      }
    }

    return '';
  }

  static double _readPrice(dynamic value) {
    final price = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '') ?? 0.0;

    return price.isFinite && price >= 0 ? price : 0.0;
  }

  static DateTime _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.now();
  }

  // =========================================
  // From Firestore
  // =========================================

  factory ServiceModel.fromMap(Map<String, dynamic> map, String documentId) {
    final vendorId = _readVendorId(map);

    final rawPercentage = map['depositPercentage'];

    final percentage = rawPercentage is int ? rawPercentage : 0;

    final enabled =
        map['depositEnabled'] == true && percentage >= 1 && percentage <= 99;

    return ServiceModel(
      id: documentId,
      vendorId: vendorId,
      name: _readString(map['name']),
      description: _readString(map['description']),
      category: _readString(map['category']),
      price: _readPrice(map['price']),
      location: _readString(map['location']),
      imageUrl: _readImageUrl(map),

      isAvailable: map['isAvailable'] is bool
          ? map['isAvailable'] as bool
          : true,

      createdAt: _readDate(map['createdAt']),
      updatedAt: _readDate(map['updatedAt']),

      depositEnabled: enabled,
      depositPercentage: enabled ? percentage : 0,
    );
  }

  // =========================================
  // To Firestore
  // =========================================

  Map<String, dynamic> toMap() {
    return {
      'vendorId': vendorId,
      'providerId': vendorId,
      'name': name,
      'description': description,
      'category': category,
      'price': price,
      'location': location,
      'imageUrl': imageUrl,

      'imageUrls': imageUrl.trim().isEmpty ? <String>[] : <String>[imageUrl],

      'isAvailable': isAvailable,

      'depositEnabled': depositEnabled,

      'depositPercentage': depositEnabled ? depositPercentage : 0,

      'createdAt': Timestamp.fromDate(createdAt),

      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // =========================================
  // Copy model
  // =========================================

  ServiceModel copyWith({
    String? id,
    String? vendorId,
    String? name,
    String? description,
    String? category,
    double? price,
    String? location,
    String? imageUrl,
    bool? isAvailable,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? depositEnabled,
    int? depositPercentage,
  }) {
    final enabled = depositEnabled ?? this.depositEnabled;

    return ServiceModel(
      id: id ?? this.id,
      vendorId: vendorId ?? this.vendorId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      price: price ?? this.price,
      location: location ?? this.location,
      imageUrl: imageUrl ?? this.imageUrl,
      isAvailable: isAvailable ?? this.isAvailable,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,

      depositEnabled: enabled,

      depositPercentage: enabled
          ? depositPercentage ?? this.depositPercentage
          : 0,
    );
  }
}
