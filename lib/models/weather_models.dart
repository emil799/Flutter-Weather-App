class CurrentWeather {
  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final int precipitationProbability;
  final int humidity;
  final double windSpeed;
  final int cloudCover;
  final int weatherCode;
  final bool isDay;
  final String iconCode;
  final String description;
  final double todayMaxTemp;
  final double todayMinTemp;

  const CurrentWeather({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.precipitationProbability,
    required this.humidity,
    required this.windSpeed,
    required this.cloudCover,
    required this.weatherCode,
    required this.isDay,
    required this.iconCode,
    required this.description,
    required this.todayMaxTemp,
    required this.todayMinTemp,
  });
}

class HourlyForecastItem {
  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final int precipitationProbability;
  final double rainAmount;
  final double snowfallAmount;
  final int weatherCode;
  final bool isDay;
  final String iconCode;
  final String description;

  const HourlyForecastItem({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.precipitationProbability,
    required this.rainAmount,
    required this.snowfallAmount,
    required this.weatherCode,
    required this.isDay,
    required this.iconCode,
    required this.description,
  });

  bool get isSnow {
    if (snowfallAmount > 0) return true;
    if (weatherCode == 71 ||
        weatherCode == 73 ||
        weatherCode == 75 ||
        weatherCode == 77 ||
        weatherCode == 85 ||
        weatherCode == 86) {
      return true;
    }
    return precipitationProbability > 15 && temperature <= 0.5;
  }
}

class DailyForecastItem {
  final DateTime date;
  final double maxTemp;
  final double minTemp;
  final int precipitationProbability;
  final int rainProbability;
  final int snowProbability;
  final int weatherCode;
  final String iconCode;
  final String description;
  final bool isEstimate;

  const DailyForecastItem({
    required this.date,
    required this.maxTemp,
    required this.minTemp,
    required this.precipitationProbability,
    required this.rainProbability,
    required this.snowProbability,
    required this.weatherCode,
    required this.iconCode,
    required this.description,
    this.isEstimate = false,
  });
}

class WeatherData {
  final String locationId;
  final DateTime fetchedAt;
  final int utcOffsetSeconds;
  final String timezone;
  final CurrentWeather current;
  final List<HourlyForecastItem> hourly;
  final List<DailyForecastItem> daily;

  const WeatherData({
    required this.locationId,
    required this.fetchedAt,
    required this.utcOffsetSeconds,
    required this.timezone,
    required this.current,
    required this.hourly,
    required this.daily,
  });

  /// Returns the current local wall-clock time at this location as a naive DateTime
  /// so it can be compared directly against Open-Meteo local timestamps.
  DateTime locationNow(DateTime deviceUtcNow) {
    final shifted = deviceUtcNow.add(Duration(seconds: utcOffsetSeconds));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
    );
  }

  /// Dynamically returns up to [count] hourly items starting from the current
  /// hour at the location (skipping past hours as time progresses).
  List<HourlyForecastItem> upcomingHours(int count, DateTime deviceUtcNow) {
    final nowLocal = locationNow(deviceUtcNow);
    final currentHourFloor = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      nowLocal.hour,
    );

    final filtered = hourly
        .where((item) => !item.time.isBefore(currentHourFloor))
        .take(count)
        .toList();

    if (filtered.isEmpty && hourly.isNotEmpty) {
      return hourly.take(count).toList();
    }
    return filtered;
  }

  bool get hasEstimateDays => daily.any((d) => d.isEstimate);
}
