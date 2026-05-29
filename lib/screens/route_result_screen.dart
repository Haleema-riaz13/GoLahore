// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — route_result_screen.dart  [COMPLETE FIXED]
//
//  Place in: lib/screens/route_result_screen.dart
//
//  ✅ Public route cards now use RoutingEngine.findRoutes()
//  ✅ Supports Metro Bus, Orange Line, Electric Bus, Speedo Bus,
//     Feeder Bus, Qingqi/Van, Walk
//  ✅ Private card opens PrivateTransportBookingScreen with pickup/drop prefilled
//  ✅ Private card fare/time updates by selected vehicle + distance
//  ✅ Selected private vehicle is passed to PrivateTransportBookingScreen
//  ✅ Hybrid card uses RoutingEngine least-walk route + private first-mile leg
//  ✅ tripSteps passed correctly to OurTripScreen
//  ✅ _doubleField defined as proper class method
//  ✅ walkKm correctly read and passed to _Step
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';

import '../services/routing_engine.dart';
import '../services/ai_prediction_service.dart';
import '../services/weather_service.dart';
import '../services/rush_predictor_service.dart';
import '../services/ai_shield_service.dart';
import '../services/private_fare_estimator_service.dart';
import 'our_trip_screen.dart';
import 'public_transport_routes_screen.dart';
import 'private_transport_booking_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  INTERNAL MODELS
// ══════════════════════════════════════════════════════════════════════

class _Step {
  final IconData icon;
  final Color color;
  final String mode;
  final String from;
  final String to;
  final int fareRs;
  final int timeMin;
  final double walkKm;
  final LatLng? fromLatLng;
  final LatLng? toLatLng;
  final List<String> intermediateStops;
  final bool isPrivate;

  const _Step({
    required this.icon,
    required this.color,
    required this.mode,
    required this.from,
    required this.to,
    required this.fareRs,
    required this.timeMin,
    this.walkKm = 0.0,
    this.fromLatLng,
    this.toLatLng,
    this.intermediateStops = const [],
    this.isPrivate = false,
  });
}

class _RouteCard {
  final String badge;
  final Color badgeColor;
  final IconData badgeIcon;
  final String title;
  final String subtitle;
  final List<_Step> steps;
  final int totalFare;
  final int totalMin;
  final bool isPrivateCard;
  final bool isHybridCard;
  final bool rainFriendly;
  final String? privatePickup;
  final String? privateDrop;
  final int? aiFareRs;
  final int? aiTimeMin;
  final bool aiFromModel;

  const _RouteCard({
    required this.badge,
    required this.badgeColor,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.steps,
    required this.totalFare,
    required this.totalMin,
    this.isPrivateCard = false,
    this.isHybridCard = false,
    this.rainFriendly = false,
    this.privatePickup,
    this.privateDrop,
    this.aiFareRs,
    this.aiTimeMin,
    this.aiFromModel = false,
  });

  String get timeStr {
    if (totalMin < 60) return '$totalMin min';
    return '${totalMin ~/ 60}h ${totalMin % 60}m';
  }

  String get aiTimeStr {
    final value = aiTimeMin;
    if (value == null) return '';
    if (value < 60) return '$value min';
    return '${value ~/ 60}h ${value % 60}m';
  }
}


class _PrivateVehicle {
  final String key;
  final String enName;
  final String urName;
  final String romanName;
  final IconData icon;
  final int baseFare;
  final int perKmFare;
  final int minimumFare;
  final double averageSpeedKmh;

  const _PrivateVehicle({
    required this.key,
    required this.enName,
    required this.urName,
    required this.romanName,
    required this.icon,
    required this.baseFare,
    required this.perKmFare,
    required this.minimumFare,
    required this.averageSpeedKmh,
  });

  int estimateMinutes(double km) {
    return PrivateFareEstimatorService.estimateMinutes(
      vehicleType: key,
      distanceKm: km,
    );
  }

  int calculateSmartFare(double km, int minutes) {
    final hour = DateTime.now().hour;
    final isPeak = (hour >= 8 && hour <= 11) || (hour >= 17 && hour <= 21);

    return PrivateFareEstimatorService.estimate(
      vehicleType: key,
      distanceKm: km,
      estimatedMinutes: minutes,
      isPeakHour: isPeak,
    ).suggestedFare;
  }
}

enum _RouteSort { cheapest, fastest, leastWalk }

const List<_PrivateVehicle> _kPrivateVehicles = [
  _PrivateVehicle(
    key: 'Bike',
    enName: 'Bike / Motorcycle',
    urName: 'موٹر سائیکل',
    romanName: 'Bike',
    icon: Icons.motorcycle,
    baseFare: 150,
    perKmFare: 35,
    minimumFare: 220,
    averageSpeedKmh: 30,
  ),
  _PrivateVehicle(
    key: 'Car',
    enName: 'Car / Ride',
    urName: 'کار / رائیڈ',
    romanName: 'Car/Ride',
    icon: Icons.directions_car,
    baseFare: 320,
    perKmFare: 75,
    minimumFare: 450,
    averageSpeedKmh: 25,
  ),
  _PrivateVehicle(
    key: 'Rickshaw',
    enName: 'Rickshaw',
    urName: 'رکشہ',
    romanName: 'Rickshaw',
    icon: Icons.electric_rickshaw,
    baseFare: 220,
    perKmFare: 42,
    minimumFare: 300,
    averageSpeedKmh: 20,
  ),
];

// ══════════════════════════════════════════════════════════════════════
//  ROUTE RESULT SCREEN
// ══════════════════════════════════════════════════════════════════════

class RouteResultScreen extends StatefulWidget {
  final String language;
  final String source;
  final String destination;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;

  const RouteResultScreen({
    super.key,
    this.language = 'English',
    this.source = '',
    this.destination = '',
    this.sourceLat,
    this.sourceLng,
    this.destLat,
    this.destLng,
  });

  @override
  State<RouteResultScreen> createState() => _RouteResultScreenState();
}

class _RouteResultScreenState extends State<RouteResultScreen>
    with SingleTickerProviderStateMixin {
  bool _themeDarkMode = false;

  late AnimationController _anim;
  bool _loading = true;
  bool _isRainNow = false;

  // Selected private vehicle used for card fare, time, and booking screen.
  String _selectedPrivateVehicle = 'Car';

  List<_RouteCard> _cards = [];
  final AiPredictionService _aiService = AiPredictionService.instance;

  Color get _bg => _screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4);
  Color get _card => _screenDark ? const Color(0xFF161616) : Colors.white;
  Color get _border => _screenDark ? const Color(0xFF2A2A2A) : _orange.withOpacity(0.35);
  static const _orange = Color(0xFFE28A2B);
  static const _grey = Color(0xFF777777);

  static const Map<String, Color> _modeColors = {
    'Metro Bus': Color(0xFF27AE60),
    'Orange Line': Color(0xFFE67E22),
    'Electric Bus': Color(0xFF2980B9),
    'Feeder Bus': Color(0xFF16A085),
    'Speedo Bus': Color(0xFF8E44AD),
    'Qingqi/Van': Color(0xFFF39C12),
    'Qingqi': Color(0xFFF39C12),
    'Van': Color(0xFFF39C12),
    'Walk': Color(0xFF95A5A6),
    'Rickshaw': Color(0xFFE74C3C),
    'Bike': Color(0xFFE74C3C),
    'Car': Color(0xFFE74C3C),
  };

  static const Map<String, IconData> _modeIcons = {
    'Metro Bus': Icons.directions_bus_rounded,
    'Orange Line': Icons.train_rounded,
    'Electric Bus': Icons.directions_bus_filled,
    'Feeder Bus': Icons.airport_shuttle_rounded,
    'Speedo Bus': Icons.directions_bus_filled,
    'Qingqi/Van': Icons.electric_rickshaw,
    'Qingqi': Icons.electric_rickshaw,
    'Van': Icons.electric_rickshaw,
    'Walk': Icons.directions_walk_rounded,
    'Rickshaw': Icons.electric_rickshaw,
    'Bike': Icons.motorcycle,
    'Car': Icons.directions_car,
  };

  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);

  Future<void> _loadScreenTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _themeDarkMode = prefs.getBool('dark_mode') ?? false;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadScreenTheme();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _buildRoutes();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════
  //  CORE: Build cards from RoutingEngine
  // ══════════════════════════════════════════════════════════════════

  Future<void> _buildRoutes() async {
    setState(() => _loading = true);

    final src = widget.source.trim().isNotEmpty ? widget.source.trim() : 'Your Location';
    final dst = widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Destination';

    final List<_RouteCard> cards = [];
    List<dynamic> engineRoutes = [];

    try {
      final weatherInfo = await WeatherService.fetchLahore();
      _isRainNow = weatherInfo?.isRain ?? false;
    } catch (_) {
      _isRainNow = false;
    }

    try {
      engineRoutes = await RoutingEngine.findRoutes(
        sourceName: src,
        destName: dst,
        sourceLat: widget.sourceLat,
        sourceLon: widget.sourceLng,
        destLat: widget.destLat,
        destLon: widget.destLng,
        weatherMode: _isRainNow,
      ).timeout(const Duration(seconds: 8));
    } catch (_) {
      engineRoutes = const [];
    }

    final publicRoutes = engineRoutes.where(_isUsablePublicEngineRoute).toList();
    final cheapestPublic = _bestRouteBy(publicRoutes, _RouteSort.cheapest);
    final fastestPublic = _bestRouteBy(publicRoutes, _RouteSort.fastest);
    final leastWalkPublic = _bestRouteBy(publicRoutes, _RouteSort.leastWalk);

    final publicSummaryRoute = cheapestPublic ?? fastestPublic ?? leastWalkPublic;

    if (publicSummaryRoute != null) {
      cards.add(_cardFromEngineRoute(
        publicSummaryRoute,
        badge: _t('PUBLIC', 'عوامی', 'Public'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.directions_bus_rounded,
        fallbackTitle: _t('Public Transport', 'عوامی ٹرانسپورٹ', 'Public Transport'),
        fallbackSubtitle: _t(
          'Cheapest, fastest and least-walk options available',
          'سستا، تیز اور کم پیدل روٹ دستیاب ہیں',
          'Cheapest, fastest aur least-walk routes available',
        ),
      ));
    } else {
      cards.add(_fallbackPublicCard(src, dst));
    }

    cards.add(_privateBookingCard(src, dst));

    final hybridBase = leastWalkPublic ?? fastestPublic ?? cheapestPublic;
    if (hybridBase != null) {
      cards.add(_hybridCardFromLeastWalk(hybridBase));
    } else {
      cards.add(_fallbackHybridCard(src, dst));
    }

    final shieldCard = await _buildAiShieldCard(src, dst, _isRainNow);
    if (shieldCard != null) {
      cards.add(shieldCard);
    }

    final aiReadyCards = await _applyAiPredictions(cards);

    if (mounted) {
      setState(() {
        _cards = aiReadyCards;
        _loading = false;
      });
      _anim.forward(from: 0);
    }
  }


  Future<_RouteCard?> _buildAiShieldCard(String src, String dst, bool isRain) async {
    try {
      final shieldRoutes = await AiShieldService.instance.getShieldRoutes(
        sourceName: src,
        destName: dst,
        sourceLat: widget.sourceLat,
        sourceLon: widget.sourceLng,
        destLat: widget.destLat,
        destLon: widget.destLng,
        isRain: isRain,
      ).timeout(const Duration(seconds: 8));
      if (shieldRoutes.isEmpty) return null;
      final route = shieldRoutes.first;
      final analysis = await AiShieldService.instance.analyzeRoute(route);
      final card = _cardFromEngineRoute(
        route,
        badge: 'AI SHIELD',
        badgeColor: const Color(0xFFFFD700),
        badgeIcon: Icons.verified_user_rounded,
        fallbackTitle: 'AI Shield Recommended',
        fallbackSubtitle: 'Safe & covered corridor — ${analysis.scoreText} ${analysis.safetyLevel}',
      );
      return _RouteCard(
        badge: card.badge,
        badgeColor: card.badgeColor,
        badgeIcon: card.badgeIcon,
        title: 'AI Shield Recommended',
        subtitle: 'Safe corridor ${analysis.scoreText} • ${analysis.safetyLevel}. ${analysis.warning.isNotEmpty ? analysis.warning : 'Best for night/rain safety.'}',
        steps: card.steps,
        totalFare: card.totalFare,
        totalMin: card.totalMin,
        rainFriendly: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<_RouteCard>> _applyAiPredictions(List<_RouteCard> cards) async {
    try {
      await _aiService.loadModels();
      final weatherInfo = await WeatherService.fetchLahore();
      final weather = (weatherInfo?.isRain ?? false) ? 'rain' : 'clear';
      _isRainNow = weather == 'rain';
      final timeOfDay = _currentTimeOfDay();

      final updated = <_RouteCard>[];
      for (final card in cards) {
        final prediction = await _aiService.predict(
          distanceKm: _estimateCardDistanceKm(card),
          mode: _mainModeForAi(card.steps),
          weather: weather,
          timeOfDay: timeOfDay,
          headwayMin: _estimatedHeadwayForCard(card),
          walkTimeMin: _walkTimeForCard(card),
        );

        updated.add(_copyCardWithAi(
          card,
          // Fare model can under-predict because it is trained mostly on
          // public transport fares. Keep AI fare realistic by never showing
          // lower than the route engine/private booking fare.
          aiFareRs: _realisticAiFare(prediction.fareRs, card),
          aiTimeMin: _realisticAiTime(prediction.timeMin, card.totalMin),
          aiFromModel: prediction.fromModel,
        ));
      }
      return updated;
    } catch (_) {
      return cards;
    }
  }

  int _realisticAiFare(int aiFareRs, _RouteCard card) {
    final routeFareRs = card.totalFare;
    if (routeFareRs <= 0) return aiFareRs.clamp(0, 999999).toInt();

    final distanceKm = _estimateCardDistanceKm(card);
    final hasPrivate = card.isPrivateCard || card.steps.any((s) => s.isPrivate);

    var minRealisticFare = (routeFareRs * 1.05).round();

    if (hasPrivate) {
      final mainMode = _mainModeForAi(card.steps).toLowerCase();
      final privateFloor = _privateFareFloor(mainMode, distanceKm);
      minRealisticFare = [
        minRealisticFare,
        (routeFareRs * 1.15).round(),
        privateFloor,
      ].reduce((a, b) => a > b ? a : b);
    }

    return aiFareRs < minRealisticFare ? minRealisticFare : aiFareRs;
  }

  int _privateFareFloor(String mode, double distanceKm) {
    final minutes = PrivateFareEstimatorService.estimateMinutes(
      vehicleType: mode,
      distanceKm: distanceKm,
    );
    return PrivateFareEstimatorService.estimate(
      vehicleType: mode,
      distanceKm: distanceKm,
      estimatedMinutes: minutes,
      isPeakHour: _isPeakHourNow(),
    ).minimumUserOffer;
  }

  bool _isPeakHourNow() {
    final hour = DateTime.now().hour;
    return (hour >= 8 && hour <= 11) || (hour >= 17 && hour <= 21);
  }

  int _realisticAiTime(int aiTimeMin, int routeTimeMin) {
    if (routeTimeMin <= 0) return aiTimeMin.clamp(1, 9999).toInt();

    // Keep TensorFlow useful but stop extreme time jumps.
    final minTime = (routeTimeMin * 0.85).round().clamp(1, 9999).toInt();
    final maxTime = (routeTimeMin * (_isRainNow ? 1.45 : 1.25)).round() + (_isRainNow ? 12 : 8);

    if (aiTimeMin < minTime) return minTime;
    if (aiTimeMin > maxTime) return maxTime;
    return aiTimeMin;
  }

  _RouteCard _copyCardWithAi(
      _RouteCard card, {
        required int aiFareRs,
        required int aiTimeMin,
        required bool aiFromModel,
      }) {
    return _RouteCard(
      badge: card.badge,
      badgeColor: card.badgeColor,
      badgeIcon: card.badgeIcon,
      title: card.title,
      subtitle: card.subtitle,
      steps: card.steps,
      totalFare: card.totalFare,
      totalMin: card.totalMin,
      isPrivateCard: card.isPrivateCard,
      isHybridCard: card.isHybridCard,
      rainFriendly: card.rainFriendly,
      privatePickup: card.privatePickup,
      privateDrop: card.privateDrop,
      aiFareRs: aiFareRs,
      aiTimeMin: aiTimeMin,
      aiFromModel: aiFromModel,
    );
  }

  String _currentTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour >= 20 || hour < 5) return 'night';
    if (hour >= 17) return 'evening';
    if (hour >= 12) return 'afternoon';
    return 'morning';
  }

  String _mainModeForAi(List<_Step> steps) {
    for (final step in steps) {
      final mode = step.mode.toLowerCase();
      if (!mode.contains('walk')) return step.mode;
    }
    return steps.isNotEmpty ? steps.first.mode : 'Metro Bus';
  }

  double _estimateCardDistanceKm(_RouteCard card) {
    var total = 0.0;
    for (final step in card.steps) {
      total += _estimateStepDistanceKm(step);
    }
    if (total <= 0) {
      total = (card.totalMin / 60.0) * 16.0;
    }
    return total <= 0 ? 1.0 : total;
  }

  double _estimateStepDistanceKm(_Step step) {
    if (step.walkKm > 0) return step.walkKm;
    if (step.fromLatLng != null && step.toLatLng != null) {
      final d = const Distance().as(
        LengthUnit.Kilometer,
        step.fromLatLng!,
        step.toLatLng!,
      );
      if (d.isFinite && d > 0) return d;
    }
    final speed = _speedForAiMode(step.mode);
    return ((step.timeMin <= 0 ? 5 : step.timeMin) / 60.0) * speed;
  }

  double _speedForAiMode(String mode) {
    final m = mode.toLowerCase();
    if (m.contains('metro')) return 22;
    if (m.contains('orange')) return 28;
    if (m.contains('electric')) return 18;
    if (m.contains('speedo') || m.contains('feeder')) return 16;
    if (m.contains('qingqi') || m.contains('van')) return 14;
    if (m.contains('rickshaw')) return 18;
    if (m.contains('bike')) return 25;
    if (m.contains('car')) return 22;
    if (m.contains('walk')) return 5;
    return 16;
  }

  double _estimatedHeadwayForCard(_RouteCard card) {
    if (card.isPrivateCard) return 0;
    final mode = _mainModeForAi(card.steps).toLowerCase();
    if (mode.contains('metro')) return 5;
    if (mode.contains('orange')) return 7;
    if (mode.contains('electric')) return 12;
    if (mode.contains('speedo') || mode.contains('feeder')) return 15;
    if (mode.contains('qingqi') || mode.contains('van')) return 8;
    return 10;
  }

  double _walkTimeForCard(_RouteCard card) {
    var minutes = 0.0;
    for (final step in card.steps) {
      if (step.mode.toLowerCase().contains('walk')) {
        minutes += step.timeMin;
      } else if (step.walkKm > 0) {
        minutes += step.walkKm * 12;
      }
    }
    return minutes;
  }

  _RouteCard _cardFromEngineRoute(
      dynamic route, {
        required String badge,
        required Color badgeColor,
        required IconData badgeIcon,
        required String fallbackTitle,
        required String fallbackSubtitle,
      }) {
    final steps = _stepsFromEngineRoute(route);
    final totalFare = _routeFare(route, steps);
    final totalMin = _routeTime(route, steps);
    final title = _stringField(route, ['title', 'routeTitle', 'name'], fallbackTitle);
    final subtitle = _stringField(route, ['subtitle', 'summary', 'description'], fallbackSubtitle);

    return _RouteCard(
      badge: badge,
      badgeColor: badgeColor,
      badgeIcon: badgeIcon,
      title: title,
      subtitle: subtitle,
      steps: steps.isNotEmpty
          ? _cleanSteps(steps)
          : _fallbackPublicSteps(widget.source, widget.destination),
      totalFare: totalFare,
      totalMin: totalMin,
      rainFriendly: _hasRainFriendlyModes(steps),
    );
  }

  _RouteCard _hybridCardFromLeastWalk(dynamic leastWalkRoute) {
    final src = widget.source.trim().isNotEmpty ? widget.source.trim() : 'Your Location';
    final dst = widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Destination';
    final publicSteps = _stepsFromEngineRoute(leastWalkRoute);

    final firstPublicStop = _findFirstPublicStop(publicSteps, src);
    final filteredPublicSteps = _removeFirstAccessLeg(publicSteps, firstPublicStop);

    final firstLegFare = _estimatePrivateFare(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: filteredPublicSteps.isNotEmpty
          ? filteredPublicSteps.first.fromLatLng?.latitude
          : null,
      toLng: filteredPublicSteps.isNotEmpty
          ? filteredPublicSteps.first.fromLatLng?.longitude
          : null,
      vehicleType: 'Rickshaw',
      fallbackKm: 2.5,
    );

    final firstLegTime = _estimatePrivateMinutes(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: filteredPublicSteps.isNotEmpty
          ? filteredPublicSteps.first.fromLatLng?.latitude
          : null,
      toLng: filteredPublicSteps.isNotEmpty
          ? filteredPublicSteps.first.fromLatLng?.longitude
          : null,
      vehicleType: 'Rickshaw',
      fallbackKm: 2.5,
    );

    final privateFirstLeg = _Step(
      icon: Icons.electric_rickshaw,
      color: const Color(0xFFE74C3C),
      mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
      from: src,
      to: firstPublicStop,
      fareRs: firstLegFare,
      timeMin: firstLegTime,
      fromLatLng: widget.sourceLat != null && widget.sourceLng != null
          ? LatLng(widget.sourceLat!, widget.sourceLng!)
          : null,
      toLatLng: filteredPublicSteps.isNotEmpty
          ? filteredPublicSteps.first.fromLatLng
          : null,
      isPrivate: true,
    );

    final steps = <_Step>[privateFirstLeg, ...filteredPublicSteps];
    final totalFare = steps.fold<int>(0, (sum, s) => sum + s.fareRs);
    final totalTime = steps.fold<int>(0, (sum, s) => sum + s.timeMin);

    return _RouteCard(
      badge: _t('HYBRID', 'ہائبرڈ', 'Hybrid'),
      badgeColor: const Color(0xFF8E44AD),
      badgeIcon: Icons.shuffle_rounded,
      title: _t('Hybrid Route', 'ہائبرڈ روٹ', 'Hybrid Route'),
      subtitle: _t(
        'Private first mile + public transport',
        'پہلا حصہ پرائیویٹ + پھر عوامی ٹرانسپورٹ',
        'Private first mile + public',
      ),
      steps: steps,
      totalFare: totalFare,
      totalMin: totalTime,
      isHybridCard: true,
      rainFriendly: true,
      privatePickup: src,
      privateDrop: firstPublicStop,
    );
  }

  _RouteCard _privateBookingCard(String src, String dst) {
    final vehicle = _privateVehicleByKey(_selectedPrivateVehicle);

    final mode = widget.language == 'Urdu'
        ? vehicle.urName
        : widget.language == 'Roman Urdu'
        ? vehicle.romanName
        : vehicle.enName;

    final fare = _estimatePrivateFare(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: widget.destLat,
      toLng: widget.destLng,
      vehicleType: vehicle.key,
    );

    final time = _estimatePrivateMinutes(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: widget.destLat,
      toLng: widget.destLng,
      vehicleType: vehicle.key,
    );

    return _RouteCard(
      badge: _t('PRIVATE', 'پرائیویٹ', 'Private'),
      badgeColor: const Color(0xFFE74C3C),
      badgeIcon: Icons.bolt,
      title: _t('Private Vehicle', 'پرائیویٹ گاڑی', 'Private Vehicle'),
      subtitle: _t(
        'Book Bike / Car / Rickshaw',
        'بائیک / کار / رکشہ بک کریں',
        'Book Bike / Car / Rickshaw',
      ),
      steps: [
        _Step(
          icon: vehicle.icon,
          color: const Color(0xFFE74C3C),
          mode: mode,
          from: src,
          to: dst,
          fareRs: fare,
          timeMin: time,
          fromLatLng: widget.sourceLat != null && widget.sourceLng != null
              ? LatLng(widget.sourceLat!, widget.sourceLng!)
              : null,
          toLatLng: widget.destLat != null && widget.destLng != null
              ? LatLng(widget.destLat!, widget.destLng!)
              : null,
          isPrivate: true,
        ),
      ],
      totalFare: fare,
      totalMin: time,
      isPrivateCard: true,
      privatePickup: src,
      privateDrop: dst,
    );
  }

  _RouteCard _fallbackPublicCard(String src, String dst) {
    final steps = _fallbackPublicSteps(src, dst);
    return _RouteCard(
      badge: _t('PUBLIC', 'عوامی', 'Public'),
      badgeColor: const Color(0xFF27AE60),
      badgeIcon: Icons.directions_bus_rounded,
      title: _t('Public Transport', 'عوامی ٹرانسپورٹ', 'Public Transport'),
      subtitle: _t(
        'Named offline public route estimate',
        'ناموں کے ساتھ آف لائن عوامی روٹ',
        'Named offline public route',
      ),
      steps: steps,
      totalFare: steps.fold(0, (s, e) => s + e.fareRs),
      totalMin: steps.fold(0, (s, e) => s + e.timeMin),
    );
  }

  _RouteCard _fallbackHybridCard(String src, String dst) {
    final publicSteps = _fallbackPublicSteps(src, dst);
    final firstPublicStop = publicSteps.isNotEmpty
        ? publicSteps.first.to
        : _nearestLikelyPublicHub(src, preferDestination: false);
    final remainingPublicSteps =
    publicSteps.length > 1 ? publicSteps.sublist(1) : publicSteps;

    final privateFare = _estimatePrivateFare(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: null,
      toLng: null,
      vehicleType: 'Rickshaw',
      fallbackKm: 2.5,
    );
    final privateTime = _estimatePrivateMinutes(
      fromLat: widget.sourceLat,
      fromLng: widget.sourceLng,
      toLat: null,
      toLng: null,
      vehicleType: 'Rickshaw',
      fallbackKm: 2.5,
    );

    final steps = [
      _Step(
        icon: Icons.electric_rickshaw,
        color: const Color(0xFFE74C3C),
        mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
        from: src,
        to: firstPublicStop,
        fareRs: privateFare,
        timeMin: privateTime,
        isPrivate: true,
      ),
      ...remainingPublicSteps,
    ];

    return _RouteCard(
      badge: _t('HYBRID', 'ہائبرڈ', 'Hybrid'),
      badgeColor: const Color(0xFF8E44AD),
      badgeIcon: Icons.shuffle_rounded,
      title: _t('Hybrid Route', 'ہائبرڈ روٹ', 'Hybrid Route'),
      subtitle: _t('Private + Public mix', 'پرائیویٹ + عوامی مکس', 'Private + Public'),
      steps: steps,
      totalFare: steps.fold(0, (s, e) => s + e.fareRs),
      totalMin: steps.fold(0, (s, e) => s + e.timeMin),
      isHybridCard: true,
      privatePickup: src,
      privateDrop: firstPublicStop,
    );
  }

  List<_Step> _fallbackPublicSteps(String src, String dst) {
    final source = src.trim().isNotEmpty ? src.trim() : 'Your Location';
    final destination = dst.trim().isNotEmpty ? dst.trim() : 'Destination';
    final accessHub = _nearestLikelyPublicHub(source, preferDestination: false);
    final exitHub = _nearestLikelyPublicHub(destination, preferDestination: true);
    final mainMode = _pickCrossCityMode(source, destination, accessHub, exitHub);

    final steps = <_Step>[];

    if (_n(source) != _n(accessHub)) {
      steps.add(_Step(
        icon: Icons.electric_rickshaw,
        color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van',
        from: source,
        to: accessHub,
        fareRs: 40,
        timeMin: 10,
      ));
    }

    if (_n(accessHub) != _n(exitHub)) {
      steps.add(_Step(
        icon: _modeIcons[mainMode] ?? Icons.directions_bus_rounded,
        color: _modeColors[mainMode] ?? const Color(0xFF27AE60),
        mode: mainMode,
        from: accessHub,
        to: exitHub,
        fareRs: _fareForPublicMode(mainMode),
        timeMin: _timeForPublicMode(mainMode, source, destination),
      ));
    }

    if (_n(exitHub) != _n(destination)) {
      final lastMode = _lastMileMode(destination);
      steps.add(_Step(
        icon: _modeIcons[lastMode] ?? Icons.directions_walk_rounded,
        color: _modeColors[lastMode] ?? const Color(0xFF95A5A6),
        mode: lastMode,
        from: exitHub,
        to: destination,
        fareRs: lastMode == 'Walk' ? 0 : 40,
        timeMin: lastMode == 'Walk' ? 8 : 10,
      ));
    }

    if (steps.isEmpty) {
      steps.add(_Step(
        icon: Icons.directions_walk_rounded,
        color: const Color(0xFF95A5A6),
        mode: 'Walk',
        from: source,
        to: destination,
        fareRs: 0,
        timeMin: 8,
      ));
    }

    return steps;
  }

  String _nearestLikelyPublicHub(String name, {required bool preferDestination}) {
    final q = name.toLowerCase();
    if (q.contains('gpo')) return 'GPO Station';
    if (q.contains('anarkali') || q.contains('mall') || q.contains('lakshmi'))
      return 'Anarkali';
    if (q.contains('railway') || q.contains('haji camp'))
      return 'Lahore Railway Station';
    if (q.contains('gulberg') ||
        q.contains('liberty') ||
        q.contains('main boulevard')) return 'Kalma Chowk';
    if (q.contains('ali town') ||
        q.contains('thokar') ||
        q.contains('bahria') ||
        q.contains('valencia') ||
        q.contains('wapda')) return 'Ali Town Terminal';
    if (q.contains('iqbal') ||
        q.contains('awan') ||
        q.contains('sabzazar') ||
        q.contains('wahdat')) return 'Awan Town';
    if (q.contains('johar') || q.contains('emporium') || q.contains('expo'))
      return 'Thokar Niaz Baig';
    if (q.contains('model') || q.contains('faisal') || q.contains('township'))
      return 'Model Town';
    if (q.contains('shahdara') || q.contains('badami') || q.contains('azadi'))
      return 'Shahdara Terminal';
    if (q.contains('dera') ||
        q.contains('baghbanpura') ||
        q.contains('shalamar')) return 'Dera Gujran Terminal';
    if (q.contains('airport') || q.contains('cantt') || q.contains('dha'))
      return 'Kalma Chowk';
    return preferDestination ? 'Kalma Chowk' : 'MAO College';
  }

  String _pickCrossCityMode(
      String source, String destination, String fromHub, String toHub) {
    final joined =
        '${source.toLowerCase()} ${destination.toLowerCase()} ${fromHub.toLowerCase()} ${toHub.toLowerCase()}';
    if (joined.contains('gpo') ||
        joined.contains('anarkali') ||
        joined.contains('ali town') ||
        joined.contains('dera gujran') ||
        joined.contains('awan town')) {
      return 'Orange Line';
    }
    if (joined.contains('kalma') ||
        joined.contains('model town') ||
        joined.contains('shahdara') ||
        joined.contains('gajjumata')) {
      return 'Metro Bus';
    }
    if (joined.contains('airport') ||
        joined.contains('raiwind') ||
        joined.contains('electric')) return 'Electric Bus';
    return 'Speedo Bus';
  }

  String _lastMileMode(String destination) {
    final q = destination.toLowerCase();
    if (q.contains('gulberg') ||
        q.contains('johar') ||
        q.contains('iqbal') ||
        q.contains('dha') ||
        q.contains('bahria')) return 'Qingqi/Van';
    return 'Walk';
  }

  int _fareForPublicMode(String mode) {
    final m = _normalizeMode(mode);
    if (m == 'Walk') return 0;
    if (m == 'Metro Bus') return 30;
    if (m == 'Orange Line') return 45;
    if (m == 'Electric Bus') return 50;
    if (m == 'Qingqi/Van') return 40;
    return 20;
  }

  int _timeForPublicMode(String mode, String source, String destination) {
    final m = _normalizeMode(mode);
    if (m == 'Orange Line') return 24;
    if (m == 'Metro Bus') return 26;
    if (m == 'Electric Bus') return 32;
    if (m == 'Speedo Bus') return 30;
    if (m == 'Feeder Bus') return 28;
    if (m == 'Qingqi/Van') return 10;
    return 8;
  }

  // ══════════════════════════════════════════════════════════════════
  //  ROUTE RANKING + CLEANING HELPERS
  // ══════════════════════════════════════════════════════════════════

  bool _isUsablePublicEngineRoute(dynamic route) {
    final steps = _stepsFromEngineRoute(route);
    if (steps.isEmpty) return false;
    return steps.every((s) {
      final mode = _normalizeMode(s.mode);
      final privateMode = mode == 'Car' ||
          mode == 'Bike' ||
          mode == 'Rickshaw' ||
          mode.toLowerCase().contains('private');
      return !privateMode && !_isGenericPlace(s.from) && !_isGenericPlace(s.to);
    });
  }

  dynamic _bestRouteBy(List<dynamic> routes, _RouteSort sort) {
    if (routes.isEmpty) return null;
    final copy = List<dynamic>.from(routes);
    copy.sort((a, b) => _routeScore(a, sort).compareTo(_routeScore(b, sort)));
    return copy.first;
  }

  double _routeScore(dynamic route, _RouteSort sort) {
    final steps = _stepsFromEngineRoute(route);
    final fare = _routeFare(route, steps);
    final time = _routeTime(route, steps);
    final walk = _routeWalk(route, steps);
    switch (sort) {
      case _RouteSort.cheapest:
        return fare * 1000 + time * 5 + walk * 100;
      case _RouteSort.fastest:
        return time * 1000 + fare * 2 + walk * 100;
      case _RouteSort.leastWalk:
        return walk * 10000 + time * 10 + fare;
    }
  }

  double _routeWalk(dynamic route, List<_Step> steps) {
    try {
      final v = _readField(route, 'totalWalkKm');
      if (v is num) return v.toDouble();
      final parsed = double.tryParse(v.toString());
      if (parsed != null) return parsed;
    } catch (_) {}
    return steps.fold<double>(0.0, (sum, s) => sum + s.walkKm);
  }

  List<_Step> _cleanSteps(List<_Step> steps) {
    return steps.map((s) {
      final from = _isGenericPlace(s.from)
          ? _nearestLikelyPublicHub(widget.source, preferDestination: false)
          : s.from;
      final to = _isGenericPlace(s.to)
          ? _nearestLikelyPublicHub(widget.destination, preferDestination: true)
          : s.to;
      return _Step(
        icon: s.icon,
        color: s.color,
        mode: s.mode,
        from: from,
        to: to,
        fareRs: s.fareRs,
        timeMin: s.timeMin,
        walkKm: s.walkKm,
        fromLatLng: s.fromLatLng,
        toLatLng: s.toLatLng,
        intermediateStops: s.intermediateStops
            .where((x) => !_isGenericPlace(x))
            .toList(growable: false),
        isPrivate: s.isPrivate,
      );
    }).toList(growable: false);
  }

  bool _isGenericPlace(String name) {
    final q = _n(name);
    return q.isEmpty ||
        q == 'nearest public stop' ||
        q == 'nearest metro stop' ||
        q == 'closest stop' ||
        q == 'closest stop to dest' ||
        q == 'main public transport hub' ||
        q == 'destination public transport hub' ||
        q == 'station' ||
        q == 'stop';
  }

  // ══════════════════════════════════════════════════════════════════
  //  PRIVATE FARE / TIME HELPERS
  // ══════════════════════════════════════════════════════════════════

  _PrivateVehicle _privateVehicleByKey(String key) {
    return _kPrivateVehicles.firstWhere(
          (v) => _n(v.key) == _n(key),
      orElse: () => _kPrivateVehicles.firstWhere((v) => v.key == 'Car'),
    );
  }

  double _estimatePrivateDistanceKm({
    required double? fromLat,
    required double? fromLng,
    required double? toLat,
    required double? toLng,
    double fallbackKm = 7.0,
  }) {
    if (fromLat != null && fromLng != null && toLat != null && toLng != null) {
      final distance = const Distance().as(
        LengthUnit.Kilometer,
        LatLng(fromLat, fromLng),
        LatLng(toLat, toLng),
      );
      if (distance.isFinite && distance > 0) {
        return (distance * 1.25).clamp(1.0, 80.0);
      }
    }
    return fallbackKm.clamp(1.0, 80.0);
  }

  int _estimatePrivateFare({
    required double? fromLat,
    required double? fromLng,
    required double? toLat,
    required double? toLng,
    required String vehicleType,
    double fallbackKm = 7.0,
  }) {
    final vehicle = _privateVehicleByKey(vehicleType);
    final km = _estimatePrivateDistanceKm(
      fromLat: fromLat,
      fromLng: fromLng,
      toLat: toLat,
      toLng: toLng,
      fallbackKm: fallbackKm,
    );
    final minutes = vehicle.estimateMinutes(km);
    return vehicle.calculateSmartFare(km, minutes);
  }

  int _estimatePrivateMinutes({
    required double? fromLat,
    required double? fromLng,
    required double? toLat,
    required double? toLng,
    required String vehicleType,
    double fallbackKm = 7.0,
  }) {
    final vehicle = _privateVehicleByKey(vehicleType);
    final km = _estimatePrivateDistanceKm(
      fromLat: fromLat,
      fromLng: fromLng,
      toLat: toLat,
      toLng: toLng,
      fallbackKm: fallbackKm,
    );
    return vehicle.estimateMinutes(km);
  }

  // ══════════════════════════════════════════════════════════════════
  //  ENGINE ROUTE CONVERTERS
  // ══════════════════════════════════════════════════════════════════

  List<_Step> _stepsFromEngineRoute(dynamic route) {
    final List<dynamic> legs = _listField(route, ['legs', 'steps', 'routeLegs']);

    return legs.map((leg) {
      final mode =
      _normalizeMode(_stringField(leg, ['mode', 'transportMode', 'type'], 'Walk'));
      final from =
      _stringField(leg, ['fromName', 'from', 'source', 'startName'], 'Start');
      final to =
      _stringField(leg, ['toName', 'to', 'destination', 'endName'], 'End');
      final fare = _intField(
          leg, ['fareRs', 'fare', 'cost', 'price'], mode == 'Walk' ? 0 : 30);
      final time =
      _intField(leg, ['timeMinutes', 'timeMin', 'minutes', 'durationMin'], 8);
      final icon = _iconFromLeg(leg, mode);
      final color = _colorFromLeg(leg, mode);
      final fromLatLng = _latLngFromLeg(leg, ['fromLatLng', 'startLatLng']);
      final toLatLng = _latLngFromLeg(leg, ['toLatLng', 'endLatLng']);
      final intermediateStops =
      _stringListField(leg, ['intermediateStops', 'stops']);
      // ✅ FIXED: _doubleField is now a proper class method
      final walkKm =
      _doubleField(leg, ['walkKm', 'walkDistanceKm', 'walkingKm'], 0.0);

      return _Step(
        icon: icon,
        color: color,
        mode: mode,
        from: from,
        to: to,
        fareRs: fare,
        timeMin: time,
        walkKm: walkKm, // ✅ FIXED: walkKm correctly passed to _Step
        fromLatLng: fromLatLng,
        toLatLng: toLatLng,
        intermediateStops: intermediateStops,
      );
    }).toList();
  }

  int _routeFare(dynamic route, List<_Step> steps) {
    final direct =
    _intField(route, ['totalFare', 'fare', 'totalFareRs', 'price'], -1);
    if (direct >= 0) return direct;
    return steps.fold<int>(0, (sum, s) => sum + s.fareRs);
  }

  int _routeTime(dynamic route, List<_Step> steps) {
    final direct = _intField(
        route, ['totalMinutes', 'totalMin', 'timeMinutes', 'durationMin'], -1);
    if (direct >= 0) return direct;
    return steps.fold<int>(0, (sum, s) => sum + s.timeMin);
  }

  String _findFirstPublicStop(List<_Step> steps, String fallback) {
    for (final s in steps) {
      final m = _normalizeMode(s.mode);
      if (m != 'Walk' &&
          m != 'Qingqi/Van' &&
          !m.toLowerCase().contains('private')) {
        if (s.from.trim().isNotEmpty && _n(s.from) != _n(widget.source))
          return s.from;
        if (s.to.trim().isNotEmpty) return s.to;
      }
    }
    if (steps.isNotEmpty && steps.first.to.trim().isNotEmpty)
      return steps.first.to;
    return fallback;
  }

  List<_Step> _removeFirstAccessLeg(
      List<_Step> steps, String firstPublicStop) {
    if (steps.isEmpty) return [];

    final filtered = <_Step>[];
    var skippedAccess = false;

    for (final s in steps) {
      final m = _normalizeMode(s.mode);
      final isAccess = !skippedAccess &&
          (m == 'Walk' ||
              m == 'Qingqi/Van' ||
              m.toLowerCase().contains('private')) &&
          (_n(s.to) == _n(firstPublicStop) ||
              _n(s.from) == _n(widget.source));

      if (isAccess) {
        skippedAccess = true;
        continue;
      }
      filtered.add(s);
    }

    return filtered.isNotEmpty ? filtered : steps;
  }

  bool _hasRainFriendlyModes(List<_Step> steps) {
    return steps.any((s) {
      final m = _normalizeMode(s.mode);
      return m == 'Metro Bus' ||
          m == 'Orange Line' ||
          m == 'Electric Bus' ||
          m == 'Feeder Bus';
    });
  }

  String _normalizeMode(String mode) {
    final m = mode.trim().toLowerCase();
    if (m.contains('metro')) return 'Metro Bus';
    if (m.contains('orange')) return 'Orange Line';
    if (m.contains('electric')) return 'Electric Bus';
    if (m.contains('feeder')) return 'Feeder Bus';
    if (m.contains('speedo')) return 'Speedo Bus';
    if (m.contains('qingqi') || m.contains('chingchi') || m.contains('van'))
      return 'Qingqi/Van';
    if (m.contains('walk')) return 'Walk';
    if (m.contains('rickshaw')) return 'Rickshaw';
    if (m.contains('bike') || m.contains('motorcycle')) return 'Bike';
    if (m.contains('car')) return 'Car';
    return mode.trim().isNotEmpty ? mode.trim() : 'Walk';
  }

  IconData _iconFromLeg(dynamic leg, String mode) {
    try {
      final v = leg.icon;
      if (v is IconData) return v;
    } catch (_) {}
    return _modeIcons[mode] ?? Icons.directions_bus_rounded;
  }

  Color _colorFromLeg(dynamic leg, String mode) {
    try {
      final v = leg.color;
      if (v is Color) return v;
    } catch (_) {}
    return _modeColors[mode] ?? _orange;
  }

  String _stringField(dynamic obj, List<String> fields, String fallback) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v != null && v.toString().trim().isNotEmpty)
          return v.toString().trim();
      } catch (_) {}
    }
    return fallback;
  }

  int _intField(dynamic obj, List<String> fields, int fallback) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v is int) return v;
        if (v is double) return v.round();
        if (v is num) return v.toInt();
        final parsed = int.tryParse(v.toString());
        if (parsed != null) return parsed;
      } catch (_) {}
    }
    return fallback;
  }

  // ✅ FIXED: _doubleField is now a proper class method (not nested inside lambda)
  double _doubleField(dynamic obj, List<String> fields, double fallback) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v is double) return v;
        if (v is int) return v.toDouble();
        if (v is num) return v.toDouble();
        final parsed = double.tryParse(v.toString());
        if (parsed != null) return parsed;
      } catch (_) {}
    }
    return fallback;
  }

  List<dynamic> _listField(dynamic obj, List<String> fields) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v is List) return v;
      } catch (_) {}
    }
    return [];
  }

  List<String> _stringListField(dynamic obj, List<String> fields) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v is List) return v.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return const [];
  }

  LatLng? _latLngFromLeg(dynamic obj, List<String> fields) {
    for (final f in fields) {
      try {
        final v = _readField(obj, f);
        if (v is LatLng) return v;
      } catch (_) {}
    }
    return null;
  }

  dynamic _readField(dynamic obj, String field) {
    if (obj is Map) return obj[field];

    switch (field) {
      case 'legs':
        return obj.legs;
      case 'steps':
        return obj.steps;
      case 'routeLegs':
        return obj.routeLegs;
      case 'title':
        return obj.title;
      case 'routeTitle':
        return obj.routeTitle;
      case 'name':
        return obj.name;
      case 'subtitle':
        return obj.subtitle;
      case 'summary':
        return obj.summary;
      case 'description':
        return obj.description;
      case 'totalFare':
        return obj.totalFare;
      case 'fare':
        return obj.fare;
      case 'totalFareRs':
        return obj.totalFareRs;
      case 'price':
        return obj.price;
      case 'totalMinutes':
        return obj.totalMinutes;
      case 'totalMin':
        return obj.totalMin;
      case 'timeMinutes':
        return obj.timeMinutes;
      case 'durationMin':
        return obj.durationMin;
      case 'totalWalkKm':
        return obj.totalWalkKm;
      case 'mode':
        return obj.mode;
      case 'transportMode':
        return obj.transportMode;
      case 'type':
        return obj.type;
      case 'fromName':
        return obj.fromName;
      case 'from':
        return obj.from;
      case 'source':
        return obj.source;
      case 'startName':
        return obj.startName;
      case 'toName':
        return obj.toName;
      case 'to':
        return obj.to;
      case 'destination':
        return obj.destination;
      case 'endName':
        return obj.endName;
      case 'fareRs':
        return obj.fareRs;
      case 'cost':
        return obj.cost;
      case 'timeMin':
        return obj.timeMin;
      case 'minutes':
        return obj.minutes;
      case 'fromLatLng':
        return obj.fromLatLng;
      case 'startLatLng':
        return obj.startLatLng;
      case 'toLatLng':
        return obj.toLatLng;
      case 'endLatLng':
        return obj.endLatLng;
      case 'intermediateStops':
        return obj.intermediateStops;
      case 'stops':
        return obj.stops;
      case 'walkKm':
        return obj.walkKm;
      case 'walkDistanceKm':
        return obj.walkDistanceKm;
      case 'walkingKm':
        return obj.walkingKm;
    }
    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════════════════════════════════

  static String _n(String s) {
    return s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  String _t(String en, String ur, String ro) {
    if (widget.language == 'Urdu') return ur;
    if (widget.language == 'Roman Urdu') return ro;
    return en;
  }

  List<TripStep> _toTripSteps(List<_Step> steps) {
    return steps.map((s) {
      return TripStep(
        mode: s.mode,
        from: s.from,
        to: s.to,
        color: s.color,
        icon: s.icon,
        fareRs: s.fareRs,
        timeMin: s.timeMin,
        fromLatLng: s.fromLatLng,
        toLatLng: s.toLatLng,
        intermediateStops: s.intermediateStops,
      );
    }).toList();
  }

  void _openPublicRoutes() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicTransportRoutesScreen(
          language: widget.language,
          source: widget.source,
          destination: widget.destination,
          sourceLat: widget.sourceLat,
          sourceLng: widget.sourceLng,
          destLat: widget.destLat,
          destLng: widget.destLng,
        ),
      ),
    );
  }

  void _openPrivateBooking({
    required String pickup,
    required String drop,
    String? vehicleType,
    int? initialFareRs,
    int? initialTimeMin,
    double? initialDistanceKm,
    LatLng? pickupLatLng,
    LatLng? dropLatLng,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PrivateTransportBookingScreen(
          language: widget.language,
          initialPickup: pickup,
          initialDrop: drop,
          initialPickupLat: pickupLatLng?.latitude,
          initialPickupLng: pickupLatLng?.longitude,
          initialDropLat: dropLatLng?.latitude,
          initialDropLng: dropLatLng?.longitude,
          initialVehicleType: vehicleType ?? _selectedPrivateVehicle,
          initialFareRs: initialFareRs,
          initialTimeMin: initialTimeMin,
          initialDistanceKm: initialDistanceKm,
        ),
      ),
    );
  }

  void _openTrip(_RouteCard r) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OurTripScreen(
          modeTitle: r.title,
          icons: _stepEmojis(r.steps),
          price: 'PKR ${r.totalFare}',
          time: r.timeStr,
          language: widget.language,
          source: widget.source,
          destination: widget.destination,
          sourceLat: widget.sourceLat,
          sourceLng: widget.sourceLng,
          destLat: widget.destLat,
          destLng: widget.destLng,
          mode: r.badge,
          tripSteps: _toTripSteps(r.steps),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD UI
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.07,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                if (_loading)
                  const Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                          color: _orange, strokeWidth: 2.5),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      color: _orange,
                      backgroundColor: _card,
                      onRefresh: _buildRoutes,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics()),
                        children: [
                          _routeBanner(),
                          const SizedBox(height: 14),
                          ..._cards.asMap().entries.map((e) {
                            final delay = e.key * 0.2;
                            return AnimatedBuilder(
                              animation: _anim,
                              builder: (_, child) {
                                final denominator =
                                (1.0 - delay).clamp(0.01, 1.0);
                                final p =
                                ((_anim.value - delay).clamp(0.0, 1.0) /
                                    denominator)
                                    .clamp(0.0, 1.0);
                                return Transform.translate(
                                  offset: Offset(0, 40 * (1 - p)),
                                  child: Opacity(opacity: p, child: child),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: e.value.isPrivateCard
                                    ? _privateCard(e.value)
                                    : e.value.isHybridCard
                                    ? _hybridCard(e.value)
                                    : _routeCard(e.value),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _card,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: (_screenDark ? const Color(0xFF252525) : Colors.white),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _screenBorder),
              ),
              child: Icon(Icons.arrow_back_ios_new,
                  color: _screenDark
                      ? Colors.white
                      : const Color(0xFF111111),
                  size: 16),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Route Results', 'روٹ کے نتائج', 'Route Results'),
                  style: TextStyle(
                      color: _screenTextPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
                if (widget.source.isNotEmpty)
                  Text(
                    '${widget.source} → ${widget.destination}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                    TextStyle(color: _screenTextSecondary, fontSize: 11),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _orange.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _orange.withOpacity(0.4)),
            ),
            child: Text(
              _t('3 Routes', '3 روٹ', '3 Routes'),
              style: const TextStyle(
                  color: _orange, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _routeBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.my_location_rounded,
                        color: Color(0xFF27AE60), size: 14),
                    const SizedBox(width: 5),
                    Text(
                      _t('From', 'روانگی', 'From'),
                      style: const TextStyle(
                          color: Color(0xFF27AE60),
                          fontSize: 10,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.source.isNotEmpty ? widget.source : '—',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: _screenTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child:
            Icon(Icons.arrow_forward_rounded, color: _orange, size: 20),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      _t('To', 'منزل', 'To'),
                      style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.location_on_rounded,
                        color: Colors.redAccent, size: 14),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.destination.isNotEmpty ? widget.destination : '—',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      color: _screenTextPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _routeCard(_RouteCard r) {
    return _baseCard(
      r,
      extraBody: const SizedBox.shrink(),
      buttonLabel:
      _t('VIEW PUBLIC ROUTES', 'عوامی روٹس دیکھیں', 'Public Routes Dekhein'),
      onButtonTap: _openPublicRoutes,
      secondaryButtonLabel:
      _t('START BEST TRIP', 'بہترین سفر شروع کریں', 'Best Trip Shuru'),
      onSecondaryTap: () => _openTrip(r),
    );
  }

  Widget _hybridCard(_RouteCard r) {
    return _baseCard(
      r,
      extraBody: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1324),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: r.badgeColor.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: r.badgeColor, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _t(
                    'Book private first-mile ride, then continue public route.',
                    'پہلے پرائیویٹ رائیڈ بک کریں، پھر عوامی روٹ جاری رکھیں۔',
                    'Pehle private ride, phir public route.',
                  ),
                  style: TextStyle(
                      color: r.badgeColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
      buttonLabel: _t('BOOK PRIVATE FIRST LEG', 'پہلا پرائیویٹ حصہ بک کریں',
          'Private First Leg Book'),
      onButtonTap: () {
        final privateStep = r.steps.firstWhere(
              (s) => s.isPrivate,
          orElse: () => r.steps.isNotEmpty
              ? r.steps.first
              : _Step(
            icon: Icons.electric_rickshaw,
            color: const Color(0xFFE74C3C),
            mode: 'Rickshaw',
            from: r.privatePickup ?? widget.source,
            to: r.privateDrop ?? widget.destination,
            fareRs: 0,
            timeMin: 0,
          ),
        );
        _openPrivateBooking(
          pickup: r.privatePickup ?? widget.source,
          drop: r.privateDrop ??
              (r.steps.isNotEmpty ? r.steps.first.to : widget.destination),
          vehicleType: 'Rickshaw',
          initialFareRs: privateStep.fareRs,
          initialTimeMin: privateStep.timeMin,
          initialDistanceKm: _estimateStepDistanceKm(privateStep),
          pickupLatLng: privateStep.fromLatLng,
          dropLatLng: privateStep.toLatLng,
        );
      },
      secondaryButtonLabel:
      _t('VIEW FULL TRIP', 'پورا سفر دیکھیں', 'Full Trip Dekhein'),
      onSecondaryTap: () => _openTrip(r),
    );
  }

  Widget _privateCard(_RouteCard r) {
    final isBike = _selectedPrivateVehicle == 'Bike';
    final isCar = _selectedPrivateVehicle == 'Car';
    final isRickshaw = _selectedPrivateVehicle == 'Rickshaw';

    final src =
    widget.source.trim().isNotEmpty ? widget.source.trim() : 'Your Location';
    final dst = widget.destination.trim().isNotEmpty
        ? widget.destination.trim()
        : 'Destination';

    final updated = _privateBookingCard(src, dst);

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE74C3C).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(updated),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                _toggleBtn('Bike', Icons.motorcycle, isBike),
                const SizedBox(width: 10),
                _toggleBtn('Car', Icons.directions_car, isCar),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                _toggleBtn('Rickshaw', Icons.electric_rickshaw, isRickshaw),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _stepRow(updated.steps.first, isLast: true, isFirst: true),
          ),
          _privateSafetyWarning(),
          _summaryRow(updated),
          _startBtn(
            const Color(0xFFE74C3C),
            _t('BOOK NOW', 'بک کریں', 'Book Now'),
            onTap: () => _openPrivateBooking(
              pickup: updated.privatePickup ?? src,
              drop: updated.privateDrop ?? dst,
              vehicleType: _selectedPrivateVehicle,
              initialFareRs: updated.totalFare,
              initialTimeMin: updated.totalMin,
              initialDistanceKm: _estimateStepDistanceKm(updated.steps.first),
              pickupLatLng: updated.steps.first.fromLatLng,
              dropLatLng: updated.steps.first.toLatLng,
            ),
          ),
        ],
      ),
    );
  }

  Widget _baseCard(
      _RouteCard r, {
        required Widget extraBody,
        required String buttonLabel,
        required VoidCallback onButtonTap,
        String? secondaryButtonLabel,
        VoidCallback? onSecondaryTap,
      }) {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
              color: r.badgeColor.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(r),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              children: r.steps.asMap().entries.map((e) {
                return _stepRow(
                  e.value,
                  isLast: e.key == r.steps.length - 1,
                  isFirst: e.key == 0,
                );
              }).toList(),
            ),
          ),
          if (_isRainNow && r.rainFriendly) _rainBadge(),
          if (r.badge.toLowerCase().contains('shield')) _aiShieldRouteBadge(r),
          _rushBadge(r),
          extraBody,
          if (r.aiFareRs != null && r.aiTimeMin != null) _aiPredictionBadge(r),
          _summaryRow(r),
          if (secondaryButtonLabel == null)
            _startBtn(r.badgeColor, buttonLabel, onTap: onButtonTap)
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _button(r.badgeColor, buttonLabel, onButtonTap),
                  const SizedBox(height: 10),
                  _outlineButton(
                      r.badgeColor, secondaryButtonLabel, onSecondaryTap ?? () {}),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cardHeader(_RouteCard r) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: r.badgeColor.withOpacity(0.07),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
                color: r.badgeColor, borderRadius: BorderRadius.circular(8)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(r.badgeIcon, color: Colors.white, size: 12),
                const SizedBox(width: 4),
                Text(r.badge,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.title,
                    style: TextStyle(
                        color: _screenTextPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                Text(r.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _screenTextSecondary, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('PKR ${r.totalFare}',
                  style: TextStyle(
                      color: r.badgeColor,
                      fontSize: 20,
                      fontWeight: FontWeight.w900)),
              Text(r.timeStr,
                  style:
                  TextStyle(color: _screenTextSecondary, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toggleBtn(String label, IconData icon, bool selected) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedPrivateVehicle = label;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? (_screenDark ? Colors.white : _orange.withOpacity(0.12))
                : (_screenDark ? const Color(0xFF252525) : Colors.white),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? _orange : _screenBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  color: selected
                      ? (_screenDark ? Colors.black : _orange)
                      : (_screenDark ? Colors.white70 : Colors.black87),
                  size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? (_screenDark ? Colors.black : _orange)
                      : (_screenDark ? Colors.white70 : Colors.black87),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepRow(_Step s, {required bool isLast, bool isFirst = false}) {
    final isFree = s.fareRs == 0;
    final showColor = s.isPrivate ? const Color(0xFFE74C3C) : s.color;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: showColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: showColor.withOpacity(0.4)),
                  ),
                  child: Icon(s.icon, color: showColor, size: 18),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: _border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 8 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                s.mode,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: showColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (s.isPrivate) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE74C3C).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                      color: const Color(0xFFE74C3C)
                                          .withOpacity(0.3)),
                                ),
                                child: Text(
                                  _t('PRIVATE', 'پرائیویٹ', 'Private'),
                                  style: const TextStyle(
                                      color: Color(0xFFE74C3C),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isFirst)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF27AE60).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color:
                                const Color(0xFF27AE60).withOpacity(0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                      color: Color(0xFF27AE60),
                                      shape: BoxShape.circle)),
                              const SizedBox(width: 4),
                              Text(
                                _t('You are here', 'آپ یہاں ہیں',
                                    'Aap yahan hain'),
                                style: const TextStyle(
                                    color: Color(0xFF27AE60),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isFree
                                ? const Color(0xFF27AE60)
                                : showColor)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isFree
                                ? _t('FREE', 'مفت', 'Free')
                                : 'PKR ${s.fareRs}',
                            style: TextStyle(
                              color: isFree
                                  ? const Color(0xFF27AE60)
                                  : showColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.from}  →  ${s.to}',
                    style:
                    TextStyle(color: _screenTextPrimary, fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.access_time, color: _grey, size: 12),
                      const SizedBox(width: 4),
                      Text('${s.timeMin} min',
                          style: TextStyle(
                              color: _screenTextSecondary, fontSize: 11)),
                      if (s.intermediateStops.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        const Icon(Icons.alt_route_rounded,
                            color: _grey, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          '${s.intermediateStops.length} ${_t('stops', 'اسٹاپس', 'stops')}',
                          style: TextStyle(
                              color: _screenTextSecondary, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }



  Widget _aiShieldRouteBadge(_RouteCard route) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD700).withOpacity(_screenDark ? 0.15 : 0.18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFD700).withOpacity(0.65)),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_user_rounded, color: Color(0xFFFFD700), size: 17),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _t('AI Shield: night/rain safe route priority enabled', 'AI Shield: raat/barish safe route priority enabled', 'AI Shield: night/rain safe route priority enabled'),
                style: TextStyle(color: _screenDark ? const Color(0xFFFFE680) : const Color(0xFF7A5A00), fontSize: 12, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _privateSafetyWarning() {
    final hour = DateTime.now().hour;
    final isNight = hour >= 20 || hour <= 5;
    final risky = _selectedPrivateVehicle == 'Bike' || _selectedPrivateVehicle == 'Rickshaw';
    if (!isNight && !_isRainNow) return const SizedBox.shrink();
    final msg = _isRainNow && risky
        ? 'Rain safety: Bike/Rickshaw avoid karein. Car ya AI Shield route safer hai.'
        : isNight && risky
        ? 'Night safety: Bike/Rickshaw low-light corridors par recommended nahi. Car ya AI Shield route choose karein.'
        : 'AI Shield: share trip location and stay on main roads.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(_screenDark ? 0.12 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.redAccent.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 17),
            const SizedBox(width: 8),
            Expanded(child: Text(msg, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800, fontSize: 11, height: 1.3))),
          ],
        ),
      ),
    );
  }

  Widget _rushBadge(_RouteCard route) {
    final rush = RushPredictorService.predictRush(
      mode: _mainModeForAi(route.steps),
      source: widget.source,
      destination: widget.destination,
      timeMinutes: route.totalMin,
      fareRs: route.totalFare,
      walkKm: _walkKmForCard(route),
      isRain: _isRainNow,
      routeText: route.steps.map((s) => '${s.mode} ${s.from} ${s.to}').join(' '),
    );

    final color = rush.level == 'High'
        ? const Color(0xFFE74C3C)
        : rush.level == 'Moderate'
        ? const Color(0xFFE28A2B)
        : const Color(0xFF27AE60);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: color.withOpacity(_screenDark ? 0.12 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Icon(
              rush.shouldAvoid ? Icons.warning_amber_rounded : Icons.groups_2_rounded,
              color: color,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Rush ${rush.rushPercent}% • ${rush.level} — ${rush.message}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _walkKmForCard(_RouteCard route) {
    var walk = 0.0;
    for (final s in route.steps) {
      if (s.walkKm > 0) {
        walk += s.walkKm;
      } else if (s.mode.toLowerCase().contains('walk') && s.timeMin > 0) {
        walk += s.timeMin / 12.0;
      }
    }
    return walk;
  }

  Widget _rainBadge() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1F2D),
          borderRadius: BorderRadius.circular(10),
          border:
          Border.all(color: Colors.lightBlueAccent.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.umbrella, color: Colors.lightBlueAccent, size: 16),
            const SizedBox(width: 8),
            Text(
              _t('Rain friendly route ☔', 'بارش میں بہتر ☔',
                  'Barish mein behtar ☔'),
              style: const TextStyle(
                  color: Colors.lightBlueAccent, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiPredictionBadge(_RouteCard r) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: r.badgeColor.withOpacity(_screenDark ? 0.10 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: r.badgeColor.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.verified_rounded, color: r.badgeColor, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                r.isPrivateCard || r.steps.any((s) => s.isPrivate)
                    ? '${_t('Smart check', 'سمارٹ چیک', 'Smart Check')}: ${_t('booking fare verified', 'بکنگ کرایہ verified', 'booking fare verified')} • ${r.aiTimeStr}'
                    : '${_t('Smart check', 'سمارٹ چیک', 'Smart Check')}: ${_t('route fare verified', 'روٹ کرایہ verified', 'route fare verified')} • ${r.aiTimeStr}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: r.badgeColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              r.aiFromModel ? 'TFLite' : 'Safe',
              style: TextStyle(
                color: _screenTextSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(_RouteCard r) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0D0D0D),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _screenBorder),
        ),
        child: Row(
          children: [
            _sumCell(Icons.receipt_long_outlined, 'PKR ${r.totalFare}',
                _t('Fare', 'کرایہ', 'Kiraya'), r.badgeColor),
            _vDiv(),
            _sumCell(Icons.access_time_outlined, r.timeStr,
                _t('Time', 'وقت', 'Waqt'), const Color(0xFF3498DB)),
            _vDiv(),
            _sumCell(
                Icons.format_list_numbered_outlined,
                '${r.steps.length} ${_t('steps', 'مراحل', 'steps')}',
                _t('Journey', 'سفر', 'Journey'),
                const Color(0xFF9B59B6)),
          ],
        ),
      ),
    );
  }

  Widget _sumCell(IconData icon, String val, String lbl, Color c) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: c, size: 15),
          const SizedBox(height: 3),
          Text(
            val,
            overflow: TextOverflow.ellipsis,
            style:
            TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          Text(lbl,
              style: TextStyle(color: _screenTextSecondary, fontSize: 9)),
        ],
      ),
    );
  }

  Widget _vDiv() {
    return Container(
      width: 1,
      height: 28,
      color: _border,
      margin: const EdgeInsets.symmetric(horizontal: 12),
    );
  }

  Widget _startBtn(Color color, String label, {required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: _button(color, label, onTap),
    );
  }

  Widget _button(Color color, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 50,
        decoration: BoxDecoration(
          gradient:
          LinearGradient(colors: [color, color.withOpacity(0.7)]),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.35),
                blurRadius: 12,
                offset: const Offset(0, 4))
          ],
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.navigation_rounded,
                color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: _screenTextPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outlineButton(Color color, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5),
        ),
      ),
    );
  }

  String _stepEmojis(List<_Step> steps) {
    return steps.map((s) {
      if (s.icon == Icons.electric_rickshaw) return '🛺';
      if (s.icon == Icons.directions_bus_rounded) return '🚌';
      if (s.icon == Icons.train_rounded) return '🚆';
      if (s.icon == Icons.directions_bus_filled) return '🚍';
      if (s.icon == Icons.airport_shuttle_rounded) return '🚐';
      if (s.icon == Icons.motorcycle) return '🏍️';
      if (s.icon == Icons.directions_car) return '🚗';
      if (s.icon == Icons.directions_walk ||
          s.icon == Icons.directions_walk_rounded) return '🚶';
      return '🚌';
    }).join(' + ');
  }
}