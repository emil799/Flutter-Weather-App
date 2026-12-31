import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/weather_models.dart';
import '../providers/weather_provider.dart';
import '../utils/bg_date_formatter.dart';
import '../widgets/weather_icon.dart';

class HourlyTab extends StatelessWidget {
  const HourlyTab({super.key});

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
                error ?? 'Няма почасови данни за ${location.displayName}.',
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
    final next72Hours = weather.upcomingHours(72, provider.nowUtc);

    return RefreshIndicator(
      onRefresh: () => provider.fetchWeather(location.id),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: next72Hours.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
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
                    'Следващите ${next72Hours.length} часа',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }

          final item = next72Hours[index - 1];
          final dayText = BgDateFormatter.dayLabel(item.time, locationNow);
          final dateText = BgDateFormatter.dayMonth(item.time);
          final hourText = BgDateFormatter.hourMinute(item.time);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _HourlyDetailCard(
              dayLabel: dayText,
              dateText: dateText,
              hourText: hourText,
              item: item,
              isNow: index == 1,
            ),
          );
        },
      ),
    );
  }
}

class _HourlyDetailCard extends StatelessWidget {
  final String dayLabel;
  final String dateText;
  final String hourText;
  final HourlyForecastItem item;
  final bool isNow;

  const _HourlyDetailCard({
    required this.dayLabel,
    required this.dateText,
    required this.hourText,
    required this.item,
    required this.isNow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final precipLabel = item.isSnow ? 'Сняг' : 'Дъжд';
    final precipIcon =
        item.isSnow ? Icons.ac_unit_rounded : Icons.water_drop_rounded;
    final precipColor =
        item.isSnow ? Colors.lightBlue.shade300 : Colors.blue.shade600;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isNow
              ? theme.colorScheme.primary.withValues(alpha: 0.6)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.blueGrey.withValues(alpha: 0.12)),
          width: isNow ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            // Top row: Day + dd.MM (left), hour (right corner)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      dayLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: dayLabel == 'Днес'
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      dateText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isNow
                        ? theme.colorScheme.primary
                        : theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    hourText,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: isNow
                          ? Colors.white
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary
                        .withValues(alpha: isDark ? 0.15 : 0.08),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: WeatherIcon(
                    iconCode: item.iconCode,
                    size: 32,
                    temperature: item.temperature,
                    precipitationProbability: item.precipitationProbability,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.temperature.round()}°C',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 22,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Реално се чувства като ${item.apparentTemperature.round()}°C',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Precipitation probability pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: precipColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(precipIcon, size: 18, color: precipColor),
                      const SizedBox(height: 2),
                      Text(
                        '${item.precipitationProbability}%',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: precipColor,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        precipLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: precipColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
