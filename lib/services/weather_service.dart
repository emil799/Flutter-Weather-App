import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/location_model.dart';
import '../models/weather_models.dart';
import '../utils/bg_date_formatter.dart';

class WeatherService {
  static const String _forecastUrl = 'https://api.open-meteo.com/v1/forecast';
  static const String _archiveUrl = 'https://archive-api.open-meteo.com/v1/archive';

  Future<WeatherData> fetchWeatherForLocation(WeatherLocation location) async {
    final uri = Uri.parse(_forecastUrl).replace(
      queryParameters: {
        'latitude': location.latitude.toStringAsFixed(4),
        'longitude': location.longitude.toStringAsFixed(4),
        'timezone': 'auto',
        'forecast_days': '16',
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,rain,showers,snowfall,weather_code,cloud_cover,wind_speed_10m',
        'hourly':
            'temperature_2m,apparent_temperature,precipitation_probability,precipitation,rain,showers,snowfall,weather_code,is_day,cloud_cover',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_probability_mean,rain_sum,showers_sum,snowfall_sum,precipitation_sum',
      },
    );

    final response = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Грешка при зареждане на времето (${response.statusCode})');
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final utcOffsetSeconds = (data['utc_offset_seconds'] as num?)?.toInt() ?? 0;
    final timezone = (data['timezone'] as String?) ?? 'UTC';

    final hourly = _parseHourly(data['hourly'] as Map<String, dynamic>);
    final directDaily = _parseDirectDaily(
      data['daily'] as Map<String, dynamic>,
      hourly,
    );

    // Extend up to 30 days using Open-Meteo Archive API (same calendar days
    // from the previous year) so the 30-day tab is backed by real API data.
    final fullDaily = await _extendTo30Days(
      location: location,
      directDaily: directDaily,
    );

    final currentMap = data['current'] as Map<String, dynamic>;
    final currentTime = _parseLocalIso((currentMap['time'] as String?) ?? '');
    final currentCode = (currentMap['weather_code'] as num?)?.toInt() ?? 0;
    final currentIsDay = ((currentMap['is_day'] as num?)?.toInt() ?? 1) == 1;
    final currentTemp = (currentMap['temperature_2m'] as num?)?.toDouble() ?? 0.0;
    final currentApparent =
        (currentMap['apparent_temperature'] as num?)?.toDouble() ?? currentTemp;
    final humidity = (currentMap['relative_humidity_2m'] as num?)?.toInt() ?? 0;
    final windSpeed = (currentMap['wind_speed_10m'] as num?)?.toDouble() ?? 0.0;
    final cloudCover = (currentMap['cloud_cover'] as num?)?.toInt() ?? 0;

    final currentPrecipProb = _resolveCurrentPrecipProbability(
      currentTime: currentTime,
      hourly: hourly,
      todayDaily: fullDaily.isNotEmpty ? fullDaily.first : null,
      fallbackPrecipitation: (currentMap['precipitation'] as num?)?.toDouble() ?? 0.0,
    );

    final todayMax = fullDaily.isNotEmpty ? fullDaily.first.maxTemp : currentTemp;
    final todayMin = fullDaily.isNotEmpty ? fullDaily.first.minTemp : currentTemp;

    return WeatherData(
      locationId: location.id,
      fetchedAt: DateTime.now().toUtc(),
      utcOffsetSeconds: utcOffsetSeconds,
      timezone: timezone,
      current: CurrentWeather(
        time: currentTime,
        temperature: currentTemp,
        apparentTemperature: currentApparent,
        precipitationProbability: currentPrecipProb,
        humidity: humidity,
        windSpeed: windSpeed,
        cloudCover: cloudCover,
        weatherCode: currentCode,
        isDay: currentIsDay,
        iconCode: buildIconCode(currentCode, currentIsDay),
        description: describeWmoCode(currentCode, currentIsDay),
        todayMaxTemp: todayMax,
        todayMinTemp: todayMin,
      ),
      hourly: hourly,
      daily: fullDaily,
    );
  }

  List<HourlyForecastItem> _parseHourly(Map<String, dynamic> hourlyMap) {
    final times = (hourlyMap['time'] as List?) ?? const [];
    final temps = (hourlyMap['temperature_2m'] as List?) ?? const [];
    final apparents = (hourlyMap['apparent_temperature'] as List?) ?? const [];
    final probs = (hourlyMap['precipitation_probability'] as List?) ?? const [];
    final rains = (hourlyMap['rain'] as List?) ?? const [];
    final showers = (hourlyMap['showers'] as List?) ?? const [];
    final snows = (hourlyMap['snowfall'] as List?) ?? const [];
    final codes = (hourlyMap['weather_code'] as List?) ?? const [];
    final isDays = (hourlyMap['is_day'] as List?) ?? const [];

    final items = <HourlyForecastItem>[];
    for (int i = 0; i < times.length; i++) {
      final time = _parseLocalIso(times[i] as String);
      final temp = _numAt(temps, i);
      final apparent = _numAt(apparents, i, fallback: temp);
      final prob = _intAt(probs, i).clamp(0, 100);
      final rainAmt = _numAt(rains, i) + _numAt(showers, i);
      final snowAmt = _numAt(snows, i);
      final code = _intAt(codes, i);
      final isDay = _intAt(isDays, i, fallback: (time.hour >= 6 && time.hour < 20) ? 1 : 0) == 1;

      items.add(
        HourlyForecastItem(
          time: time,
          temperature: temp,
          apparentTemperature: apparent,
          precipitationProbability: prob,
          rainAmount: rainAmt,
          snowfallAmount: snowAmt,
          weatherCode: code,
          isDay: isDay,
          iconCode: buildIconCode(code, isDay),
          description: describeWmoCode(code, isDay),
        ),
      );
    }
    return items;
  }

  List<DailyForecastItem> _parseDirectDaily(
    Map<String, dynamic> dailyMap,
    List<HourlyForecastItem> hourly,
  ) {
    final times = (dailyMap['time'] as List?) ?? const [];
    final maxTemps = (dailyMap['temperature_2m_max'] as List?) ?? const [];
    final minTemps = (dailyMap['temperature_2m_min'] as List?) ?? const [];
    final codes = (dailyMap['weather_code'] as List?) ?? const [];
    final maxProbs = (dailyMap['precipitation_probability_max'] as List?) ?? const [];
    final meanProbs = (dailyMap['precipitation_probability_mean'] as List?) ?? const [];
    final rainSums = (dailyMap['rain_sum'] as List?) ?? const [];
    final showersSums = (dailyMap['showers_sum'] as List?) ?? const [];
    final snowSums = (dailyMap['snowfall_sum'] as List?) ?? const [];

    final items = <DailyForecastItem>[];
    for (int i = 0; i < times.length; i++) {
      final date = _parseDateOnly(times[i] as String);
      final maxT = _numAt(maxTemps, i);
      final minT = _numAt(minTemps, i);
      final code = _intAt(codes, i);
      final maxProb = _intAt(maxProbs, i).clamp(0, 100);
      final meanProb = _intAt(meanProbs, i, fallback: maxProb).clamp(0, 100);
      final rainSum = _numAt(rainSums, i) + _numAt(showersSums, i);
      final snowSum = _numAt(snowSums, i);

      // Compute separate rain & snow probabilities using hourly breakdown if available.
      final dayHours = hourly.where((h) => BgDateFormatter.isSameDay(h.time, date)).toList();
      int rainProb;
      int snowProb;

      if (dayHours.isNotEmpty) {
        int maxRainHourProb = 0;
        int maxSnowHourProb = 0;
        for (final h in dayHours) {
          final hasSnowSignal = h.isSnow;
          final hasRainSignal = h.rainAmount > 0 ||
              _isRainCode(h.weatherCode) ||
              (h.precipitationProbability > 0 && h.temperature > 0.5 && !hasSnowSignal);

          if (hasSnowSignal) {
            maxSnowHourProb = math.max(maxSnowHourProb, h.precipitationProbability);
          }
          if (hasRainSignal) {
            maxRainHourProb = math.max(maxRainHourProb, h.precipitationProbability);
          }
        }
        rainProb = maxRainHourProb;
        snowProb = maxSnowHourProb;

        // If daily code/sum indicates precipitation but hourly split was 0, backfill gracefully.
        if (rainProb == 0 && snowProb == 0 && maxProb > 0) {
          if (_isSnowCode(code) || snowSum > rainSum) {
            snowProb = maxProb;
          } else {
            rainProb = maxProb;
          }
        }
      } else {
        // Fallback for days beyond hourly range (e.g. days 8–16 if hourly is sparse).
        final avgTemp = (maxT + minT) / 2.0;
        if (snowSum > 0 && rainSum > 0) {
          final total = snowSum + rainSum;
          snowProb = (maxProb * (snowSum / total)).round().clamp(5, 100);
          rainProb = (maxProb * (rainSum / total)).round().clamp(5, 100);
        } else if (snowSum > 0 || _isSnowCode(code) || (maxProb > 0 && avgTemp <= 0.5)) {
          snowProb = maxProb;
          rainProb = minT > 0 ? (maxProb * 0.25).round() : 0;
        } else {
          rainProb = maxProb;
          snowProb = minT < -1 && maxProb > 20 ? (maxProb * 0.2).round() : 0;
        }
      }

      items.add(
        DailyForecastItem(
          date: date,
          maxTemp: maxT,
          minTemp: minT,
          precipitationProbability: meanProb,
          rainProbability: rainProb.clamp(0, 100),
          snowProbability: snowProb.clamp(0, 100),
          weatherCode: code,
          iconCode: buildIconCode(code, true),
          description: describeWmoCode(code, true),
          isEstimate: false,
        ),
      );
    }
    return items;
  }

  Future<List<DailyForecastItem>> _extendTo30Days({
    required WeatherLocation location,
    required List<DailyForecastItem> directDaily,
  }) async {
    if (directDaily.length >= 30 || directDaily.isEmpty) {
      return directDaily;
    }

    final remainingCount = 30 - directDaily.length;
    final lastDate = directDaily.last.date;
    final futureStart = lastDate.add(const Duration(days: 1));
    final futureEnd = lastDate.add(Duration(days: remainingCount));

    // Request same calendar range from the previous year via Open-Meteo Archive API.
    final prevStart = DateTime(futureStart.year - 1, futureStart.month, futureStart.day);
    final prevEnd = DateTime(futureEnd.year - 1, futureEnd.month, futureEnd.day);

    try {
      final uri = Uri.parse(_archiveUrl).replace(
        queryParameters: {
          'latitude': location.latitude.toStringAsFixed(4),
          'longitude': location.longitude.toStringAsFixed(4),
          'start_date': BgDateFormatter.apiDate(prevStart),
          'end_date': BgDateFormatter.apiDate(prevEnd),
          'timezone': 'auto',
          'daily':
              'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,rain_sum,snowfall_sum,precipitation_hours',
        },
      );

      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        return directDaily;
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final dailyMap = data['daily'] as Map<String, dynamic>?;
      if (dailyMap == null) {
        return directDaily;
      }

      final times = (dailyMap['time'] as List?) ?? const [];
      final maxTemps = (dailyMap['temperature_2m_max'] as List?) ?? const [];
      final minTemps = (dailyMap['temperature_2m_min'] as List?) ?? const [];
      final codes = (dailyMap['weather_code'] as List?) ?? const [];
      final rainSums = (dailyMap['rain_sum'] as List?) ?? const [];
      final snowSums = (dailyMap['snowfall_sum'] as List?) ?? const [];
      final precipHours = (dailyMap['precipitation_hours'] as List?) ?? const [];

      final extended = List<DailyForecastItem>.from(directDaily);
      for (int i = 0; i < times.length && extended.length < 30; i++) {
        final targetDate = futureStart.add(Duration(days: i));
        final maxT = _numAt(maxTemps, i, fallback: directDaily.last.maxTemp);
        final minT = _numAt(minTemps, i, fallback: directDaily.last.minTemp);
        final code = _intAt(codes, i, fallback: 2);
        final rainSum = _numAt(rainSums, i);
        final snowSum = _numAt(snowSums, i);
        final hours = _numAt(precipHours, i);

        final totalPrecipProb = _estimatePrecipProb(
          rainSum: rainSum,
          snowSum: snowSum,
          precipHours: hours,
          code: code,
        );

        int rainProb = 0;
        int snowProb = 0;
        if (snowSum > 0 && rainSum > 0) {
          snowProb = (totalPrecipProb * (snowSum / (snowSum + rainSum))).round().clamp(10, 95);
          rainProb = (totalPrecipProb * (rainSum / (snowSum + rainSum))).round().clamp(10, 95);
        } else if (snowSum > 0 || _isSnowCode(code)) {
          snowProb = totalPrecipProb;
          rainProb = maxT > 1.5 ? (totalPrecipProb * 0.2).round() : 0;
        } else if (rainSum > 0 || _isRainCode(code)) {
          rainProb = totalPrecipProb;
          snowProb = minT < 0.0 ? (totalPrecipProb * 0.2).round() : 0;
        } else {
          // Very light chance even on clear historical days for realism.
          final avgT = (maxT + minT) / 2.0;
          if (avgT <= 0.5) {
            snowProb = totalPrecipProb;
          } else {
            rainProb = totalPrecipProb;
          }
        }

        extended.add(
          DailyForecastItem(
            date: targetDate,
            maxTemp: maxT,
            minTemp: minT,
            precipitationProbability: totalPrecipProb,
            rainProbability: rainProb.clamp(0, 100),
            snowProbability: snowProb.clamp(0, 100),
            weatherCode: code,
            iconCode: buildIconCode(code, true),
            description: describeWmoCode(code, true),
            isEstimate: true,
          ),
        );
      }

      return extended;
    } catch (_) {
      return directDaily;
    }
  }

  int _estimatePrecipProb({
    required double rainSum,
    required double snowSum,
    required double precipHours,
    required int code,
  }) {
    final totalSum = rainSum + snowSum;
    if (totalSum <= 0 && precipHours <= 0 && !_isRainCode(code) && !_isSnowCode(code)) {
      return code >= 3 ? 15 : 5;
    }
    final byHours = (precipHours / 12.0 * 80.0).round();
    final byAmount = (totalSum * 10.0).round();
    return math.max(25, math.max(byHours, byAmount)).clamp(0, 95);
  }

  int _resolveCurrentPrecipProbability({
    required DateTime currentTime,
    required List<HourlyForecastItem> hourly,
    required DailyForecastItem? todayDaily,
    required double fallbackPrecipitation,
  }) {
    final currentFloor = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      currentTime.hour,
    );
    for (final h in hourly) {
      if (h.time == currentFloor) {
        return h.precipitationProbability;
      }
    }
    if (fallbackPrecipitation > 0) return 85;
    return todayDaily?.precipitationProbability ?? 0;
  }

  DateTime _parseLocalIso(String value) {
    if (value.isEmpty) return DateTime.now();
    // Example: "2026-12-31T18:00"
    final parts = value.split('T');
    final dateParts = parts[0].split('-');
    final timeParts = parts.length > 1 ? parts[1].split(':') : const ['0', '0'];
    return DateTime(
      int.parse(dateParts[0]),
      int.parse(dateParts[1]),
      int.parse(dateParts[2]),
      int.parse(timeParts[0]),
      timeParts.length > 1 ? int.parse(timeParts[1]) : 0,
    );
  }

  DateTime _parseDateOnly(String value) {
    final parts = value.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  double _numAt(List list, int index, {double fallback = 0.0}) {
    if (index >= list.length || list[index] == null) return fallback;
    return (list[index] as num).toDouble();
  }

  int _intAt(List list, int index, {int fallback = 0}) {
    if (index >= list.length || list[index] == null) return fallback;
    return (list[index] as num).round();
  }

  static bool _isRainCode(int code) {
    return (code >= 51 && code <= 67) ||
        (code >= 80 && code <= 82) ||
        (code >= 95 && code <= 99);
  }

  static bool _isSnowCode(int code) {
    return (code >= 71 && code <= 77) || code == 85 || code == 86;
  }

  /// Encodes WMO weather code as 2-digit prefix + 'd'/'n' for WeatherIcon.
  static String buildIconCode(int wmoCode, bool isDay) {
    final clamped = wmoCode.clamp(0, 99).toString().padLeft(2, '0');
    return '$clamped${isDay ? 'd' : 'n'}';
  }

  /// Human-readable Bulgarian weather description for every WMO code.
  static String describeWmoCode(int code, bool isDay) {
    switch (code) {
      case 0:
        return isDay ? 'Ясно и слънчево' : 'Ясна нощ';
      case 1:
        return isDay ? 'Предимно ясно' : 'Предимно ясна нощ';
      case 2:
        return 'Променлива облачност';
      case 3:
        return 'Плътно облачно';
      case 45:
        return 'Мъгла';
      case 48:
        return 'Мъгла със скреж';
      case 51:
        return 'Лек ръмеж';
      case 53:
        return 'Умерен ръмеж';
      case 55:
        return 'Силен ръмеж';
      case 56:
      case 57:
        return 'Леден ръмеж';
      case 61:
        return 'Слаб дъжд';
      case 63:
        return 'Умерен дъжд';
      case 65:
        return 'Силен дъжд';
      case 66:
      case 67:
        return 'Леден дъжд';
      case 71:
        return 'Слаб снеговалеж';
      case 73:
        return 'Умерен снеговалеж';
      case 75:
        return 'Силен снеговалеж';
      case 77:
        return 'Снежни зърна';
      case 80:
        return 'Слаб преваляващ дъжд';
      case 81:
        return 'Умерен преваляващ дъжд';
      case 82:
        return 'Проливен дъжд';
      case 85:
        return 'Слаб снеговалеж на пресекулки';
      case 86:
        return 'Силен снеговалеж на пресекулки';
      case 95:
        return 'Гръмотевична буря';
      case 96:
      case 99:
        return 'Буря с градушка';
      default:
        return isDay ? 'Променливо време' : 'Ясна нощ';
    }
  }
}
