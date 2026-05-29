// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — hybrid_transport_routes_screen.dart  [COMPLETE UPDATED]
//
//  Place in: lib/screens/hybrid_transport_routes_screen.dart
//
//  ✅ Uses RoutingEngine.findRoutes() for real offline public routes
//  ✅ Builds hybrid cards:
//      1) Private first mile + Public transport
//      2) Public transport + Private last mile
//      3) Direct private ride
//  ✅ Shows both actions clearly:
//      • BOOK RIDE for the private leg
//      • VIEW FULL TRIP for the complete hybrid journey
//  ✅ BOOK RIDE opens PrivateTransportBookingScreen with correct pickup/drop
//  ✅ Passes selected vehicle, fare, time, and distance estimate to booking screen
//  ✅ Private leg is highlighted red in card and OurTripScreen tripSteps
//  ✅ Supports Metro Bus, Orange Line, Electric Bus, Speedo Bus,
//     Feeder Bus, Qingqi/Van, Walk, Sheltered Walk
//  ✅ Passes complete tripSteps to OurTripScreen
//  ✅ Uses optional GPS coordinates when available
// ════════════════════════════════════════════════════════════════════════════

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';

import '../services/routing_engine.dart';
import '../services/ai_prediction_service.dart';
import '../services/weather_service.dart';
import '../services/rush_predictor_service.dart';
import '../services/private_fare_estimator_service.dart';
import 'our_trip_screen.dart';
import 'private_transport_booking_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  INTERNAL MODELS
// ══════════════════════════════════════════════════════════════════════

class _HStep {
  final IconData icon;
  final Color color;
  final String mode;
  final String from;
  final String to;
  final int fareRs;
  final int timeMin;
  final bool isPrivate;
  final LatLng? fromLatLng;
  final LatLng? toLatLng;
  final List<String> intermediateStops;

  const _HStep({
    required this.icon,
    required this.color,
    required this.mode,
    required this.from,
    required this.to,
    required this.fareRs,
    required this.timeMin,
    this.isPrivate = false,
    this.fromLatLng,
    this.toLatLng,
    this.intermediateStops = const [],
  });
}

class _HCard {
  final String badge;
  final Color badgeColor;
  final IconData badgeIcon;
  final String title;
  final String subtitle;
  final List<_HStep> steps;
  final int totalFare;
  final int totalMin;
  final bool rainFriendly;
  final int? aiFareRs;
  final int? aiTimeMin;
  final bool aiFromModel;

  // Private booking information for the BOOK RIDE button.
  final bool canBookPrivateLeg;
  final String bookButtonLabel;
  final String privatePickup;
  final String privateDrop;
  final String privateVehicleType;
  final int privateFareRs;
  final int privateTimeMin;
  final double privateDistanceKm;

  const _HCard({
    required this.badge,
    required this.badgeColor,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.steps,
    required this.totalFare,
    required this.totalMin,
    this.rainFriendly = false,
    this.aiFareRs,
    this.aiTimeMin,
    this.aiFromModel = false,
    this.canBookPrivateLeg = false,
    this.bookButtonLabel = '',
    this.privatePickup = '',
    this.privateDrop = '',
    this.privateVehicleType = 'Rickshaw',
    this.privateFareRs = 0,
    this.privateTimeMin = 0,
    this.privateDistanceKm = 0,
  });

  String get timeStr {
    if (totalMin < 60) return '$totalMin min';
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String get aiTimeStr {
    final value = aiTimeMin;
    if (value == null) return '';
    if (value < 60) return '$value min';
    final h = value ~/ 60;
    final m = value % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}


// ══════════════════════════════════════════════════════════════════════
//  SCREEN
// ══════════════════════════════════════════════════════════════════════

class HybridTransportRoutesScreen extends StatefulWidget {
  final String language;
  final String source;
  final String destination;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;

  const HybridTransportRoutesScreen({
    super.key,
    this.language = 'English',
    required this.source,
    required this.destination,
    this.sourceLat,
    this.sourceLng,
    this.destLat,
    this.destLng,
  });

  @override
  State<HybridTransportRoutesScreen> createState() =>
      _HybridTransportRoutesScreenState();
}

class _HybridTransportRoutesScreenState extends State<HybridTransportRoutesScreen>
    with SingleTickerProviderStateMixin {
  bool _themeDarkMode = false;

  late AnimationController _anim;

  bool _loading = true;
  String? _error;
  bool _isRainNow = false;
  List<_HCard> _cards = [];
  final AiPredictionService _aiService = AiPredictionService.instance;

  Color get _bg => _screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4);
  Color get _card => _screenDark ? const Color(0xFF161616) : Colors.white;
  Color get _border => _screenDark ? const Color(0xFF2A2A2A) : _orange.withOpacity(0.35);
  static const Color _orange = Color(0xFFE28A2B);
  static const Color _teal = Color(0xFF16A085);
  static const Color _grey = Color(0xFF777777);
  static const Color _privateRed = Color(0xFFE74C3C);
  static const Color _green = Color(0xFF27AE60);
  static const Color _blue = Color(0xFF2980B9);
  static const Color _purple = Color(0xFF8E44AD);


  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : const Color(0xFF666666);
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);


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
      duration: const Duration(milliseconds: 750),
    );
    _buildHybridRoutes();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD ROUTES
  // ══════════════════════════════════════════════════════════════════

  Future<void> _buildHybridRoutes() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
      _cards = [];
    });

    try {
      final source = widget.source.trim().isNotEmpty
          ? widget.source.trim()
          : _t('Your Location', 'آپ کی جگہ', 'Aap ki location');
      final destination = widget.destination.trim().isNotEmpty
          ? widget.destination.trim()
          : _t('Destination', 'منزل', 'Manzil');

      List<RouteResult> publicRoutes = const <RouteResult>[];
      try {
        publicRoutes = await RoutingEngine.findRoutes(
          sourceName: source,
          destName: destination,
          sourceLat: widget.sourceLat,
          sourceLon: widget.sourceLng,
          destLat: widget.destLat,
          destLon: widget.destLng,
          weatherMode: false,
        ).timeout(const Duration(seconds: 8));
      } catch (_) {
        // Engine can fail for custom offline places. Hybrid must still
        // build mixed private + public suggestions instead of direct-private only.
        publicRoutes = const <RouteResult>[];
      }

      final cards = <_HCard>[];
      final base = publicRoutes.isNotEmpty
          ? _pickBestPublicBase(publicRoutes)
          : _buildOfflinePublicBaseRoute(source, destination);

      final privateFirst = _buildPrivateFirstCard(base, source, destination);
      if (privateFirst != null) cards.add(privateFirst);

      final privateLast = _buildPrivateLastCard(base, source, destination);
      if (privateLast != null) cards.add(privateLast);

      final privateBoth = _buildPrivateBothSidesCard(base, source, destination);
      if (privateBoth != null) cards.add(privateBoth);

      // Direct private is only a safety fallback, not the main hybrid result.
      if (cards.isEmpty) {
        cards.add(_buildDirectPrivateCard(source, destination));
      }

      final cleanCards = await _applyAiPredictions(cards.take(3).toList());

      if (!mounted) return;
      setState(() {
        _cards = cleanCards;
        _loading = false;
      });
      _anim.forward(from: 0);
    } catch (_) {
      if (!mounted) return;

      final source = widget.source.trim().isNotEmpty ? widget.source.trim() : 'Your Location';
      final destination = widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Destination';

      final base = _buildOfflinePublicBaseRoute(source, destination);
      final fallbackCards = <_HCard>[
        if (_buildPrivateFirstCard(base, source, destination) != null)
          _buildPrivateFirstCard(base, source, destination)!,
        if (_buildPrivateLastCard(base, source, destination) != null)
          _buildPrivateLastCard(base, source, destination)!,
        if (_buildPrivateBothSidesCard(base, source, destination) != null)
          _buildPrivateBothSidesCard(base, source, destination)!,
      ];

      final cleanFallbackCards = await _applyAiPredictions(
        fallbackCards.isNotEmpty
            ? fallbackCards.take(3).toList()
            : [_buildDirectPrivateCard(source, destination)],
      );

      setState(() {
        _loading = false;
        _error = null;
        _cards = cleanFallbackCards;
      });
      _anim.forward(from: 0);
    }
  }

  Future<List<_HCard>> _applyAiPredictions(List<_HCard> cards) async {
    try {
      await _aiService.loadModels();
      final weatherInfo = await WeatherService.fetchLahore();
      final weather = (weatherInfo?.isRain ?? false) ? 'rain' : 'clear';
      _isRainNow = weather == 'rain';
      final timeOfDay = _currentTimeOfDay();

      final updated = <_HCard>[];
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
          // lower than the card's calculated fare.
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

  int _realisticAiFare(int aiFareRs, _HCard card) {
    final routeFareRs = card.totalFare;
    if (routeFareRs <= 0) return aiFareRs.clamp(0, 999999).toInt();

    final distanceKm = _estimateCardDistanceKm(card);
    final hasPrivate = card.canBookPrivateLeg || card.steps.any((s) => s.isPrivate);

    var minRealisticFare = (routeFareRs * 1.05).round();

    if (hasPrivate) {
      final privateFloor = _privateFareFloor(distanceKm, shortRide: !card.title.toLowerCase().contains('direct'));
      minRealisticFare = [
        minRealisticFare,
        (routeFareRs * 1.15).round(),
        privateFloor,
      ].reduce((a, b) => a > b ? a : b);
    }

    return aiFareRs < minRealisticFare ? minRealisticFare : aiFareRs;
  }

  int _privateFareFloor(double distanceKm, {required bool shortRide}) {
    final vehicleType = shortRide ? 'Rickshaw' : 'Car';
    final minutes = PrivateFareEstimatorService.estimateMinutes(
      vehicleType: vehicleType,
      distanceKm: distanceKm,
    );
    return PrivateFareEstimatorService.estimate(
      vehicleType: vehicleType,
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

    final minTime = (routeTimeMin * 0.85).round().clamp(1, 9999).toInt();
    final maxTime = (routeTimeMin * (_isRainNow ? 1.45 : 1.25)).round() + (_isRainNow ? 12 : 8);

    if (aiTimeMin < minTime) return minTime;
    if (aiTimeMin > maxTime) return maxTime;
    return aiTimeMin;
  }

  _HCard _copyCardWithAi(
      _HCard card, {
        required int aiFareRs,
        required int aiTimeMin,
        required bool aiFromModel,
      }) {
    return _HCard(
      badge: card.badge,
      badgeColor: card.badgeColor,
      badgeIcon: card.badgeIcon,
      title: card.title,
      subtitle: card.subtitle,
      steps: card.steps,
      totalFare: card.totalFare,
      totalMin: card.totalMin,
      rainFriendly: card.rainFriendly,
      aiFareRs: aiFareRs,
      aiTimeMin: aiTimeMin,
      aiFromModel: aiFromModel,
      canBookPrivateLeg: card.canBookPrivateLeg,
      bookButtonLabel: card.bookButtonLabel,
      privatePickup: card.privatePickup,
      privateDrop: card.privateDrop,
      privateVehicleType: card.privateVehicleType,
      privateFareRs: card.privateFareRs,
      privateTimeMin: card.privateTimeMin,
      privateDistanceKm: card.privateDistanceKm,
    );
  }

  String _currentTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour >= 20 || hour < 5) return 'night';
    if (hour >= 17) return 'evening';
    if (hour >= 12) return 'afternoon';
    return 'morning';
  }

  String _mainModeForAi(List<_HStep> steps) {
    for (final step in steps) {
      final mode = step.mode.toLowerCase();
      if (!mode.contains('walk')) return step.mode;
    }
    return steps.isNotEmpty ? steps.first.mode : 'Metro Bus';
  }

  double _estimateCardDistanceKm(_HCard card) {
    var total = 0.0;
    for (final step in card.steps) {
      total += _estimateStepDistanceKm(step);
    }
    if (total <= 0) total = (card.totalMin / 60.0) * 16.0;
    return total <= 0 ? 1.0 : total;
  }

  double _estimateStepDistanceKm(_HStep step) {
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

  double _estimatedHeadwayForCard(_HCard card) {
    if (card.steps.any((s) => s.isPrivate)) return 5;
    final mode = _mainModeForAi(card.steps).toLowerCase();
    if (mode.contains('metro')) return 5;
    if (mode.contains('orange')) return 7;
    if (mode.contains('electric')) return 12;
    if (mode.contains('speedo') || mode.contains('feeder')) return 15;
    if (mode.contains('qingqi') || mode.contains('van')) return 8;
    return 10;
  }

  double _walkTimeForCard(_HCard card) {
    var minutes = 0.0;
    for (final step in card.steps) {
      if (step.mode.toLowerCase().contains('walk')) {
        minutes += step.timeMin;
      }
    }
    return minutes;
  }

  RouteResult _buildOfflinePublicBaseRoute(String source, String destination) {
    final accessHub = _nearestLikelyPublicHub(source, preferDestination: false);
    final exitHub = _nearestLikelyPublicHub(destination, preferDestination: true);
    final coreMode = _pickCrossCityMode(source, destination, accessHub, exitHub);

    final legs = <RouteLeg>[
      _publicRouteLeg('Walk', source, accessHub, fare: 0, minutes: 12, walkKm: 0.8),
      _publicRouteLeg(coreMode, accessHub, exitHub, fare: _fareForPublicMode(coreMode), minutes: _timeForPublicMode(coreMode), walkKm: 0),
      _publicRouteLeg('Walk', exitHub, destination, fare: 0, minutes: 12, walkKm: 0.8),
    ];

    var fare = 0;
    var minutes = 0;
    var walk = 0.0;
    for (final l in legs) {
      fare += l.fareRs;
      minutes += l.timeMinutes;
      walk += l.walkKm;
    }

    return RouteResult(
      label: 'Offline Public Base',
      legs: legs,
      totalFare: fare,
      totalMinutes: minutes,
      totalWalkKm: walk,
      accentColor: _teal,
      accentIcon: Icons.shuffle_rounded,
    );
  }

  RouteLeg _publicRouteLeg(
      String mode,
      String from,
      String to, {
        required int fare,
        required int minutes,
        required double walkKm,
      }) {
    return RouteLeg(
      mode: mode,
      fromName: from,
      toName: to,
      fareRs: fare,
      timeMinutes: minutes,
      walkKm: walkKm,
      icon: _modeIcon(mode),
      color: _modeColor(mode),
      intermediateStops: const [],
    );
  }

  String _nearestLikelyPublicHub(String name, {required bool preferDestination}) {
    final q = name.toLowerCase();
    if (q.contains('gpo')) return 'GPO Station';
    if (q.contains('anarkali') || q.contains('mall') || q.contains('lakshmi')) return 'Anarkali';
    if (q.contains('ali town') || q.contains('thokar') || q.contains('bahria') || q.contains('valencia') || q.contains('wapda')) {
      return 'Ali Town Terminal';
    }
    if (q.contains('iqbal') || q.contains('awan') || q.contains('sabzazar') || q.contains('wahdat')) {
      return 'Awan Town';
    }
    if (q.contains('johar') || q.contains('emporium') || q.contains('expo')) {
      return 'Thokar Niaz Baig';
    }
    if (q.contains('gulberg') || q.contains('liberty') || q.contains('kalma')) {
      return 'Kalma Chowk';
    }
    if (q.contains('model') || q.contains('faisal') || q.contains('township')) {
      return 'Model Town';
    }
    if (q.contains('shahdara') || q.contains('badami') || q.contains('azadi')) {
      return 'Shahdara Terminal';
    }
    if (q.contains('railway') || q.contains('anarkali') || q.contains('gpo') || q.contains('mall')) {
      return 'MAO College';
    }
    if (q.contains('dera') || q.contains('baghbanpura') || q.contains('shalamar')) {
      return 'Dera Gujran Terminal';
    }
    return preferDestination ? 'Kalma Chowk' : 'MAO College';
  }

  String _pickCrossCityMode(String source, String destination, String fromHub, String toHub) {
    final joined = '${source.toLowerCase()} ${destination.toLowerCase()} $fromHub $toHub';
    if (joined.contains('ali town') || joined.contains('dera gujran') || joined.contains('awan') || joined.contains('anarkali') || joined.contains('gpo')) {
      return 'Orange Line';
    }
    if (joined.contains('shahdara') || joined.contains('gajjumata') || joined.contains('kalma') || joined.contains('model town')) {
      return 'Metro Bus';
    }
    if (joined.contains('airport') || joined.contains('raiwind') || joined.contains('electric')) {
      return 'Electric Bus';
    }
    return 'Speedo Bus';
  }

  int _fareForPublicMode(String mode) {
    final m = _normalizeMode(mode);
    if (m == 'Metro Bus') return 30;
    if (m == 'Orange Line') return 45;
    if (m == 'Electric Bus') return 50;
    if (m == 'Qingqi/Van') return 50;
    if (m == 'Walk' || m == 'Walk (Sheltered)') return 0;
    return 20;
  }

  int _timeForPublicMode(String mode) {
    final m = _normalizeMode(mode);
    if (m == 'Orange Line') return 26;
    if (m == 'Metro Bus') return 30;
    if (m == 'Electric Bus') return 34;
    if (m == 'Speedo Bus') return 32;
    if (m == 'Feeder Bus') return 28;
    return 24;
  }

  RouteResult _pickBestPublicBase(List<RouteResult> routes) {
    for (final r in routes) {
      if (r.legs.length >= 2) return r;
    }
    return routes.first;
  }

  _HCard? _buildPrivateFirstCard(
      RouteResult base,
      String source,
      String destination,
      ) {
    if (base.legs.isEmpty) return null;

    final convertedPublicLegs = base.legs.map(_fromRouteLeg).toList();
    if (convertedPublicLegs.isEmpty) return null;

    final firstPublicLeg = convertedPublicLegs.first;
    final pickup = source;
    final dropToPublic = firstPublicLeg.to;

    // Private first mile replaces the first access leg.
    final privateDistance = _estimateLegDistanceKm(
      pickup,
      dropToPublic,
      fromLatLng: _sourceLatLng,
      toLatLng: firstPublicLeg.toLatLng ?? firstPublicLeg.fromLatLng,
      shortRide: true,
    );
    final privateTime = _estimatePrivateTimeFromKm(privateDistance, shortRide: true);
    final privateFare = _estimatePrivateFareFromKm(privateDistance, privateTime, shortRide: true);

    final remainingPublicLegs = convertedPublicLegs.length > 1
        ? convertedPublicLegs.sublist(1)
        : <_HStep>[];

    final privateStep = _HStep(
      icon: Icons.electric_rickshaw_rounded,
      color: _privateRed,
      mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
      from: pickup,
      to: dropToPublic,
      fareRs: privateFare,
      timeMin: privateTime,
      isPrivate: true,
      fromLatLng: _sourceLatLng,
      toLatLng: firstPublicLeg.toLatLng ?? firstPublicLeg.fromLatLng,
    );

    final steps = <_HStep>[
      privateStep,
      ...remainingPublicLegs,
    ];

    final totals = _calculateTotals(steps);

    return _HCard(
      badge: _t('HYBRID', 'ہائبرڈ', 'Hybrid'),
      badgeColor: _teal,
      badgeIcon: Icons.shuffle_rounded,
      title: _t('Private First + Public', 'پہلے پرائیویٹ + عوامی', 'Private First + Public'),
      subtitle: _t(
        'Book ride to ${_shortName(dropToPublic)}, then continue by public transport',
        '${_shortName(dropToPublic)} تک سواری بک کریں، پھر عوامی ٹرانسپورٹ',
        '${_shortName(dropToPublic)} tak ride book karein, phir public transport',
      ),
      steps: steps,
      totalFare: totals.$1,
      totalMin: totals.$2,
      rainFriendly: _isRainFriendly(steps),
      canBookPrivateLeg: true,
      bookButtonLabel: _t('BOOK PRIVATE FIRST LEG', 'پہلا پرائیویٹ حصہ بک کریں', 'Private First Leg Book'),
      privatePickup: pickup,
      privateDrop: dropToPublic,
      privateVehicleType: 'Rickshaw',
      privateFareRs: privateFare,
      privateTimeMin: privateTime,
      privateDistanceKm: privateDistance,
    );
  }

  _HCard? _buildPrivateLastCard(
      RouteResult base,
      String source,
      String destination,
      ) {
    if (base.legs.isEmpty) return null;

    final convertedPublicLegs = base.legs.map(_fromRouteLeg).toList();
    if (convertedPublicLegs.length < 2) return null;

    final lastPublicLeg = convertedPublicLegs.last;
    final privatePickup = lastPublicLeg.from;
    final privateDrop = destination;

    // Public first part removes the last access leg and replaces it with private ride.
    final publicFirstLegs = convertedPublicLegs.sublist(0, convertedPublicLegs.length - 1);

    final privateDistance = _estimateLegDistanceKm(
      privatePickup,
      privateDrop,
      fromLatLng: lastPublicLeg.fromLatLng ?? publicFirstLegs.lastOrNull?.toLatLng,
      toLatLng: _destLatLng,
      shortRide: true,
    );
    final privateTime = _estimatePrivateTimeFromKm(privateDistance, shortRide: true);
    final privateFare = _estimatePrivateFareFromKm(privateDistance, privateTime, shortRide: true);

    final privateStep = _HStep(
      icon: Icons.electric_rickshaw_rounded,
      color: _privateRed,
      mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
      from: privatePickup,
      to: privateDrop,
      fareRs: privateFare,
      timeMin: privateTime,
      isPrivate: true,
      fromLatLng: lastPublicLeg.fromLatLng ?? publicFirstLegs.lastOrNull?.toLatLng,
      toLatLng: _destLatLng,
    );

    final steps = <_HStep>[
      ...publicFirstLegs,
      privateStep,
    ];

    final totals = _calculateTotals(steps);

    return _HCard(
      badge: _t('LESS WALK', 'کم پیدل', 'Less Walk'),
      badgeColor: _purple,
      badgeIcon: Icons.directions_walk_outlined,
      title: _t('Public + Private Last', 'عوامی + آخر میں پرائیویٹ', 'Public + Private Last'),
      subtitle: _t(
        'Use public transport, then book ride from ${_shortName(privatePickup)}',
        'عوامی ٹرانسپورٹ، پھر ${_shortName(privatePickup)} سے سواری بک کریں',
        'Public transport, phir ${_shortName(privatePickup)} se ride book karein',
      ),
      steps: steps,
      totalFare: totals.$1,
      totalMin: totals.$2,
      rainFriendly: _isRainFriendly(steps),
      canBookPrivateLeg: true,
      bookButtonLabel: _t('BOOK PRIVATE LAST LEG', 'آخری پرائیویٹ حصہ بک کریں', 'Private Last Leg Book'),
      privatePickup: privatePickup,
      privateDrop: privateDrop,
      privateVehicleType: 'Rickshaw',
      privateFareRs: privateFare,
      privateTimeMin: privateTime,
      privateDistanceKm: privateDistance,
    );
  }

  _HCard? _buildPrivateBothSidesCard(
      RouteResult base,
      String source,
      String destination,
      ) {
    if (base.legs.length < 3) return null;

    final convertedPublicLegs = base.legs.map(_fromRouteLeg).toList();
    if (convertedPublicLegs.length < 3) return null;

    final firstPublic = convertedPublicLegs.first;
    final corePublicLegs = convertedPublicLegs.sublist(1, convertedPublicLegs.length - 1);
    final lastPublic = convertedPublicLegs.last;

    if (corePublicLegs.isEmpty) return null;

    final firstPickup = source;
    final firstDrop = firstPublic.to;
    final lastPickup = lastPublic.from;
    final lastDrop = destination;

    final firstDistance = _estimateLegDistanceKm(
      firstPickup,
      firstDrop,
      fromLatLng: _sourceLatLng,
      toLatLng: firstPublic.toLatLng ?? firstPublic.fromLatLng,
      shortRide: true,
    );
    final firstTime = _estimatePrivateTimeFromKm(firstDistance, shortRide: true);
    final firstFare = _estimatePrivateFareFromKm(firstDistance, firstTime, shortRide: true);

    final lastDistance = _estimateLegDistanceKm(
      lastPickup,
      lastDrop,
      fromLatLng: lastPublic.fromLatLng ?? corePublicLegs.last.toLatLng,
      toLatLng: _destLatLng,
      shortRide: true,
    );
    final lastTime = _estimatePrivateTimeFromKm(lastDistance, shortRide: true);
    final lastFare = _estimatePrivateFareFromKm(lastDistance, lastTime, shortRide: true);

    final steps = <_HStep>[
      _HStep(
        icon: Icons.electric_rickshaw_rounded,
        color: _privateRed,
        mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
        from: firstPickup,
        to: firstDrop,
        fareRs: firstFare,
        timeMin: firstTime,
        isPrivate: true,
        fromLatLng: _sourceLatLng,
        toLatLng: firstPublic.toLatLng ?? firstPublic.fromLatLng,
      ),
      ...corePublicLegs,
      _HStep(
        icon: Icons.electric_rickshaw_rounded,
        color: _privateRed,
        mode: _t('Rickshaw (Private)', 'رکشہ (پرائیویٹ)', 'Rickshaw Private'),
        from: lastPickup,
        to: lastDrop,
        fareRs: lastFare,
        timeMin: lastTime,
        isPrivate: true,
        fromLatLng: lastPublic.fromLatLng ?? corePublicLegs.last.toLatLng,
        toLatLng: _destLatLng,
      ),
    ];

    final totals = _calculateTotals(steps);

    return _HCard(
      badge: _t('SMART HYBRID', 'سمارٹ ہائبرڈ', 'Smart Hybrid'),
      badgeColor: _green,
      badgeIcon: Icons.route_rounded,
      title: _t('Private + Public + Private', 'پرائیویٹ + عوامی + پرائیویٹ', 'Private + Public + Private'),
      subtitle: _t(
        'Use private only where walking is high, public transport for the main trip',
        'جہاں پیدل زیادہ ہو وہاں پرائیویٹ، اصل سفر عوامی ٹرانسپورٹ',
        'Jahan walk zyada ho wahan private, main trip public transport',
      ),
      steps: steps,
      totalFare: totals.$1,
      totalMin: totals.$2,
      rainFriendly: true,
      canBookPrivateLeg: true,
      bookButtonLabel: _t('BOOK FIRST PRIVATE LEG', 'پہلا پرائیویٹ حصہ بک کریں', 'Book First Private Leg'),
      privatePickup: firstPickup,
      privateDrop: firstDrop,
      privateVehicleType: 'Rickshaw',
      privateFareRs: firstFare,
      privateTimeMin: firstTime,
      privateDistanceKm: firstDistance,
    );
  }

  _HCard _buildDirectPrivateCard(String source, String destination) {
    final privateDistance = _estimateLegDistanceKm(
      source,
      destination,
      fromLatLng: _sourceLatLng,
      toLatLng: _destLatLng,
      shortRide: false,
    );
    final time = _estimatePrivateTimeFromKm(privateDistance, shortRide: false);
    final fare = _estimatePrivateFareFromKm(privateDistance, time, shortRide: false);

    final steps = <_HStep>[
      _HStep(
        icon: Icons.directions_car_filled_rounded,
        color: _privateRed,
        mode: _t('Direct Private Ride', 'براہ راست پرائیویٹ سواری', 'Direct Private Ride'),
        from: source,
        to: destination,
        fareRs: fare,
        timeMin: time,
        isPrivate: true,
        fromLatLng: _sourceLatLng,
        toLatLng: _destLatLng,
      ),
    ];

    return _HCard(
      badge: _t('DIRECT', 'براہ راست', 'Direct'),
      badgeColor: _privateRed,
      badgeIcon: Icons.local_taxi_rounded,
      title: _t('Direct Private', 'براہ راست پرائیویٹ', 'Direct Private'),
      subtitle: _t(
        'Door to door private ride',
        'دروازے سے دروازے تک پرائیویٹ سواری',
        'Door to door private ride',
      ),
      steps: steps,
      totalFare: fare,
      totalMin: time,
      rainFriendly: true,
      canBookPrivateLeg: true,
      bookButtonLabel: _t('BOOK DIRECT RIDE', 'براہ راست رائیڈ بک کریں', 'Direct Ride Book'),
      privatePickup: source,
      privateDrop: destination,
      privateVehicleType: 'Car',
      privateFareRs: fare,
      privateTimeMin: time,
      privateDistanceKm: privateDistance,
    );
  }

  _HStep _fromRouteLeg(RouteLeg leg) {
    final mode = _normalizeMode(leg.mode);

    return _HStep(
      icon: _modeIcon(mode, fallback: leg.icon),
      color: _modeColor(mode, fallback: leg.color),
      mode: _localizedModeName(mode),
      from: leg.fromName,
      to: leg.toName,
      fareRs: leg.fareRs,
      timeMin: leg.timeMinutes,
      isPrivate: false,
      fromLatLng: _readLegLatLng(leg, ['fromLatLng', 'startLatLng']),
      toLatLng: _readLegLatLng(leg, ['toLatLng', 'endLatLng']),
      intermediateStops: leg.intermediateStops,
    );
  }

  (int, int) _calculateTotals(List<_HStep> steps) {
    int fare = 0;
    int time = 0;
    for (final s in steps) {
      fare += s.fareRs;
      time += s.timeMin;
    }
    return (fare, time);
  }

  bool _isRainFriendly(List<_HStep> steps) {
    for (final s in steps) {
      final m = s.mode.toLowerCase();
      if (s.isPrivate) return true;
      if (m.contains('orange') ||
          m.contains('electric') ||
          m.contains('metro') ||
          m.contains('covered') ||
          m.contains('sheltered')) {
        return true;
      }
    }
    return false;
  }

  // ══════════════════════════════════════════════════════════════════
  //  PRIVATE RIDE ESTIMATION
  // ══════════════════════════════════════════════════════════════════

  LatLng? get _sourceLatLng {
    if (widget.sourceLat != null && widget.sourceLng != null) {
      return LatLng(widget.sourceLat!, widget.sourceLng!);
    }
    return null;
  }

  LatLng? get _destLatLng {
    if (widget.destLat != null && widget.destLng != null) {
      return LatLng(widget.destLat!, widget.destLng!);
    }
    return null;
  }

  static const Map<String, List<double>> _hybridKnownPlaces = {
    'lahore zoo': [31.5563, 74.3264],
    'zoo': [31.5563, 74.3264],
    'data darbar': [31.5789, 74.3106],
    'mao college': [31.5772, 74.3235],
    'civil secretariat': [31.5828, 74.3225],
    'katchery': [31.5880, 74.3215],
    'bhatti chowk': [31.5935, 74.3205],
    'azadi chowk': [31.5998, 74.3188],
    'qartaba chowk': [31.5665, 74.3258],
    'shama': [31.5605, 74.3265],
    'ichra': [31.5545, 74.3272],
    'canal': [31.5490, 74.3280],
    'qaddafi stadium': [31.5430, 74.3300],
    'kalma chowk': [31.5370, 74.3330],
    'model town': [31.5300, 74.3355],
    'anarkali': [31.5682, 74.3582],
    'gpo station': [31.5689, 74.3082],
    'gpo': [31.5689, 74.3082],
    'ali town terminal': [31.4455, 74.2735],
    'ali town': [31.4455, 74.2735],
    'thokar niaz baig': [31.4558, 74.2832],
    'dera gujran terminal': [31.6192, 74.4258],
    'dera gujran': [31.6192, 74.4258],
    'shahdara terminal': [31.6180, 74.3142],
    'gajjumata terminal': [31.4578, 74.3530],
    'ucp': [31.4479, 74.2682],
    'university of central punjab': [31.4479, 74.2682],
    'emporium mall': [31.4678, 74.2659],
    'expo centre': [31.4706, 74.2547],
    'arfa tower': [31.4742, 74.3046],
    'railway station': [31.5743, 74.3360],
  };

  LatLng? _knownHybridLatLng(String value) {
    final clean = value
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return null;
    for (final entry in _hybridKnownPlaces.entries) {
      if (clean == entry.key || clean.contains(entry.key) || entry.key.contains(clean)) {
        return LatLng(entry.value[0], entry.value[1]);
      }
    }
    return null;
  }

  LatLng _safeHybridFallbackLatLng(
      String value, {
        LatLng? near,
        bool isDrop = false,
      }) {
    final known = _knownHybridLatLng(value);
    if (known != null) return known;

    final base = near ?? const LatLng(31.5204, 74.3587);
    final clean = value.toLowerCase().trim();
    var seed = isDrop ? 101 : 43;
    for (final unit in clean.codeUnits) {
      seed = (seed * 41 + unit) % 100000;
    }

    var lat = base.latitude + ((((seed % 180) - 90) / 90.0) * 0.035);
    var lng = base.longitude + (((((seed ~/ 180) % 180) - 90) / 90.0) * 0.045);

    lat = lat.clamp(31.31, 31.69).toDouble();
    lng = lng.clamp(74.01, 74.69).toDouble();
    return LatLng(lat, lng);
  }

  LatLng _resolveBookingLatLng(String name, LatLng? existing, {LatLng? near, bool isDrop = false}) {
    return existing ?? _knownHybridLatLng(name) ?? _safeHybridFallbackLatLng(name, near: near, isDrop: isDrop);
  }

  double _estimateLegDistanceKm(
      String from,
      String to, {
        required LatLng? fromLatLng,
        required LatLng? toLatLng,
        required bool shortRide,
      }) {
    if (fromLatLng != null && toLatLng != null) {
      final km = _haversine(
        fromLatLng.latitude,
        fromLatLng.longitude,
        toLatLng.latitude,
        toLatLng.longitude,
      );

      // Road distance is usually longer than straight-line distance.
      return (km * 1.25).clamp(shortRide ? 1.0 : 2.0, shortRide ? 10.0 : 40.0);
    }

    return _estimateNameDistanceKm(from, to, shortRide: shortRide);
  }

  int _estimatePrivateFareFromKm(double km, int minutes, {required bool shortRide}) {
    final vehicleType = shortRide ? 'Rickshaw' : 'Car';
    return PrivateFareEstimatorService.estimate(
      vehicleType: vehicleType,
      distanceKm: km,
      estimatedMinutes: minutes,
      isPeakHour: _isPeakHourNow(),
    ).suggestedFare;
  }

  int _estimatePrivateTimeFromKm(double km, {required bool shortRide}) {
    final vehicleType = shortRide ? 'Rickshaw' : 'Car';
    return PrivateFareEstimatorService.estimateMinutes(
      vehicleType: vehicleType,
      distanceKm: km,
    );
  }

  double _estimateNameDistanceKm(String from, String to, {required bool shortRide}) {
    final a = _clean(from);
    final b = _clean(to);

    if (a == b || a.contains(b) || b.contains(a)) return shortRide ? 1.5 : 3.0;

    final farKeywords = [
      'bahria',
      'raiwind',
      'manga',
      'airport',
      'shahdara',
      'gajjumata',
      'dera gujran',
      'lake city',
      'valencia',
      'dha phase 8',
      'dha phase 9',
      'kala shah kaku',
    ];

    final mediumKeywords = [
      'dha',
      'johar',
      'gulberg',
      'model town',
      'thokar',
      'cantt',
      'wapda',
      'township',
      'baghbanpura',
      'railway',
    ];

    final isFar = farKeywords.any((k) => a.contains(k) || b.contains(k));
    final isMedium = mediumKeywords.any((k) => a.contains(k) || b.contains(k));

    if (shortRide) {
      if (isFar) return 5.0;
      if (isMedium) return 3.2;
      return 2.2;
    }

    if (isFar) return 16.0;
    if (isMedium) return 9.0;
    return 6.0;
  }

  int _roundToNearest10(num value) => ((value / 10).round() * 10).toInt();

  double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _rad(double d) => d * pi / 180.0;

  LatLng? _readLegLatLng(RouteLeg leg, List<String> fields) {
    final dynamic d = leg;
    for (final field in fields) {
      try {
        final value = _readDynamicField(d, field);
        if (value is LatLng) return value;
      } catch (_) {}
    }
    return null;
  }

  dynamic _readDynamicField(dynamic obj, String field) {
    switch (field) {
      case 'fromLatLng':
        return obj.fromLatLng;
      case 'startLatLng':
        return obj.startLatLng;
      case 'toLatLng':
        return obj.toLatLng;
      case 'endLatLng':
        return obj.endLatLng;
    }
    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  LOCALIZATION / TEXT HELPERS
  // ══════════════════════════════════════════════════════════════════

  String _t(String en, String ur, String ro) {
    if (widget.language == 'Urdu') return ur;
    if (widget.language == 'Roman Urdu') return ro;
    return en;
  }

  String _normalizeMode(String mode) {
    final m = mode.trim().toLowerCase();
    if (m.contains('metro')) return 'Metro Bus';
    if (m.contains('orange')) return 'Orange Line';
    if (m.contains('electric')) return 'Electric Bus';
    if (m.contains('feeder')) return 'Feeder Bus';
    if (m.contains('speedo')) return 'Speedo Bus';
    if (m.contains('qingqi') || m.contains('chingchi') || m.contains('van')) return 'Qingqi/Van';
    if (m.contains('sheltered')) return 'Walk (Sheltered)';
    if (m.contains('walk')) return 'Walk';
    return mode.trim().isNotEmpty ? mode.trim() : 'Walk';
  }

  String _localizedModeName(String mode) {
    final m = _normalizeMode(mode).toLowerCase();

    if (m.contains('metro')) return _t('Metro Bus', 'میٹرو بس', 'Metro Bus');
    if (m.contains('orange')) return _t('Orange Line', 'اورنج لائن', 'Orange Line');
    if (m.contains('electric')) return _t('Electric Bus', 'الیکٹرک بس', 'Electric Bus');
    if (m.contains('speedo')) return _t('Speedo Bus', 'سپیڈو بس', 'Speedo Bus');
    if (m.contains('feeder')) return _t('Feeder Bus', 'فیڈر بس', 'Feeder Bus');
    if (m.contains('qingqi') || m.contains('van')) return _t('Qingqi / Van', 'چنگچی / وین', 'Qingqi / Van');
    if (m.contains('sheltered')) return _t('Walk (Sheltered)', 'پیدل محفوظ راستہ', 'Walk Sheltered');
    if (m.contains('walk')) return _t('Walk', 'پیدل', 'Walk');

    return mode;
  }

  IconData _modeIcon(String mode, {IconData? fallback}) {
    final m = _normalizeMode(mode);
    switch (m) {
      case 'Metro Bus':
        return Icons.directions_bus_rounded;
      case 'Orange Line':
        return Icons.train_rounded;
      case 'Electric Bus':
        return Icons.directions_bus_filled;
      case 'Feeder Bus':
        return Icons.airport_shuttle_rounded;
      case 'Speedo Bus':
        return Icons.directions_bus_filled;
      case 'Qingqi/Van':
        return Icons.electric_rickshaw;
      case 'Walk':
      case 'Walk (Sheltered)':
        return Icons.directions_walk_rounded;
      default:
        return fallback ?? Icons.directions_bus_rounded;
    }
  }

  Color _modeColor(String mode, {Color? fallback}) {
    final m = _normalizeMode(mode);
    switch (m) {
      case 'Metro Bus':
        return _green;
      case 'Orange Line':
        return const Color(0xFFE67E22);
      case 'Electric Bus':
        return _blue;
      case 'Feeder Bus':
        return _teal;
      case 'Speedo Bus':
        return _purple;
      case 'Qingqi/Van':
        return const Color(0xFFF39C12);
      case 'Walk':
      case 'Walk (Sheltered)':
        return Colors.grey;
      default:
        return fallback ?? _orange;
    }
  }

  String _clean(String s) => s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

  String _shortName(String s) {
    final trimmed = s.trim();
    if (trimmed.length <= 24) return trimmed;
    return '${trimmed.substring(0, 21)}...';
  }

  // ══════════════════════════════════════════════════════════════════
  //  TRIP SCREEN + BOOKING SCREEN
  // ══════════════════════════════════════════════════════════════════

  List<TripStep> _toTripSteps(List<_HStep> steps) {
    return steps.map((s) {
      return TripStep(
        mode: s.mode,
        from: s.from,
        to: s.to,
        color: s.isPrivate ? _privateRed : s.color,
        icon: s.icon,
        fareRs: s.fareRs,
        timeMin: s.timeMin,
        fromLatLng: s.fromLatLng,
        toLatLng: s.toLatLng,
        intermediateStops: s.intermediateStops,
      );
    }).toList();
  }

  String _stepEmojis(List<_HStep> steps) {
    return steps.map((s) {
      final mode = s.mode.toLowerCase();
      if (s.isPrivate) return '🛺';
      if (mode.contains('qingqi')) return '🛺';
      if (mode.contains('metro')) return '🚌';
      if (mode.contains('orange')) return '🚆';
      if (mode.contains('electric')) return '🔋';
      if (mode.contains('speedo')) return '🚍';
      if (mode.contains('feeder')) return '🚐';
      if (mode.contains('walk')) return '🚶';
      return '🚌';
    }).join(' + ');
  }

  void _openTrip(_HCard card) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OurTripScreen(
          modeTitle: card.title,
          icons: _stepEmojis(card.steps),
          price: 'PKR ${card.totalFare}',
          time: card.timeStr,
          language: widget.language,
          source: widget.source,
          destination: widget.destination,
          sourceLat: widget.sourceLat,
          sourceLng: widget.sourceLng,
          destLat: widget.destLat,
          destLng: widget.destLng,
          mode: card.badge,
          tripSteps: _toTripSteps(card.steps),
        ),
      ),
    );
  }

  void _openPrivateBooking(_HCard card) {
    final privateStep = card.steps.firstWhere(
          (s) => s.isPrivate &&
          s.from.trim().toLowerCase() == card.privatePickup.trim().toLowerCase() &&
          s.to.trim().toLowerCase() == card.privateDrop.trim().toLowerCase(),
      orElse: () => card.steps.firstWhere(
            (s) => s.isPrivate,
        orElse: () => card.steps.isNotEmpty
            ? card.steps.first
            : _HStep(
          icon: Icons.electric_rickshaw_rounded,
          color: _privateRed,
          mode: card.privateVehicleType,
          from: card.privatePickup,
          to: card.privateDrop,
          fareRs: card.privateFareRs,
          timeMin: card.privateTimeMin,
          isPrivate: true,
        ),
      ),
    );

    final pickupLatLng = _resolveBookingLatLng(
      card.privatePickup,
      privateStep.fromLatLng,
      isDrop: false,
    );
    final dropLatLng = _resolveBookingLatLng(
      card.privateDrop,
      privateStep.toLatLng,
      near: pickupLatLng,
      isDrop: true,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PrivateTransportBookingScreen(
          language: widget.language,
          initialPickup: card.privatePickup,
          initialDrop: card.privateDrop,
          initialPickupLat: pickupLatLng.latitude,
          initialPickupLng: pickupLatLng.longitude,
          initialDropLat: dropLatLng.latitude,
          initialDropLng: dropLatLng.longitude,
          initialVehicleType: card.privateVehicleType,
          initialFareRs: card.privateFareRs,
          initialTimeMin: card.privateTimeMin,
          initialDistanceKm: card.privateDistanceKm,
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
              opacity: 0.06,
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
                        color: _teal,
                        strokeWidth: 2.5,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      color: _teal,
                      backgroundColor: _card,
                      onRefresh: _buildHybridRoutes,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        children: [
                          _infoBanner(),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            _errorBanner(_error!),
                          ],
                          const SizedBox(height: 14),
                          ..._cards.asMap().entries.map((entry) {
                            final index = entry.key;
                            final card = entry.value;
                            final delay = index * 0.16;

                            return AnimatedBuilder(
                              animation: _anim,
                              builder: (_, child) {
                                final denominator = (1.0 - delay).clamp(0.01, 1.0);
                                final p = ((_anim.value - delay).clamp(0.0, 1.0) /
                                    denominator)
                                    .clamp(0.0, 1.0);
                                return Transform.translate(
                                  offset: Offset(0, 35 * (1 - p)),
                                  child: Opacity(opacity: p, child: child),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _hybridCard(card),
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
                border: Border.all(color: _border),
              ),
              child: Icon(
                Icons.arrow_back_ios_new,
                color: _screenDark ? Colors.white : const Color(0xFF111111),
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Hybrid Routes', 'ہائبرڈ روٹس', 'Hybrid Routes'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.source.isNotEmpty || widget.destination.isNotEmpty)
                  Text(
                    '${widget.source} → ${widget.destination}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _screenTextSecondary, fontSize: 11),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _teal.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _teal.withOpacity(0.4)),
            ),
            child: Text(
              _t('Public + Private', 'عوامی + پرائیویٹ', 'Mix'),
              style: const TextStyle(
                color: _teal,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _teal.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shuffle_rounded, color: _teal, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _t(
                'Hybrid mixes public transport with private rides. Book only the private leg, or view the full journey first.',
                'ہائبرڈ میں عوامی ٹرانسپورٹ اور پرائیویٹ سواری مکس ہوتی ہے۔ صرف پرائیویٹ حصہ بک کریں یا پہلے پورا سفر دیکھیں۔',
                'Hybrid mein public transport aur private ride mix hoti hai. Private leg book karein ya pehle full journey dekhein.',
              ),
              style: const TextStyle(color: _teal, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.redAccent.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.redAccent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hybridCard(_HCard route) {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: route.badgeColor.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(route),
          _modePills(route),
          _privateBookingHint(route),
          _stepsTimeline(route),
          if (_isRainNow && route.rainFriendly) _rainBadge(),
          _rushBadge(route),
          if (route.aiFareRs != null && route.aiTimeMin != null) _aiPredictionBadge(route),
          _summaryBox(route),
          _actionButtons(route),
        ],
      ),
    );
  }

  Widget _cardHeader(_HCard route) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: route.badgeColor.withOpacity(0.07),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: route.badgeColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(route.badgeIcon, color: Colors.white, size: 12),
                const SizedBox(width: 4),
                Text(
                  route.badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  route.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _screenTextSecondary, fontSize: 11, height: 1.25),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'PKR ${route.totalFare}',
                style: TextStyle(
                  color: route.badgeColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                route.timeStr,
                style: TextStyle(color: _screenTextSecondary, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modePills(_HCard route) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: route.steps.map((s) {
          final color = s.isPrivate ? _privateRed : s.color;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(s.icon, color: color, size: 11),
                const SizedBox(width: 4),
                Text(
                  s.mode,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (s.isPrivate) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: _privateRed.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _t('BOOKABLE', 'بک ہو سکتا ہے', 'Bookable'),
                      style: const TextStyle(
                        color: _privateRed,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _privateBookingHint(_HCard route) {
    if (!route.canBookPrivateLeg) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: _privateRed.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _privateRed.withOpacity(0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.electric_rickshaw_rounded, color: _privateRed, size: 17),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('Private ride booking leg', 'پرائیویٹ رائیڈ بکنگ حصہ', 'Private ride booking leg'),
                    style: const TextStyle(
                      color: _privateRed,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${route.privatePickup} → ${route.privateDrop}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _screenTextSecondary,
                      fontSize: 11,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'PKR ${route.privateFareRs} · ${route.privateTimeMin} min · ${route.privateVehicleType}',
                    style: const TextStyle(
                      color: _grey,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepsTimeline(_HCard route) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        children: route.steps.asMap().entries.map((entry) {
          return _stepRow(
            entry.value,
            isLast: entry.key == route.steps.length - 1,
          );
        }).toList(),
      ),
    );
  }

  Widget _stepRow(_HStep step, {required bool isLast}) {
    final isFree = step.fareRs == 0;
    final showColor = step.isPrivate ? _privateRed : step.color;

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
                  child: Icon(step.icon, color: showColor, size: 18),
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
                                step.mode,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: showColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (step.isPrivate) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: _privateRed.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: _privateRed.withOpacity(0.3)),
                                ),
                                child: Text(
                                  _t('PRIVATE', 'پرائیویٹ', 'Private'),
                                  style: const TextStyle(
                                    color: _privateRed,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (isFree ? _green : showColor).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isFree ? _t('FREE', 'مفت', 'Free') : 'PKR ${step.fareRs}',
                          style: TextStyle(
                            color: isFree ? _green : showColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${step.from}  →  ${step.to}',
                    style: TextStyle(color: _screenTextPrimary, fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.access_time, color: _grey, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        '${step.timeMin} min',
                        style: TextStyle(color: _screenTextSecondary, fontSize: 11),
                      ),
                      if (step.intermediateStops.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        const Icon(Icons.stop_circle_outlined, color: _grey, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          '${step.intermediateStops.length} ${_t('stops', 'اسٹاپس', 'stops')}',
                          style: TextStyle(color: _screenTextSecondary, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                  if (step.intermediateStops.isNotEmpty && step.intermediateStops.length <= 4) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: step.intermediateStops.map((stop) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: showColor.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: showColor.withOpacity(0.2)),
                          ),
                          child: Text(
                            stop,
                            style: TextStyle(
                              color: showColor.withOpacity(0.85),
                              fontSize: 10,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _rushBadge(_HCard route) {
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
                route.canBookPrivateLeg || route.steps.any((s) => s.isPrivate)
                    ? 'Rush ${rush.rushPercent}% • ${rush.level} — hybrid suggested for this condition'
                    : 'Rush ${rush.rushPercent}% • ${rush.level} — ${rush.message}',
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

  double _walkKmForCard(_HCard route) {
    var walk = 0.0;
    for (final s in route.steps) {
      if (s.mode.toLowerCase().contains('walk') && s.timeMin > 0) {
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
          border: Border.all(color: Colors.lightBlueAccent.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.umbrella, color: Colors.lightBlueAccent, size: 16),
            const SizedBox(width: 8),
            Text(
              _t('Rain friendly route ☔', 'بارش میں بہتر ☔', 'Barish mein behtar ☔'),
              style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiPredictionBadge(_HCard route) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: route.badgeColor.withOpacity(_screenDark ? 0.10 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: route.badgeColor.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.verified_rounded, color: route.badgeColor, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                route.canBookPrivateLeg || route.steps.any((s) => s.isPrivate)
                    ? '${_t('Smart check', 'سمارٹ چیک', 'Smart Check')}: ${_t('private + public fare verified', 'پرائیویٹ + پبلک کرایہ verified', 'private + public fare verified')} • ${route.aiTimeStr}'
                    : '${_t('Smart check', 'سمارٹ چیک', 'Smart Check')}: ${_t('route fare verified', 'روٹ کرایہ verified', 'route fare verified')} • ${route.aiTimeStr}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: route.badgeColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              route.aiFromModel ? 'TFLite' : 'Safe',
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

  Widget _summaryBox(_HCard route) {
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
            _summaryCell(
              Icons.receipt_long_outlined,
              'PKR ${route.totalFare}',
              _t('Fare', 'کرایہ', 'Kiraya'),
              route.badgeColor,
            ),
            _verticalDivider(),
            _summaryCell(
              Icons.access_time_outlined,
              route.timeStr,
              _t('Time', 'وقت', 'Waqt'),
              _blue,
            ),
            _verticalDivider(),
            _summaryCell(
              Icons.swap_horiz,
              '${route.steps.length} ${_t('steps', 'مراحل', 'steps')}',
              _t('Journey', 'سفر', 'Journey'),
              _purple,
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCell(IconData icon, String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(height: 3),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: _screenTextSecondary, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 28,
      color: _border,
      margin: const EdgeInsets.symmetric(horizontal: 12),
    );
  }

  Widget _actionButtons(_HCard route) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (route.canBookPrivateLeg) ...[
            _filledButton(
              color: _privateRed,
              label: route.bookButtonLabel,
              icon: Icons.electric_rickshaw_rounded,
              onTap: () => _openPrivateBooking(route),
            ),
            const SizedBox(height: 10),
          ],
          _outlineButton(
            color: route.badgeColor,
            label: _t('VIEW FULL TRIP', 'پورا سفر دیکھیں', 'Full Trip Dekhein'),
            icon: Icons.navigation_rounded,
            onTap: () => _openTrip(route),
          ),
        ],
      ),
    );
  }

  Widget _filledButton({
    required Color color,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 50,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color, color.withOpacity(0.72)]),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _screenTextPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outlineButton({
    required Color color,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension _SafeLastOrNull<T> on List<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
