class AIInputModel {
  final String eventType;
  final DateTime eventDate;
  final String location;
  final int guestCount;
  final double budget;
  final String eventStyle;
  final String venuePreference;
  final List<String> preferredServices;
  final String additionalNotes;

  AIInputModel({
    required this.eventType,
    required this.eventDate,
    required this.location,
    required this.guestCount,
    required this.budget,
    required this.eventStyle,
    required this.venuePreference,
    required List<String> preferredServices,
    this.additionalNotes = '',
  }) : preferredServices = List.unmodifiable(preferredServices);

  // Compatibility with the recommendation engine.
  String get preferredTheme => eventStyle;

  List<String> get requiredCategories => preferredServices;

  List<String> get preferredColors => const [];

  static const List<String> eventTypes = [
    'Wedding',
    'Graduation',
    'Birthday',
    'Engagement',
    'Corporate Event',
    'Other',
  ];

  static const List<String> eventStyles = [
    'Elegant',
    'Modern',
    'Classic',
    'Minimal',
    'Luxury',
    'Traditional',
  ];

  static const List<String> venuePreferences = [
    'Indoor',
    'Outdoor',
    'No Preference',
  ];

  static const List<String> availableServices = [
    'Venue',
    'Catering',
    'Decoration',
    'Photography',
    'Videography',
    'Music',
    'Flowers',
  ];

  Map<String, dynamic> toJson() {
    return {
      'eventType': eventType,
      'eventDate': eventDate.toIso8601String(),
      'location': location,
      'guestCount': guestCount,
      'budget': budget,
      'eventStyle': eventStyle,
      'venuePreference': venuePreference,
      'preferredServices': preferredServices,
      'additionalNotes': additionalNotes,
    };
  }

  factory AIInputModel.fromJson(Map<String, dynamic> json) {
    return AIInputModel(
      eventType: json['eventType'] as String,
      eventDate: DateTime.parse(json['eventDate'] as String),
      location: json['location'] as String,
      guestCount: (json['guestCount'] as num).toInt(),
      budget: (json['budget'] as num).toDouble(),
      eventStyle: json['eventStyle'] as String,
      venuePreference: json['venuePreference'] as String,
      preferredServices: List<String>.from(json['preferredServices'] ?? []),
      additionalNotes: json['additionalNotes'] as String? ?? '',
    );
  }

  AIInputModel copyWith({
    String? eventType,
    DateTime? eventDate,
    String? location,
    int? guestCount,
    double? budget,
    String? eventStyle,
    String? venuePreference,
    List<String>? preferredServices,
    String? additionalNotes,
  }) {
    return AIInputModel(
      eventType: eventType ?? this.eventType,
      eventDate: eventDate ?? this.eventDate,
      location: location ?? this.location,
      guestCount: guestCount ?? this.guestCount,
      budget: budget ?? this.budget,
      eventStyle: eventStyle ?? this.eventStyle,
      venuePreference: venuePreference ?? this.venuePreference,
      preferredServices: preferredServices ?? this.preferredServices,
      additionalNotes: additionalNotes ?? this.additionalNotes,
    );
  }
}
