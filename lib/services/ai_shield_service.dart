// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — ai_shield_service.dart
//
//  NEW FILE
//  Place in: lib/services/ai_shield_service.dart
//
//  Purpose:
//  ✅ AI Shield route safety scoring using offline corridor_safety_scores table
//  ✅ Night Safety Mode: blocks / deprioritizes unsafe corridors after 8 PM
//  ✅ Weather safety: rain mein Qingqi/Van/Bike ko low priority, Metro/Orange high priority
//  ✅ GPS deviation helper: checks if user is leaving a safe corridor
//  ✅ Works offline with SQLite; no internet required
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_helper.dart';
import 'routing_engine.dart';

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

  String get badgeText {
    if (safetyScore >= 4.2) return 'AI Shield Safe';
    if (safetyScore >= 3.2) return 'Moderate Safety';
    return 'Low Safety Warning';
  }

  String get scoreText => '${safetyScore.toStringAsFixed(1)}/5';
}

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

class AiShieldService {
  AiShieldService._();

  static final AiShieldService instance = AiShieldService._();

  static const String _manualNightKey = 'ai_shield_manual_night_mode';
  static const String _autoNightKey = 'ai_shield_auto_night_mode';
  static const String _safeRouteKey = 'ai_shield_prefer_safe_route';

  Future<bool> isNightMode() async {
    final prefs = await SharedPreferences.getInstance();
    final autoNight = prefs.getBool(_autoNightKey) ?? true;
    final manualNight = prefs.getBool(_manualNightKey) ?? false;

    if (manualNight) return true;
    if (!autoNight) return false;

    final hour = DateTime.now().hour;
    return hour >= 20 || hour <= 5;
  }

  Future<void> setManualNightMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_manualNightKey, value);
  }

  Future<void> setAutoNightMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoNightKey, value);
  }

  Future<bool> getPreferSafeRoute() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_safeRouteKey) ?? true;
  }

  Future<void> setPreferSafeRoute(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_safeRouteKey, value);
  }

  Future<double> getCorridorSafetyScore(
      String corridorName, {
        bool? night,
      }) async {
    final activeNight = night ?? await isNightMode();
    return DatabaseHelper.instance.getSafetyScore(corridorName, night: activeNight);
  }

  Future<AiShieldRouteAnalysis> analyzeRoute(
      RouteResult route, {
        bool? night,
      }) async {
    final activeNight = night ?? await isNightMode();
    final text = _routeToText(route);
    final result = await DatabaseHelper.instance.analyzeSafetyForText(
      text,
      night: activeNight,
    );

    final score = _asDouble(result['score'], fallback: activeNight ? 2.8 : 3.2)
        .clamp(1.0, 5.0)
        .toDouble();
    final level = result['level']?.toString() ?? _levelForScore(score);
    final corridors = (result['matched_corridors'] as List?)
        ?.map((e) => e.toString())
        .toSet()
        .toList() ??
        <String>[];

    final low = activeNight ? score < 3.0 : score < 2.7;
    return AiShieldRouteAnalysis(
      safetyScore: score,
      safetyLevel: level,
      isSafe: score >= 3.2,
      isNightMode: activeNight,
      hasLowSafetyCorridor: low,
      warning: result['warning']?.toString() ??
          (low ? 'This route has low-safety corridor(s). Prefer AI Shield route.' : ''),
      matchedCorridors: corridors,
    );
  }

  Future<List<RouteResult>> filterUnsafeRoutes(
      List<RouteResult> routes, {
        bool? night,
      }) async {
    if (routes.isEmpty) return routes;

    final activeNight = night ?? await isNightMode();
    final scored = <_ShieldScoredRoute>[];

    for (final route in routes) {
      final analysis = await analyzeRoute(route, night: activeNight);
      scored.add(_ShieldScoredRoute(route, analysis));
    }

    final safe = scored.where((e) {
      if (activeNight) return e.analysis.safetyScore >= 3.0;
      return e.analysis.safetyScore >= 2.7;
    }).toList();

    final selected = safe.isEmpty ? scored : safe;
    selected.sort((a, b) {
      final safety = b.analysis.safetyScore.compareTo(a.analysis.safetyScore);
      if (safety != 0) return safety;
      final aScore = a.route.totalFare * 2 + a.route.totalMinutes + (a.route.totalWalkKm * 20).round();
      final bScore = b.route.totalFare * 2 + b.route.totalMinutes + (b.route.totalWalkKm * 20).round();
      return aScore.compareTo(bScore);
    });

    return selected.map((e) => e.route).toList();
  }

  Future<List<RouteResult>> getShieldRoutes({
    required String sourceName,
    required String destName,
    double? sourceLat,
    double? sourceLon,
    double? destLat,
    double? destLon,
    bool isRain = false,
  }) async {
    final night = await isNightMode();
    final routes = await RoutingEngine.findRoutes(
      sourceName: sourceName,
      destName: destName,
      sourceLat: sourceLat,
      sourceLon: sourceLon,
      destLat: destLat,
      destLon: destLon,
      weatherMode: isRain,
      safetyMode: true,
      nightMode: night,
    );

    final safetyFiltered = await filterUnsafeRoutes(routes, night: night);
    return applyWeatherFilter(safetyFiltered, isRain: isRain);
  }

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

  Future<AiShieldDeviationResult> detectPathDeviation({
    required double currentLat,
    required double currentLon,
    double maxSafeDistanceKm = 0.45,
    bool? night,
  }) async {
    final activeNight = night ?? await isNightMode();
    final corridor = await DatabaseHelper.instance.getNearestSafetyCorridor(
      currentLat,
      currentLon,
      maxDistanceKm: 1.75,
      night: activeNight,
    );

    if (corridor == null) {
      await HapticFeedback.mediumImpact();
      return const AiShieldDeviationResult(
        isOnSafeCorridor: false,
        shouldAlert: true,
        distanceKm: 999,
        safetyScore: 1.0,
        corridorName: 'Unknown / Unverified area',
        message: 'Aap verified safe corridor se door hain. Location share ON rakhein.',
      );
    }

    final distance = _asDouble(corridor['distance_km']);
    final score = _asDouble(corridor['active_safety_score']);
    final name = corridor['corridor_name']?.toString() ?? 'Nearby corridor';
    final shouldAlert = distance > maxSafeDistanceKm || (activeNight && score < 3.0);

    if (shouldAlert) await HapticFeedback.mediumImpact();

    return AiShieldDeviationResult(
      isOnSafeCorridor: !shouldAlert,
      shouldAlert: shouldAlert,
      distanceKm: distance,
      safetyScore: score,
      corridorName: name,
      message: shouldAlert
          ? 'Aap safe route se hat rahe hain: $name (${score.toStringAsFixed(1)}/5).'
          : 'Aap safe corridor par hain: $name (${score.toStringAsFixed(1)}/5).',
    );
  }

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

  int _weatherPenalty(RouteResult route) {
    final text = _routeToText(route).toLowerCase();
    var penalty = 0;
    if (text.contains('qingqi') || text.contains('van')) penalty += 60;
    if (text.contains('bike')) penalty += 70;
    if (text.contains('rickshaw')) penalty += 25;
    if (text.contains('metro') || text.contains('orange line')) penalty -= 25;
    if (text.contains('electric bus')) penalty -= 10;
    return penalty;
  }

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

  String _levelForScore(double score) {
    if (score >= 4.2) return 'Safe';
    if (score >= 3.2) return 'Moderate';
    return 'Unsafe';
  }

  double _asDouble(dynamic value, {double fallback = 0.0}) {
    if (value == null) return fallback;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }
}

class _ShieldScoredRoute {
  final RouteResult route;
  final AiShieldRouteAnalysis analysis;

  const _ShieldScoredRoute(this.route, this.analysis);
}
