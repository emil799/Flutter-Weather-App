import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_model.dart';
import '../models/weather_models.dart';
import '../services/geocoding_service.dart';
import '../services/weather_service.dart';

class WeatherProvider extends ChangeNotifier {
  static const String _locationsPrefKey = 'saved_weather_locations_v1';
  static const String _selectedLocationPrefKey = 'selected_weather_location_id_v1';

  final WeatherService _weatherService;
  final GeocodingService _geocodingService;

  final List<WeatherLocation> _locations = [];
  final Map<String, WeatherData> _weatherByLocation = {};
  final Map<String, bool> _loadingByLocation = {};
  final Map<String, String?> _errorByLocation = {};

  String? _selectedLocationId;
  int _currentTabIndex = 0;
  bool _initialized = false;
  DateTime _nowUtc = DateTime.now().toUtc();
  Timer? _clockTimer;

  WeatherProvider({
    WeatherService? weatherService,
    GeocodingService? geocodingService,
    bool autoInit = true,
  })  : _weatherService = weatherService ?? WeatherService(),
        _geocodingService = geocodingService ?? GeocodingService() {
    if (autoInit) {
      init();
    }
    // Keep hourly lists dynamically aligned with current time as hours roll over.
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final current = DateTime.now().toUtc();
      if (current.minute != _nowUtc.minute || current.hour != _nowUtc.hour) {
        _nowUtc = current;
        notifyListeners();
      }
    });
  }

  List<WeatherLocation> get locations => List.unmodifiable(_locations);
  String? get selectedLocationId => _selectedLocationId;
  int get currentTabIndex => _currentTabIndex;
  bool get initialized => _initialized;
  DateTime get nowUtc => _nowUtc;
  GeocodingService get geocodingService => _geocodingService;

  WeatherLocation? get selectedLocation {
    if (_locations.isEmpty) return null;
    if (_selectedLocationId == null) return _locations.first;
    for (final loc in _locations) {
      if (loc.id == _selectedLocationId) return loc;
    }
    return _locations.first;
  }

  WeatherData? get selectedWeather {
    final loc = selectedLocation;
    if (loc == null) return null;
    return _weatherByLocation[loc.id];
  }

  WeatherData? weatherFor(String locationId) => _weatherByLocation[locationId];
  bool isLoadingFor(String locationId) => _loadingByLocation[locationId] ?? false;
  String? errorFor(String locationId) => _errorByLocation[locationId];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final rawLocations = prefs.getString(_locationsPrefKey);

    if (rawLocations == null) {
      _locations
        ..clear()
        ..addAll(WeatherLocation.defaults);
      await _persistLocations();
    } else {
      try {
        final decoded = jsonDecode(rawLocations) as List;
        _locations
          ..clear()
          ..addAll(
            decoded.map(
              (item) => WeatherLocation.fromJson(item as Map<String, dynamic>),
            ),
          );
      } catch (_) {
        _locations
          ..clear()
          ..addAll(WeatherLocation.defaults);
      }
    }

    final savedSelected = prefs.getString(_selectedLocationPrefKey);
    if (savedSelected != null && _locations.any((l) => l.id == savedSelected)) {
      _selectedLocationId = savedSelected;
    } else if (_locations.isNotEmpty) {
      _selectedLocationId = _locations.first.id;
    }

    _initialized = true;
    notifyListeners();

    await refreshAllLocations();
  }

  void setTabIndex(int index) {
    final clamped = index.clamp(0, 3);
    if (_currentTabIndex == clamped) return;
    _currentTabIndex = clamped;
    notifyListeners();
  }

  Future<void> selectLocation(
    String locationId, {
    bool openTodayTab = false,
  }) async {
    if (!_locations.any((l) => l.id == locationId)) return;
    _selectedLocationId = locationId;
    if (openTodayTab) {
      _currentTabIndex = 1;
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_selectedLocationPrefKey, locationId);

    // Fetch fresh individual weather data if missing or stale (> 15 min).
    final existing = _weatherByLocation[locationId];
    final isStale = existing == null ||
        DateTime.now().toUtc().difference(existing.fetchedAt).inMinutes >= 15;
    if (isStale) {
      await fetchWeather(locationId);
    }
  }

  Future<bool> addLocation(WeatherLocation location) async {
    // Avoid duplicates by id or very close coordinates.
    final exists = _locations.any(
      (l) =>
          l.id == location.id ||
          ((l.latitude - location.latitude).abs() < 0.01 &&
              (l.longitude - location.longitude).abs() < 0.01),
    );
    if (exists) {
      return false;
    }

    _locations.add(location);
    _selectedLocationId ??= location.id;
    notifyListeners();
    await _persistLocations();
    await fetchWeather(location.id);
    return true;
  }

  Future<void> updateLocation(
    String oldId,
    WeatherLocation updatedLocation, {
    required bool coordinatesChanged,
  }) async {
    final index = _locations.indexWhere((l) => l.id == oldId);
    if (index == -1) return;

    _locations[index] = updatedLocation;
    if (_selectedLocationId == oldId) {
      _selectedLocationId = updatedLocation.id;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_selectedLocationPrefKey, updatedLocation.id);
    }

    if (oldId != updatedLocation.id || coordinatesChanged) {
      _weatherByLocation.remove(oldId);
      _errorByLocation.remove(oldId);
      _loadingByLocation.remove(oldId);
    }

    notifyListeners();
    await _persistLocations();

    if (coordinatesChanged || !_weatherByLocation.containsKey(updatedLocation.id)) {
      await fetchWeather(updatedLocation.id);
    }
  }

  Future<void> deleteLocation(String locationId) async {
    final index = _locations.indexWhere((l) => l.id == locationId);
    if (index == -1) return;

    _locations.removeAt(index);
    _weatherByLocation.remove(locationId);
    _errorByLocation.remove(locationId);
    _loadingByLocation.remove(locationId);

    if (_selectedLocationId == locationId) {
      _selectedLocationId = _locations.isNotEmpty ? _locations.first.id : null;
      final prefs = await SharedPreferences.getInstance();
      if (_selectedLocationId != null) {
        await prefs.setString(_selectedLocationPrefKey, _selectedLocationId!);
      } else {
        await prefs.remove(_selectedLocationPrefKey);
      }
    }

    notifyListeners();
    await _persistLocations();
  }

  Future<void> restoreLocation(WeatherLocation location) async {
    if (_locations.any((l) => l.id == location.id)) return;
    _locations.add(location);
    _selectedLocationId ??= location.id;
    notifyListeners();
    await _persistLocations();
    await fetchWeather(location.id);
  }

  Future<void> refreshAllLocations() async {
    final ids = _locations.map((l) => l.id).toList();
    await Future.wait(ids.map((id) => fetchWeather(id)));
  }

  Future<void> fetchWeather(String locationId) async {
    WeatherLocation? location;
    for (final l in _locations) {
      if (l.id == locationId) {
        location = l;
        break;
      }
    }
    if (location == null) return;

    _loadingByLocation[locationId] = true;
    _errorByLocation[locationId] = null;
    notifyListeners();

    try {
      final data = await _weatherService.fetchWeatherForLocation(location);
      _weatherByLocation[locationId] = data;
      _errorByLocation[locationId] = null;
    } catch (e) {
      _errorByLocation[locationId] = 'Неуспешно зареждане на данните. Проверете интернет връзката.';
    } finally {
      _loadingByLocation[locationId] = false;
      _nowUtc = DateTime.now().toUtc();
      notifyListeners();
    }
  }

  Future<void> _persistLocations() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_locations.map((l) => l.toJson()).toList());
    await prefs.setString(_locationsPrefKey, encoded);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  /// Smart icon selector matching the requested weather icon system with wide
  /// variety based on WMO weather code, temperature, precipitation probability,
  /// and day/night state.
  static IconData getSmartWeatherIcon({
    required int weatherCode,
    required double temperature,
    required int precipitationProbability,
    required bool isDay,
  }) {
    // Thunderstorms (95, 96, 99)
    if (weatherCode >= 95) {
      return weatherCode >= 96 ? Icons.thunderstorm : Icons.flash_on;
    }

    // Snow showers & snowfall (71-77, 85-86)
    if ((weatherCode >= 71 && weatherCode <= 77) ||
        weatherCode == 85 ||
        weatherCode == 86) {
      if (weatherCode == 75 || weatherCode == 86 || precipitationProbability >= 70) {
        return Icons.cloudy_snowing;
      }
      return Icons.ac_unit;
    }

    // Freezing rain / drizzle (56-57, 66-67)
    if (weatherCode == 56 ||
        weatherCode == 57 ||
        weatherCode == 66 ||
        weatherCode == 67) {
      return Icons.cloudy_snowing;
    }

    // Rain & showers (61-65, 80-82)
    if ((weatherCode >= 61 && weatherCode <= 65) ||
        (weatherCode >= 80 && weatherCode <= 82)) {
      if (temperature <= 0.5 && precipitationProbability > 30) {
        return Icons.cloudy_snowing;
      }
      return Icons.grain;
    }

    // Drizzle (51-55)
    if (weatherCode >= 51 && weatherCode <= 55) {
      if (temperature <= 0.0) {
        return Icons.ac_unit;
      }
      return precipitationProbability > 50 ? Icons.grain : Icons.water_drop;
    }

    // Fog / rime fog (45, 48)
    if (weatherCode == 45 || weatherCode == 48) {
      return Icons.blur_on;
    }

    // Overcast (3)
    if (weatherCode == 3) {
      if (precipitationProbability > 75) {
        return temperature <= 0.5 ? Icons.cloudy_snowing : Icons.grain;
      }
      return Icons.cloud;
    }

    // Partly cloudy (2)
    if (weatherCode == 2) {
      if (precipitationProbability > 70) {
        return temperature <= 0.5 ? Icons.ac_unit : Icons.grain;
      }
      return isDay ? Icons.wb_cloudy : Icons.cloud_queue;
    }

    // Mainly clear (1)
    if (weatherCode == 1) {
      return isDay ? Icons.cloud_queue : Icons.nights_stay;
    }

    // Clear sky (0)
    if (weatherCode == 0) {
      if (precipitationProbability > 75) {
        return temperature <= 0.5 ? Icons.ac_unit : Icons.grain;
      }
      return isDay ? Icons.wb_sunny : Icons.nights_stay;
    }

    // Fallback for any other mapped codes
    return isDay ? Icons.wb_sunny : Icons.nights_stay;
  }

  static IconData getWeatherIcon(String iconCode) {
    final isDay = !iconCode.endsWith('n');
    final prefix = iconCode.length >= 2 ? iconCode.substring(0, 2) : iconCode;
    final code = int.tryParse(prefix) ?? 0;

    if (code >= 95) return Icons.thunderstorm;
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
      return Icons.ac_unit;
    }
    if (code == 56 || code == 57 || code == 66 || code == 67) {
      return Icons.cloudy_snowing;
    }
    if ((code >= 51 && code <= 65) || (code >= 80 && code <= 82)) {
      return Icons.grain;
    }
    if (code == 45 || code == 48) return Icons.blur_on;
    if (code == 3) return Icons.cloud;
    if (code == 2) return isDay ? Icons.wb_cloudy : Icons.cloud_queue;
    if (code == 1) return isDay ? Icons.cloud_queue : Icons.nights_stay;
    return isDay ? Icons.wb_sunny : Icons.nights_stay;
  }
}
