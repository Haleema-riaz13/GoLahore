// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — weather_service.dart
//  Fetches real-time weather for Lahore using OpenWeatherMap API (free tier)
//  Returns temp + emoji icon + rain advisory
//
//  SETUP: Add your free API key from https://openweathermap.org/api
//  lib/services/weather_service.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherService {
  // ── Replace with your free OpenWeatherMap key ─────────────────────────────
  // Get one free at: https://openweathermap.org/api (takes ~10 min)
  // Free tier: 1000 calls/day — more than enough
  static const String _apiKey = '977d060f721486233d5b3d91ee8005a2';

  // Lahore coordinates
  static const double _lat = 31.5497;
  static const double _lon = 74.3436;

  // ════════════════════════════════════════════════════════════════════════
  //  Main fetch — returns WeatherInfo or null if failed/offline
  // ════════════════════════════════════════════════════════════════════════
  static Future<WeatherInfo?> fetchLahore() async {
    if (_apiKey == 'YOUR_OPENWEATHERMAP_API_KEY') {
      // No key configured — return static Lahore fallback
      return WeatherInfo.defaultLahore();
    }

    try {
      final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather'
            '?lat=$_lat&lon=$_lon&appid=$_apiKey&units=metric',
      );

      final response = await http.get(url).timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) return WeatherInfo.defaultLahore();

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      final double tempC    = (data['main']['temp'] as num).toDouble();
      final String main     = (data['weather'][0]['main'] as String).toLowerCase();
      final String desc     = (data['weather'][0]['description'] as String);
      final bool   isRain   = main.contains('rain') || main.contains('storm') ||
          main.contains('drizzle');

      return WeatherInfo(
        tempC:     tempC.round(),
        emoji:     _emojiFor(main),
        condition: desc,
        isRain:    isRain,
      );

    } catch (_) {
      return WeatherInfo.defaultLahore();
    }
  }

  static String _emojiFor(String main) {
    if (main.contains('clear'))    return '☀️';
    if (main.contains('cloud'))    return '⛅';
    if (main.contains('rain'))     return '🌧️';
    if (main.contains('drizzle'))  return '🌦️';
    if (main.contains('thunder') || main.contains('storm')) return '⛈️';
    if (main.contains('snow'))     return '❄️';
    if (main.contains('fog') || main.contains('mist') || main.contains('haze'))
      return '🌫️';
    if (main.contains('dust') || main.contains('sand')) return '🌪️';
    return '🌤️';
  }
}

// ════════════════════════════════════════════════════════════════════════
//  DATA MODEL
// ════════════════════════════════════════════════════════════════════════
class WeatherInfo {
  final int    tempC;
  final String emoji;
  final String condition;
  final bool   isRain;

  const WeatherInfo({
    required this.tempC,
    required this.emoji,
    required this.condition,
    this.isRain = false,
  });

  /// Sensible Lahore default when offline / no API key
  factory WeatherInfo.defaultLahore() => const WeatherInfo(
    tempC:     32,
    emoji:     '🌤️',
    condition: 'Partly cloudy',
    isRain:    false,
  );

  String get displayTemp => '$tempC°';

  String rainAdvisory(String language) {
    if (!isRain) return '';
    final lang = language.trim().toLowerCase();
    if (lang == 'urdu')       return '🌧 آج بارش — ڈھکے ہوئے راستے تجویز';
    if (lang == 'roman urdu') return '🌧 Aaj barish — covered routes tajweez';
    return '🌧 Rain today — covered routes suggested';
  }
}