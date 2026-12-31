import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/weather_models.dart';
import '../providers/weather_provider.dart';
import '../utils/bg_date_formatter.dart';
import '../widgets/weather_icon.dart';

class DailyTab extends StatelessWidget {
  const DailyTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final location = provider.selectedLocation;
    final theme = Theme.of(context);

    if (location == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: () => provider.setTabIndex(0),
          icon: const Icon(Icons.location_on_rounded),
          label: const Text('Избери местоположение'),
        ),
      );
    }

    final weather = provider.weatherFor(location.id);
    final isLoading = provider.isLoadingFor(location.id);
    final error = provider.errorFor(location.id);

    if (weather == null && isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (weather == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error ?? 'Няма 30-дневни данни за ${location.displayName}.',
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
    final days = weather.daily;

    return RefreshIndicator(
      onRefresh: () => provider.fetchWeather(location.id),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final crossAxisCount = constraints.maxWidth >= 680 ? 3 : 2;
          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  location.displayName,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${days.length}-дневна прогноза',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (weather.hasEstimateDays) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondary
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 17,
                                color: theme.colorScheme.secondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Дни 1–16: директна прогноза • Дни 17–30: оценка по исторически данни (Open-Meteo API).',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: crossAxisCount == 3 ? 0.88 : 0.84,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final day = days[index];
                      return _DailyForecastTile(
                        day: day,
                        dayLabel: BgDateFormatter.dayLabel(day.date, locationNow),
                      );
                    },
                    childCount: days.length,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DailyForecastTile extends StatelessWidget {
  final DailyForecastItem day;
  final String dayLabel;

  const _DailyForecastTile({
    required this.day,
    required this.dayLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final avgTemp = (day.maxTemp + day.minTemp) / 2.0;
    final isToday = dayLabel == 'Днес';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isToday
              ? theme.colorScheme.primary.withValues(alpha: 0.65)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.blueGrey.withValues(alpha: 0.12)),
          width: isToday ? 1.6 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Day name + numeric dd.MM.yyyy
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        dayLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15,
                          color: isToday
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (day.isEstimate) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.history_rounded,
                        size: 13,
                        color: theme.colorScheme.secondary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  BgDateFormatter.dayMonthYear(day.date),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),

            // Weather icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary
                    .withValues(alpha: isDark ? 0.14 : 0.07),
                borderRadius: BorderRadius.circular(18),
              ),
              alignment: Alignment.center,
              child: WeatherIcon(
                iconCode: day.iconCode,
                size: 36,
                temperature: avgTemp,
                precipitationProbability: day.precipitationProbability,
              ),
            ),

            // Max (left) & Min (right) average temperatures
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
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
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 13.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Bottom: rain probability & snow probability separately
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: isDark ? 0.35 : 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.water_drop_rounded,
                        size: 13,
                        color: Colors.blue.shade600,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${day.rainProbability}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.blue.shade700,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.ac_unit_rounded,
                        size: 13,
                        color: Colors.lightBlue.shade400,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${day.snowProbability}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.lightBlue.shade400,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
