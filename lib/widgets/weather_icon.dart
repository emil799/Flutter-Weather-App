import 'package:flutter/material.dart';
import '../providers/weather_provider.dart';

class WeatherIcon extends StatelessWidget {
  final String iconCode;
  final double size;
  final Color? color;
  final double? temperature;
  final int? precipitationProbability;

  const WeatherIcon({
    super.key,
    required this.iconCode,
    this.size = 24,
    this.color,
    this.temperature,
    this.precipitationProbability,
  });

  @override
  Widget build(BuildContext context) {
    final isDay = !iconCode.endsWith('n');

    // Safely extract numeric weatherCode from iconCode prefix
    final prefix = iconCode.length >= 2 ? iconCode.substring(0, 2) : iconCode;
    final weatherCode = int.tryParse(prefix) ?? 0;

    // Smart icon when both temperature and precipitation probability are provided
    final IconData iconData;
    if (temperature != null && precipitationProbability != null) {
      iconData = WeatherProvider.getSmartWeatherIcon(
        weatherCode: weatherCode,
        temperature: temperature!,
        precipitationProbability: precipitationProbability!,
        isDay: isDay,
      );
    } else {
      iconData = WeatherProvider.getWeatherIcon(iconCode);
    }

    final Color iconColor = color ??
        _getDefaultColor(
          iconData,
          temperature,
          precipitationProbability,
          weatherCode,
        );

    return Icon(iconData, size: size, color: iconColor);
  }

  Color _getDefaultColor(
    IconData iconData,
    double? temperature,
    int? precipitationProbability,
    int weatherCode,
  ) {
    // За дъждовни икони - различни нюанси на синьо според вероятността
    if (iconData == Icons.grain ||
        iconData == Icons.thunderstorm ||
        iconData == Icons.water_drop) {
      if (precipitationProbability != null) {
        if (precipitationProbability > 80) {
          return Colors.blue[900]!; // Много тъмно синьо за много висока вероятност
        }
        if (precipitationProbability > 60) {
          return Colors.blue[700]!; // Тъмно синьо за висока вероятност
        }
        if (precipitationProbability > 40) {
          return Colors.blue; // Синьо за средна вероятност
        }
      }
      return Colors.blue[300]!; // Светло синьо за ниска вероятност
    }

    // Светло синьо за смесен сняг/дъжд
    if (iconData == Icons.cloudy_snowing) {
      return Colors.lightBlue;
    }

    // За снежни икони - светло синьо
    if (iconData == Icons.ac_unit) {
      return Colors.lightBlue.shade300;
    }

    // За слънчеви икони - жълто/оранжево според температурата
    if (iconData == Icons.wb_sunny) {
      if (temperature != null) {
        if (temperature > 30) return Colors.orange.shade800; // Много горещо
        if (temperature > 25) return Colors.orange; // Горещо
        if (temperature > 20) return Colors.amber; // Топло
      }
      return Colors.amber.shade600; // Умерено
    }

    // За нощни икони - тъмно синьо/виолетово
    if (iconData == Icons.nights_stay) {
      return Colors.indigo.shade400;
    }

    // За облачни икони - сиво, с вариации според вероятността за дъжд
    if (iconData == Icons.cloud ||
        iconData == Icons.wb_cloudy ||
        iconData == Icons.cloud_queue) {
      if (precipitationProbability != null) {
        if (precipitationProbability > 70) {
          return Colors.grey[800]!; // Много тъмно сиво за висока вероятност
        }
        if (precipitationProbability > 40) {
          return Colors.grey[600]!; // Тъмно сиво за средна вероятност
        }
      }
      return Colors.grey[500]!; // Средно сиво за ниска вероятност
    }

    // За буря - жълто/оранжево
    if (iconData == Icons.flash_on) {
      return Colors.amber.shade700;
    }

    // За мъгла - светло сиво
    if (iconData == Icons.blur_on) {
      return Colors.grey[400]!;
    }

    return Colors.grey;
  }
}
