import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_weather_app/models/location_model.dart';
import 'package:flutter_weather_app/models/weather_models.dart';
import 'package:flutter_weather_app/providers/theme_provider.dart';
import 'package:flutter_weather_app/providers/weather_provider.dart';
import 'package:flutter_weather_app/screens/home_screen.dart';
import 'package:flutter_weather_app/services/weather_service.dart';
import 'package:flutter_weather_app/utils/bg_date_formatter.dart';
import 'package:flutter_weather_app/widgets/weather_icon.dart';

class _FakeWeatherService extends WeatherService {
  @override
  Future<WeatherData> fetchWeatherForLocation(WeatherLocation location) async {
    final now = DateTime.now();
    final baseHour = DateTime(now.year, now.month, now.day, now.hour);
    final hourly = List.generate(80, (i) {
      final t = baseHour.add(Duration(hours: i));
      return HourlyForecastItem(
        time: t,
        temperature: 12.0 + (i % 6),
        apparentTemperature: 10.5 + (i % 6),
        precipitationProbability: i % 2 == 0 ? 65 : 20,
        rainAmount: i % 2 == 0 ? 1.2 : 0.0,
        snowfallAmount: 0.0,
        weatherCode: i % 2 == 0 ? 61 : 0,
        isDay: t.hour >= 6 && t.hour < 20,
        iconCode: i % 2 == 0 ? '61d' : '00n',
        description: i % 2 == 0 ? 'Слаб дъжд' : 'Ясно',
      );
    });

    final daily = List.generate(30, (i) {
      final d = DateTime(now.year, now.month, now.day + i);
      return DailyForecastItem(
        date: d,
        maxTemp: 18.0 - (i % 5),
        minTemp: 6.0 - (i % 4),
        precipitationProbability: 35,
        rainProbability: 30,
        snowProbability: i % 3 == 0 ? 15 : 0,
        weatherCode: 2,
        iconCode: '02d',
        description: 'Променлива облачност',
        isEstimate: i >= 16,
      );
    });

    return WeatherData(
      locationId: location.id,
      fetchedAt: DateTime.now().toUtc(),
      utcOffsetSeconds: 0,
      timezone: 'UTC',
      current: CurrentWeather(
        time: baseHour,
        temperature: 15.0,
        apparentTemperature: 13.5,
        precipitationProbability: 40,
        humidity: 62,
        windSpeed: 12.0,
        cloudCover: 35,
        weatherCode: 2,
        isDay: true,
        iconCode: '02d',
        description: 'Променлива облачност',
        todayMaxTemp: 18.0,
        todayMinTemp: 6.0,
      ),
      hourly: hourly,
      daily: daily,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('BgDateFormatter formats Bulgarian dates accurately', () {
    final date = DateTime(2026, 12, 31, 18, 5);
    expect(BgDateFormatter.fullDate(date), 'Четвъртък, 31 декември');
    expect(BgDateFormatter.dayMonth(date), '31.12');
    expect(BgDateFormatter.dayMonthYear(date), '31.12.2026');
    expect(BgDateFormatter.hourMinute(date), '18:05');
    expect(BgDateFormatter.dayLabel(date, date), 'Днес');
  });

  testWidgets('WeatherIcon uses expected smart colors', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WeatherIcon(
                iconCode: '65d',
                temperature: 15,
                precipitationProbability: 90,
              ),
              WeatherIcon(
                iconCode: '00d',
                temperature: 33,
                precipitationProbability: 0,
              ),
              WeatherIcon(
                iconCode: '71d',
                temperature: -3,
                precipitationProbability: 50,
              ),
              WeatherIcon(
                iconCode: '00n',
                temperature: 8,
                precipitationProbability: 0,
              ),
            ],
          ),
        ),
      ),
    );

    final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
    expect(icons[0].icon, Icons.grain);
    expect(icons[0].color, Colors.blue[900]);
    expect(icons[1].icon, Icons.wb_sunny);
    expect(icons[1].color, Colors.orange.shade800);
    expect(icons[2].icon, Icons.ac_unit);
    expect(icons[2].color, Colors.lightBlue.shade300);
    expect(icons[3].icon, Icons.nights_stay);
    expect(icons[3].color, Colors.indigo.shade400);
  });

  testWidgets('HomeScreen displays 4 tabs and navigates via links', (tester) async {
    final weatherProvider = WeatherProvider(
      weatherService: _FakeWeatherService(),
      autoInit: false,
    );
    await weatherProvider.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<WeatherProvider>(
            create: (_) => weatherProvider,
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tab 1 shows locations and Add Location tile
    expect(find.text('София'), findsOneWidget);
    expect(find.text('Редактирай местоположение'), findsWidgets);
    expect(find.text('Изтрий местоположение'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Добави местоположение'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Добави местоположение'), findsOneWidget);

    // Scroll back up to tap София -> opens Tab 2 (Днес)
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('София'));
    await tester.pumpAndSettle();
    expect(find.text('Следващите 24 часа'), findsOneWidget);
    expect(find.text('виж всички 72 часа'), findsOneWidget);

    // Tap "виж всички 72 часа" -> opens Tab 3 (Почасово)
    await tester.tap(find.text('виж всички 72 часа'));
    await tester.pumpAndSettle();
    expect(find.text('Следващите 72 часа'), findsOneWidget);

    // Switch back to Tab 2 via NavigationBar and scroll to "Вижте всичките 30 дни" -> Tab 4 (За деня)
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Днес'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Вижте всичките 30 дни'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Вижте всичките 30 дни'));
    await tester.pumpAndSettle();
    expect(find.text('30-дневна прогноза'), findsOneWidget);

    // Open menu and verify "Тъмен режим" option exists
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Тъмен режим'), findsOneWidget);
  });
}
