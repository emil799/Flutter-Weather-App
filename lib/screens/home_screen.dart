import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../providers/weather_provider.dart';
import 'daily_tab.dart';
import 'hourly_tab.dart';
import 'locations_tab.dart';
import 'today_tab.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const List<String> _tabTitles = [
    'Местоположения',
    'Днес',
    'Почасово',
    'За деня',
  ];

  @override
  Widget build(BuildContext context) {
    final weatherProvider = context.watch<WeatherProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final tabIndex = weatherProvider.currentTabIndex;
    final selectedCity = weatherProvider.selectedLocation?.displayName;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_tabTitles[tabIndex]),
            if (tabIndex != 0 && selectedCity != null)
              Text(
                selectedCity,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Обнови данните',
            onPressed: weatherProvider.refreshAllLocations,
            icon: const Icon(Icons.refresh_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Меню',
            icon: const Icon(Icons.more_vert_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) {
              if (value == 'dark_mode') {
                themeProvider.toggleDarkMode();
              } else if (value == 'refresh') {
                weatherProvider.refreshAllLocations();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'dark_mode',
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Icon(
                      themeProvider.isDarkMode
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Тъмен режим',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      themeProvider.isDarkMode
                          ? Icons.toggle_on_rounded
                          : Icons.toggle_off_outlined,
                      size: 28,
                      color: themeProvider.isDarkMode
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'refresh',
                child: Row(
                  children: [
                    Icon(Icons.sync_rounded, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Обнови данните',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: tabIndex,
        children: const [
          LocationsTab(),
          TodayTab(),
          HourlyTab(),
          DailyTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tabIndex,
        onDestinationSelected: weatherProvider.setTabIndex,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on_rounded),
            label: 'Локации',
          ),
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: 'Днес',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'Почасово',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'За деня',
          ),
        ],
      ),
    );
  }
}
