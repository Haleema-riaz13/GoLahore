// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — ai_shield_service.dart
//
//  NEW FILE
//  Place in: lib/services/ai_shield_service.dart
//
//  Purpose:
//  ✅ AI Shield route safety scoring using offline corridor_safety_scores table
//  ✅ Night Safety Mode: blocks / deprioritizes unsafe corridors after 8 PM
//  ✅ Weather safety: deprioritizes Qingqi/Van/Bike in rain, promotes Metro/Orange Line
//  ✅ GPS deviation helper: checks if user is straying from a safe corridor
//  ✅ Works fully offline with SQLite; no internet connection required
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_helper.dart';
import 'routing_engine.dart';

// Data model representing the AI Shield safety analysis result for a given route
class AiShieldRouteAnalysis {
  final double safetyScore;
  final String safetyLevel;
  final bool isSafe;
  final bool isNightMode;
  final bool hasLowSafetyCorridor;
  final String warning;
  final List<String> matchedCorridors;

  const AiShieldRouteAnalysis({
    required this.safetyScore,
    required this.safetyLevel,
    required this.isSafe,
    required this.isNightMode,
    required this.hasLowSafetyCorridor,
    required this.warning,
    required this.matchedCorridors,
  });

  // Returns a human-readable badge label based on the safety score threshold
  String get badgeText {
    if (safetyScore >= 4.2) return 'AI Shield Safe';
    if (safetyScore >= 3.2) return 'Moderate Safety';
    return 'Low Safety Warning';
  }

  // Returns the safety score formatted as "X.X/5" for display
  String get scoreText => '${safetyScore.toStringAsFixed(1)}/5';
}

// Data model representing the result of a GPS path deviation check
class AiShieldDeviationResult {
  final bool isOnSafeCorridor;
  final bool shouldAlert;
  final double distanceKm;
  final double safetyScore;
  final String corridorName;
  final String message;

  const AiShieldDeviationResult({
    required this.isOnSafeCorridor,
    required this.shouldAlert,
    required this.distanceKm,
    required this.safetyScore,
    required this.corridorName,
    required this.message,
  });
}

// Singleton service that provides AI Shield safety features for route analysis,
// night mode management, weather filtering, and GPS deviation detection
class AiShieldService {
  AiShieldService._();

  static final AiShieldService instance = AiShieldService._();

  // SharedPreferences keys for persisting user safety preferences
  static const String _manualNightKey = 'ai_shield_manual_night_mode';
  static const String _autoNightKey   = 'ai_shield_auto_night_mode';
  static const String _safeRouteKey   = 'ai_shield_prefer_safe_route';

  // Returns true if Night Safety Mode is currently active.
  // Manual override takes precedence; otherwise auto-mode activates between 8 PM and 5 AM.
  Future<bool> isNightMode() async {
    final prefs = await SharedPreferences.getInstance();
    final autoNight   = prefs.getBool(_autoNightKey)   ?? true;
    final manualNight = prefs.getBool(_manualNightKey) ?? false;

    if (manualNight) return true;
    if (!autoNight)  return false;

    final hour = DateTime.now().hour;
    return hour >= 20 || hour <= 5;
  }

  // Persists the manual night mode toggle state to SharedPreferences
  Future<void> setManualNightMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_manualNightKey, value);
  }

  // Persists the automatic night mode toggle state to SharedPreferences
  Future<void> setAutoNightMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoNightKey, value);
  }

  // Returns the user's preference for prioritizing safer routes over faster ones
  Future<bool> getPreferSafeRoute() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_safeRouteKey) ?? true;
  }

  // Persists the "prefer safe route" user preference to SharedPreferences
  Future<void> setPreferSafeRoute(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_safeRouteKey, value);
  }

  // Queries the SQLite database for the safety score of a named corridor.
  // Applies night-time scoring adjustments when night mode is active.
  Future<double> getCorridorSafetyScore(
      String corridorName, {
        bool? night,
      }) async {
    final activeNight = night ?? await isNightMode();
    return DatabaseHelper.instance.getSafetyScore(corridorName, night: activeNight);
  }

  // Analyzes a complete route and returns a structured AiShieldRouteAnalysis object.
  // Extracts corridor text from the route, queries the safety database, and computes
  // the final safety score, level, warnings, and matched corridor list.
  Future<AiShieldRouteAnalysis> analyzeRoute(
      RouteResult route, {
        bool? night,
      }) async {
    final activeNight = night ?? await isNightMode();
    final text        = _routeToText(route);
    final result      = await DatabaseHelper.instance.analyzeSafetyForText(
      text,
      night: activeNight,
    );

    final score    = _asDouble(result['score'], fallback: activeNight ? 2.8 : 3.2)
        .clamp(1.0, 5.0)
        .toDouble();
    final level    = result['level']?.toString() ?? _levelForScore(score);
    final corridors = (result['matched_corridors'] as List?)
        ?.map((e) => e.toString())
        .toSet()
        .toList() ??
        <String>[];

    // A corridor is flagged as low-safety if it falls below the night/day threshold
    final low = activeNight ? score < 3.0 : score < 2.7;
    return AiShieldRouteAnalysis(
      safetyScore:          score,
      safetyLevel:          level,
      isSafe:               score >= 3.2,
      isNightMode:          activeNight,
      hasLowSafetyCorridor: low,
      warning: result['warning']?.toString() ??
          (low ? 'This route has low-safety corridor(s). Prefer AI Shield route.' : ''),
      matchedCorridors: corridors,
    );
  }

  // Filters a list of routes, removing those that fall below the safety threshold.
  // If all routes are unsafe, returns all routes sorted by safety score so the
  // safest option still appears first. Ties are broken by cost and time.
  Future<List<RouteResult>> filterUnsafeRoutes(
      List<RouteResult> routes, {
        bool? night,
      }) async {
    if (routes.isEmpty) return routes;

    final activeNight = night ?? await isNightMode();
    final scored      = <_ShieldScoredRoute>[];

    for (final route in routes) {
      final analysis = await analyzeRoute(route, night: activeNight);
      scored.add(_ShieldScoredRoute(route, analysis));
    }

    // Apply a stricter minimum score threshold during night hours
    final safe = scored.where((e) {
      if (activeNight) return e.analysis.safetyScore >= 3.0;
      return e.analysis.safetyScore >= 2.7;
    }).toList();

    // Fall back to all routes if none pass the safety filter
    final selected = safe.isEmpty ? scored : safe;
    selected.sort((a, b) {
      // Primary sort: higher safety score first
      final safety = b.analysis.safetyScore.compareTo(a.analysis.safetyScore);
      if (safety != 0) return safety;
      // Secondary sort: composite cost/time/walk score (lower is better)
      final aScore = a.route.totalFare * 2 + a.route.totalMinutes + (a.route.totalWalkKm * 20).round();
      final bScore = b.route.totalFare * 2 + b.route.totalMinutes + (b.route.totalWalkKm * 20).round();
      return aScore.compareTo(bScore);
    });

    return selected.map((e) => e.route).toList();
  }

  // Entry point for the AI Shield full routing pipeline.
  // Calls the routing engine with safety and night mode flags, then applies
  // safety filtering and weather-based sorting to the results.
  Future<List<RouteResult>> getShieldRoutes({
    required String sourceName,
    required String destName,
    double? sourceLat,
    double? sourceLon,
    double? destLat,
    double? destLon,
    bool isRain = false,
  }) async {
    final night  = await isNightMode();
    final routes = await RoutingEngine.findRoutes(
      sourceName:  sourceName,
      destName:    destName,
      sourceLat:   sourceLat,
      sourceLon:   sourceLon,
      destLat:     destLat,
      destLon:     destLon,
      weatherMode: isRain,
      safetyMode:  true,
      nightMode:   night,
    );

    final safetyFiltered = await filterUnsafeRoutes(routes, night: night);
    return applyWeatherFilter(safetyFiltered, isRain: isRain);
  }

  // Sorts routes by weather suitability when rain is detected.
  // Penalizes open-air modes (Qingqi, Van, Bike) and rewards covered transit
  // (Metro, Orange Line, Electric Bus) to recommend safer wet-weather options.
  List<RouteResult> applyWeatherFilter(
      List<RouteResult> routes, {
        required bool isRain,
      }) {
    if (!isRain || routes.length <= 1) return routes;

    final sorted = [...routes];
    sorted.sort((a, b) {
      final aPenalty = _weatherPenalty(a);
      final bPenalty = _weatherPenalty(b);
      if (aPenalty != bPenalty) return aPenalty.compareTo(bPenalty);
      return a.totalMinutes.compareTo(b.totalMinutes);
    });
    return sorted;
  }

  // Checks the user's current GPS position against the nearest known safe corridor.
  // Triggers a haptic alert and returns a deviation result if the user has strayed
  // beyond the safe distance threshold or is in a low-safety area at night.
  Future<AiShieldDeviationResult> detectPathDeviation({
    required double currentLat,
    required double currentLon,
    double maxSafeDistanceKm = 0.45,
    bool? night,
  }) async {
    final activeNight = night ?? await isNightMode();
    final corridor    = await DatabaseHelper.instance.getNearestSafetyCorridor(
      currentLat,
      currentLon,
      maxDistanceKm: 1.75,
      night: activeNight,
    );

    // No corridor found within search radius — treat as unverified/unsafe area
    if (corridor == null) {
      await HapticFeedback.mediumImpact();
      return const AiShieldDeviationResult(
        isOnSafeCorridor: false,
        shouldAlert:      true,
        distanceKm:       999,
        safetyScore:      1.0,
        corridorName:     'Unknown / Unverified area',
        message:          'You are far from a verified safe corridor. Keep location sharing ON.',
      );
    }

    final distance   = _asDouble(corridor['distance_km']);
    final score      = _asDouble(corridor['active_safety_score']);
    final name       = corridor['corridor_name']?.toString() ?? 'Nearby corridor';
    // Alert if the user has exceeded the safe distance, or is in a low-safety corridor at night
    final shouldAlert = distance > maxSafeDistanceKm || (activeNight && score < 3.0);

    if (shouldAlert) await HapticFeedback.mediumImpact();

    return AiShieldDeviationResult(
      isOnSafeCorridor: !shouldAlert,
      shouldAlert:      shouldAlert,
      distanceKm:       distance,
      safetyScore:      score,
      corridorName:     name,
      message: shouldAlert
          ? 'You are deviating from the safe route: $name (${score.toStringAsFixed(1)}/5).'
          : 'You are on a safe corridor: $name (${score.toStringAsFixed(1)}/5).',
    );
  }

  // Starts a countdown timer for the SOS emergency feature.
  // Fires onTick every second with the remaining count and calls onTrigger at zero.
  Timer startSosCountdown({
    int seconds = 10,
    required void Function(int remainingSeconds) onTick,
    required void Function() onTrigger,
  }) {
    var remaining = seconds;
    onTick(remaining);

    late final Timer timer;
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      remaining--;
      if (remaining <= 0) {
        t.cancel();
        onTrigger();
      } else {
        onTick(remaining);
      }
    });
    return timer;
  }

  // Computes a weather penalty score for a route based on the transport modes it uses.
  // Positive values indicate modes that are less suitable in rainy conditions.
  int _weatherPenalty(RouteResult route) {
    final text = _routeToText(route).toLowerCase();
    var penalty = 0;
    if (text.contains('qingqi') || text.contains('van')) penalty += 60;
    if (text.contains('bike'))                           penalty += 70;
    if (text.contains('rickshaw'))                       penalty += 25;
    if (text.contains('metro') || text.contains('orange line')) penalty -= 25;
    if (text.contains('electric bus'))                   penalty -= 10;
    return penalty;
  }

  // Serializes a RouteResult into a single text string for keyword-based safety matching
  String _routeToText(RouteResult route) {
    final parts = <String>[route.label];
    for (final leg in route.legs) {
      parts.add(leg.mode);
      parts.add(leg.fromName);
      parts.add(leg.toName);
      parts.addAll(leg.intermediateStops);
    }
    return parts.join(' ');
  }

  // Converts a numeric safety score to a human-readable level label
  String _levelForScore(double score) {
    if (score >= 4.2) return 'Safe';
    if (score >= 3.2) return 'Moderate';
    return 'Unsafe';
  }

  // Safely converts any dynamic value (null, num, String) to a double with a fallback
  double _asDouble(dynamic value, {double fallback = 0.0}) {
    if (value == null)    return fallback;
    if (value is double)  return value;
    if (value is num)     return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }
}

// Internal helper class that pairs a route with its computed AI Shield analysis result
class _ShieldScoredRoute {
  final RouteResult          route;
  final AiShieldRouteAnalysis analysis;

  const _ShieldScoredRoute(this.route, this.analysis);
}