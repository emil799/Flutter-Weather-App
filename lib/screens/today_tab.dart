import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/weather_models.dart';
import '../providers/weather_provider.dart';
import '../utils/bg_date_formatter.dart';
import '../widgets/weather_icon.dart';

class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final location = provider.selectedLocation;
    final theme = Theme.of(context);

    if (location == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.location_searching_rounded,
                size: 64,
                color: theme.colorScheme.primary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                'Изберете или добавете местоположение',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => provider.setTabIndex(0),
                icon: const Icon(Icons.location_on_rounded),
                label: const Text('Към Местоположения'),
              ),
            ],
          ),
        ),
      );
    }

    final weather = provider.weatherFor(location.id);
    final isLoading = provider.isLoadingFor(location.id);
    final error = provider.errorFor(location.id);

    if (weather == null && isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Зареждане на прогнозата...'),
          ],
        ),
      );
    }

    if (weather == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 56,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                error ?? 'Няма налични данни за ${location.displayName}.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => provider.fetchWeather(location.id),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Опитай отново'),
              ),
            ],
          ),
        ),
      );
    }

    final locationNow = weather.locationNow(provider.nowUtc);
    final next24Hours = weather.upcomingHours(24, provider.nowUtc);
    final next7Days = weather.daily.take(7).toList();
    final current = weather.current;

    return RefreshIndicator(
      onRefresh: () => provider.fetchWeather(location.id),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Top hero weather card
          _TodayHeroCard(
            cityName: location.displayName,
            subtitle: location.subtitle,
            dateText: BgDateFormatter.fullDate(locationNow),
            current: current,
          ),
          const SizedBox(height: 22),

          // Next 24 hours header + link to 72 hours tab
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Следващите 24 часа',
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 17),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: () => provider.setTabIndex(2),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                iconAlignment: IconAlignment.end,
                label: const Text('виж всички 72 часа'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Horizontal 24-hour tiles
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: next24Hours.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = next24Hours[index];
                final dayText = BgDateFormatter.dayLabel(item.time, locationNow);
                return _HourlyMiniTile(
                  dayLabel: dayText,
                  hourLabel: BgDateFormatter.hourMinute(item.time),
                  item: item,
                  isCurrent: index == 0,
                );
              },
            ),
          ),

          const SizedBox(height: 26),

          // 7-day forecast section
          Text(
            '7-дневна прогноза',
            style: theme.textTheme.titleMedium?.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 10),

          ...next7Days.map((day) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SevenDayTile(
                day: day,
                dayLabel: BgDateFormatter.dayLabel(day.date, locationNow),
              ),
            );
          }),

          const SizedBox(height: 6),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: () => provider.setTabIndex(3),
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: const Text(
                'Вижте всичките 30 дни',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayHeroCard extends StatelessWidget {
  final String cityName;
  final String subtitle;
  final String dateText;
  final CurrentWeather current;

  const _TodayHeroCard({
    required this.cityName,
    required this.subtitle,
    required this.dateText,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final gradientColors = current.isDay
        ? (isDark
            ? [const Color(0xFF1A3A6A), const Color(0xFF0E203E)]
            : [const Color(0xFF1E88E5), const Color(0xFF1565C0)])
        : [const Color(0xFF1B234A), const Color(0xFF0E132B)];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: gradientColors.last.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  cityName,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontSize: 25,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 2),
              child: Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            dateText,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.92),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.92),
                  borderRadius: BorderRadius.circular(24),
                ),
                alignment: Alignment.center,
                child: WeatherIcon(
                  iconCode: current.iconCode,
                  size: 54,
                  temperature: current.temperature,
                  precipitationProbability: current.precipitationProbability,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${current.temperature.round()}°C',
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: Colors.white,
                        fontSize: 52,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      current.description,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroStatChip(
                icon: Icons.thermostat_rounded,
                label: 'Реално се чувства',
                value: '${current.apparentTemperature.round()}°C',
              ),
              _HeroStatChip(
                icon: Icons.water_drop_rounded,
                label: 'Вероятност за дъжд',
                value: '${current.precipitationProbability}%',
              ),
              _HeroStatChip(
                icon: Icons.air_rounded,
                label: 'Вятър',
                value: '${current.windSpeed.round()} km/h',
              ),
              _HeroStatChip(
                icon: Icons.opacity_rounded,
                label: 'Влажност',
                value: '${current.humidity}%',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HeroStatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyMiniTile extends StatelessWidget {
  final String dayLabel;
  final String hourLabel;
  final HourlyForecastItem item;
  final bool isCurrent;

  const _HourlyMiniTile({
    required this.dayLabel,
    required this.hourLabel,
    required this.item,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final precipIcon = item.isSnow ? Icons.ac_unit_rounded : Icons.water_drop_rounded;
    final precipColor =
        item.isSnow ? Colors.lightBlue.shade300 : Colors.blue.shade600;

    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isCurrent
            ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.24 : 0.12)
            : theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCurrent
              ? theme.colorScheme.primary.withValues(alpha: 0.55)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.blueGrey.withValues(alpha: 0.12)),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              Text(
                dayLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isCurrent
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                hourLabel,
                style: theme.textTheme.labelLarge?.copyWith(fontSize: 13.5),
              ),
            ],
          ),
          WeatherIcon(
            iconCode: item.iconCode,
            size: 32,
            temperature: item.temperature,
            precipitationProbability: item.precipitationProbability,
          ),
          Column(
            children: [
              Text(
                '${item.temperature.round()}°C',
                style: theme.textTheme.titleMedium?.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(precipIcon, size: 13, color: precipColor),
                  const SizedBox(width: 2),
                  Text(
                    '${item.precipitationProbability}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: precipColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SevenDayTile extends StatelessWidget {
  final DailyForecastItem day;
  final String dayLabel;

  const _SevenDayTile({
    required this.day,
    required this.dayLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final avgTemp = (day.maxTemp + day.minTemp) / 2.0;
    final isSnowDay = day.snowProbability > day.rainProbability;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            // Top row: Day name (left) and numeric dd.MM (right)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dayLabel,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: dayLabel == 'Днес'
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  BgDateFormatter.dayMonth(day.date),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary
                        .withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: WeatherIcon(
                    iconCode: day.iconCode,
                    size: 30,
                    temperature: avgTemp,
                    precipitationProbability: day.precipitationProbability,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        day.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            isSnowDay
                                ? Icons.ac_unit_rounded
                                : Icons.water_drop_rounded,
                            size: 14,
                            color: isSnowDay
                                ? Colors.lightBlue.shade300
                                : Colors.blue.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Валежи: ${day.precipitationProbability}%',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_upward_rounded,
                          size: 14,
                          color: Colors.orange.shade700,
                        ),
                        Text(
                          '${day.maxTemp.round()}°C',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_downward_rounded,
                          size: 14,
                          color: Colors.lightBlue.shade600,
                        ),
                        Text(
                          '${day.minTemp.round()}°C',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
