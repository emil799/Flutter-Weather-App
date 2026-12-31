import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/location_model.dart';

/// Separate API service for searching cities and countries in both
/// Bulgarian and English via Open-Meteo Geocoding API.
class GeocodingService {
  static const String _baseUrl = 'https://geocoding-api.open-meteo.com/v1/search';

  Future<List<WeatherLocation>> searchCities(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.length < 2) {
      return [];
    }

    // Query in Bulgarian first for localized names, and also in English
    // when helpful so queries in both languages return accurate results.
    final resultsBg = await _fetch(query, 'bg');
    final merged = <String, WeatherLocation>{};
    for (final loc in resultsBg) {
      merged[loc.id] = loc;
    }

    // If the Bulgarian query yielded few results, supplement with English query.
    if (merged.length < 5) {
      final resultsEn = await _fetch(query, 'en');
      for (final loc in resultsEn) {
        merged.putIfAbsent(loc.id, () => loc);
      }
    }

    return merged.values.toList();
  }

  Future<List<WeatherLocation>> _fetch(String query, String language) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'name': query,
        'count': '15',
        'language': language,
        'format': 'json',
      },
    );

    final response = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Грешка при търсене на местоположение (${response.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final rawResults = decoded['results'];
    if (rawResults is! List) {
      return [];
    }

    return rawResults.map((item) {
      final map = item as Map<String, dynamic>;
      final idNum = map['id'] ?? '${map['latitude']}_${map['longitude']}';
      return WeatherLocation(
        id: 'city_$idNum',
        name: (map['name'] as String?) ?? query,
        country: (map['country'] as String?) ?? (map['country_code'] as String?) ?? '',
        admin1: map['admin1'] as String?,
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
      );
    }).toList();
  }
}
