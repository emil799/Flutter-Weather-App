class WeatherLocation {
  final String id;
  final String name;
  final String country;
  final String? admin1;
  final double latitude;
  final double longitude;
  final String? customLabel;

  const WeatherLocation({
    required this.id,
    required this.name,
    required this.country,
    this.admin1,
    required this.latitude,
    required this.longitude,
    this.customLabel,
  });

  String get displayName {
    final custom = customLabel?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    return name;
  }

  String get subtitle {
    final parts = <String>[];
    if (admin1 != null && admin1!.trim().isNotEmpty && admin1!.trim() != name) {
      parts.add(admin1!.trim());
    }
    if (country.trim().isNotEmpty) {
      parts.add(country.trim());
    }
    return parts.join(', ');
  }

  WeatherLocation copyWith({
    String? id,
    String? name,
    String? country,
    String? admin1,
    double? latitude,
    double? longitude,
    String? customLabel,
    bool clearCustomLabel = false,
  }) {
    return WeatherLocation(
      id: id ?? this.id,
      name: name ?? this.name,
      country: country ?? this.country,
      admin1: admin1 ?? this.admin1,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      customLabel: clearCustomLabel ? null : (customLabel ?? this.customLabel),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'country': country,
      'admin1': admin1,
      'latitude': latitude,
      'longitude': longitude,
      'customLabel': customLabel,
    };
  }

  factory WeatherLocation.fromJson(Map<String, dynamic> json) {
    return WeatherLocation(
      id: json['id'] as String,
      name: json['name'] as String,
      country: (json['country'] as String?) ?? '',
      admin1: json['admin1'] as String?,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      customLabel: json['customLabel'] as String?,
    );
  }

  static const List<WeatherLocation> defaults = [
    WeatherLocation(
      id: 'default_sofia',
      name: 'София',
      country: 'България',
      admin1: 'София-град',
      latitude: 42.6977,
      longitude: 23.3219,
    ),
    WeatherLocation(
      id: 'default_plovdiv',
      name: 'Пловдив',
      country: 'България',
      admin1: 'Пловдив',
      latitude: 42.1354,
      longitude: 24.7453,
    ),
  ];
}
