# Weather App


<p align="center">
  <img src="assets/icon.png" alt="Weather App Icon" width="100" height="100">
</p>

## Description

This is a modern **Weather App** built with Flutter and Dart, featuring a clean Material 3 design with **Google Fonts** (`Rubik` and `Manrope`) and full Bulgarian localization. It offers 4 tabs with live weather data in Celsius (°C), smart color-coded weather icons, city search in both Bulgarian and English, and persistent **Dark Mode** support.

### Features

- **Locations Tab**: Manage saved cities with current, maximum, and minimum temperatures. Includes **Edit** and **Delete** icon buttons (with undo support) and an **Add Location** tile powered by a separate Geocoding API supporting both Bulgarian and English queries.
- **Today Tab**: Displays the selected city, full date in Bulgarian, current temperature, "feels like" temperature, and rain probability. Includes a dynamic **next 24 hours** strip (with a link to all 72 hours) and a **7-day forecast** (with a link to all 30 days).
- **Hourly Tab**: Shows the next **72 hours** for the selected location with day/date, hour, weather icon, temperature, "feels like" temperature, and rain/snow precipitation probability.
- **Daily Tab (30-Day Forecast)**: Responsive grid of **30 daily tiles** (days 1–16 direct forecast from Open-Meteo Forecast API and days 17–30 estimated from Open-Meteo Archive API) showing day of week, date, icon, high/low temperatures, and separate rain and snow probabilities.
- **Smart Weather Icons**: Automatically selects varied weather icons and dynamic colors based on weather code, temperature, precipitation probability, and day/night state.
- **Dark Mode & Persistence**: Toggle between light and dark themes from the app menu, with saved locations and theme preference persisted locally using `shared_preferences`.

## How to Use

1. **Manage Locations**: Open the **Locations** tab to view saved cities, edit their label or replace them, or delete ones you no longer need.
2. **Add a City**: Tap **Add Location** and search for any city and country in Bulgarian or English via the Geocoding API.
3. **View Today's Weather**: Tap a saved location to open the **Today** tab with current conditions, the next 24 hours, and the 7-day forecast.
4. **Explore Hourly & 30-Day Forecasts**: Use the **"виж всички 72 часа"** link (or the **Hourly** tab) for 72-hour data, and **"Вижте всичките 30 дни"** (or the **Daily** tab) for the 30-day outlook.
5. **Refresh Data**: Pull down on any tab or tap the refresh icon in the top bar to fetch the latest forecast.
6. **Switch Theme**: Open the menu (`⋮`) in the top bar and toggle **Тъмен режим** to switch between light and dark mode.

## Download the APK

You can download the Android APK to install and use the app on your Android device.

[Download APK](https://github.com/emil799/Flutter-Weather-App/releases/tag/v.1.0.0)
