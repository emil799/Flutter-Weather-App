import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/location_model.dart';
import '../providers/weather_provider.dart';
import '../widgets/location_search_sheet.dart';
import '../widgets/weather_icon.dart';

class LocationsTab extends StatelessWidget {
  const LocationsTab({super.key});

  Future<void> _handleAddLocation(BuildContext context) async {
    final provider = context.read<WeatherProvider>();
    final picked = await LocationSearchSheet.show(
      context,
      geocodingService: provider.geocodingService,
      title: 'Добави местоположение',
    );
    if (picked == null || !context.mounted) return;

    final added = await provider.addLocation(picked);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? 'Добавено: ${picked.name}'
              : '„${picked.name}“ вече е в списъка.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleEditLocation(
    BuildContext context,
    WeatherLocation location,
  ) async {
    final provider = context.read<WeatherProvider>();
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'Редактирай „${location.displayName}“',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.edit_rounded),
                title: const Text('Промени името (етикет)'),
                subtitle: const Text('Запази координатите и персонализирай заглавието'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(sheetContext).pop('rename'),
              ),
              ListTile(
                leading: const Icon(Icons.search_rounded),
                title: const Text('Смени града чрез търсене'),
                subtitle: const Text('Търси ново местоположение през Geocoding API'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(sheetContext).pop('replace'),
              ),
            ],
          ),
        ),
      ),
    );

    if (action == null || !context.mounted) return;

    if (action == 'rename') {
      final controller = TextEditingController(text: location.displayName);
      final newName = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Редактирай местоположение'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Име на местоположението',
              hintText: 'напр. Вкъщи, Работа, София...',
            ),
            onSubmitted: (val) => Navigator.of(dialogContext).pop(val.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Отказ'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Запази'),
            ),
          ],
        ),
      );

      if (newName == null || !context.mounted) return;
      final updated = newName.isEmpty || newName == location.name
          ? location.copyWith(clearCustomLabel: true)
          : location.copyWith(customLabel: newName);
      await provider.updateLocation(
        location.id,
        updated,
        coordinatesChanged: false,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Обновено: ${updated.displayName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (action == 'replace') {
      final replacement = await LocationSearchSheet.show(
        context,
        geocodingService: provider.geocodingService,
        title: 'Смени „${location.displayName}“',
        initialQuery: location.name,
      );
      if (replacement == null || !context.mounted) return;

      await provider.updateLocation(
        location.id,
        replacement,
        coordinatesChanged: true,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Сменено на: ${replacement.displayName}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleDeleteLocation(
    BuildContext context,
    WeatherLocation location,
  ) async {
    final provider = context.read<WeatherProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Изтрий местоположение'),
        content: Text(
          'Сигурни ли сте, че искате да изтриете „${location.displayName}“?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отказ'),
          ),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Изтрий'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    await provider.deleteLocation(location.id);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Изтрито: ${location.displayName}'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Отмени',
          onPressed: () => provider.restoreLocation(location),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final locations = provider.locations;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: provider.refreshAllLocations,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (locations.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  Icon(
                    Icons.add_location_alt_outlined,
                    size: 64,
                    color: theme.colorScheme.primary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Все още няма добавени местоположения',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Натиснете плочката по-долу, за да потърсите град на български или английски.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ...locations.map((loc) {
            final weather = provider.weatherFor(loc.id);
            final isLoading = provider.isLoadingFor(loc.id);
            final error = provider.errorFor(loc.id);
            final isSelected = provider.selectedLocation?.id == loc.id;

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _LocationCard(
                location: loc,
                isSelected: isSelected,
                isLoading: isLoading,
                error: error,
                currentTemp: weather?.current.temperature,
                maxTemp: weather?.current.todayMaxTemp,
                minTemp: weather?.current.todayMinTemp,
                iconCode: weather?.current.iconCode,
                precipProbability: weather?.current.precipitationProbability,
                description: weather?.current.description,
                onTap: () => provider.selectLocation(
                  loc.id,
                  openTodayTab: true,
                ),
                onEdit: () => _handleEditLocation(context, loc),
                onDelete: () => _handleDeleteLocation(context, loc),
                onRetry: () => provider.fetchWeather(loc.id),
              ),
            );
          }),
          _AddLocationTile(
            onTap: () => _handleAddLocation(context),
          ),
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  final WeatherLocation location;
  final bool isSelected;
  final bool isLoading;
  final String? error;
  final double? currentTemp;
  final double? maxTemp;
  final double? minTemp;
  final String? iconCode;
  final int? precipProbability;
  final String? description;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onRetry;

  const _LocationCard({
    required this.location,
    required this.isSelected,
    required this.isLoading,
    required this.error,
    required this.currentTemp,
    required this.maxTemp,
    required this.minTemp,
    required this.iconCode,
    required this.precipProbability,
    required this.description,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.65)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.blueGrey.withValues(alpha: 0.14)),
          width: isSelected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Icon badge
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: isLoading && iconCode == null
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : iconCode != null
                            ? WeatherIcon(
                                iconCode: iconCode!,
                                size: 34,
                                temperature: currentTemp,
                                precipitationProbability: precipProbability,
                              )
                            : Icon(
                                Icons.cloud_off_rounded,
                                size: 28,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                  ),
                  const SizedBox(width: 14),
                  // Name + subtitle + description
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                location.displayName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 18,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isSelected) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Избран',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (location.subtitle.isNotEmpty)
                          Text(
                            location.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (description != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              description!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Current temperature + high/low
                  if (currentTemp != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${currentTemp!.round()}°C',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 28,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (maxTemp != null && minTemp != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.arrow_upward_rounded,
                                size: 13,
                                color: Colors.orange.shade700,
                              ),
                              Text(
                                '${maxTemp!.round()}°',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_downward_rounded,
                                size: 13,
                                color: Colors.lightBlue.shade600,
                              ),
                              Text(
                                '${minTemp!.round()}°',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                      ],
                    )
                  else if (error != null)
                    IconButton(
                      tooltip: 'Опитай отново',
                      onPressed: onRetry,
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              if (currentTemp != null && maxTemp != null && minTemp != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Най-голяма: ${maxTemp!.round()}°C  •  Най-малка: ${minTemp!.round()}°C',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (error != null && currentTemp == null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton.icon(
                    onPressed: onEdit,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                    label: const Text('Редактирай местоположение'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Изтрий местоположение'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddLocationTile extends StatelessWidget {
  final VoidCallback onTap;

  const _AddLocationTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: theme.colorScheme.primary.withValues(alpha: isDark ? 0.14 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: theme.colorScheme.primary.withValues(alpha: 0.4),
          width: 1.4,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.add_location_alt_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Добави местоположение',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Търсене на град в държава (BG / EN)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
