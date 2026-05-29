// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — our_trip_screen.dart  [FINAL FIXED]
//
//  Purpose:
//  ✅ Always shows source → destination on map
//  ✅ Always builds visible coloured path even if tripSteps are empty
//  ✅ Uses TripStep coordinates first, then offline Lahore stop lookup,
//     then Firebase lookup, then safe Lahore fallback coordinates
//  ✅ Shows top instruction banner: where to go, from where, to where
//  ✅ Shows bottom route steps with different transport colours
//  ✅ Walk/private/public modes are visually different
//
//  Place in: lib/screens/our_trip_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/ai_shield_service.dart';
import 'safety_mode_screen.dart';
import 'trip_completion_screen.dart';

// ── Data model passed from RouteResultScreen/Public/Hybrid screens ─────────
class TripStep {
  final String mode;
  final String from;
  final String to;
  final Color color;
  final IconData icon;
  final int fareRs;
  final int timeMin;
  final LatLng? fromLatLng;
  final LatLng? toLatLng;
  final List<String> intermediateStops;

  const TripStep({
    required this.mode,
    required this.from,
    required this.to,
    required this.color,
    required this.icon,
    required this.fareRs,
    required this.timeMin,
    this.fromLatLng,
    this.toLatLng,
    this.intermediateStops = const [],
  });
}

class _Segment {
  final TripStep step;
  final LatLng from;
  final LatLng to;
  final List<LatLng> polyline;

  const _Segment({
    required this.step,
    required this.from,
    required this.to,
    required this.polyline,
  });
}

class OurTripScreen extends StatefulWidget {
  final String modeTitle;
  final String icons;
  final String price;
  final String time;
  final String language;
  final String source;
  final String destination;
  final String mode;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;
  final List<TripStep> tripSteps;

  const OurTripScreen({
    super.key,
    required this.modeTitle,
    required this.icons,
    required this.price,
    required this.time,
    this.language = 'English',
    this.source = '',
    this.destination = '',
    this.mode = 'Public',
    this.sourceLat,
    this.sourceLng,
    this.destLat,
    this.destLng,
    this.tripSteps = const [],
  });

  @override
  State<OurTripScreen> createState() => _OurTripScreenState();
}

class _OurTripScreenState extends State<OurTripScreen>
    with TickerProviderStateMixin {
  static const Color _orange = Color(0xFFE28A2B);
  static const LatLng _lahoreCenter = LatLng(31.5204, 74.3587);

  final MapController _mapController = MapController();

  bool _themeDarkMode = false;
  bool _loading = true;
  int _activeStep = 0;
  LatLng? _userLocation;
  List<_Segment> _segments = [];
  String _shieldStatus = 'AI Shield route watch ready';
  bool _shieldAlert = false;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  bool get _screenDark => _themeDarkMode;
  Color get _bg => _screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4);
  Color get _card => _screenDark ? const Color(0xFF1A1A1A) : Colors.white;
  Color get _textPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _textSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _textMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _border => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _softSurface => _screenDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04);

  String _t(String ur, String ro, String en) {
    final lang = widget.language.trim().toLowerCase();
    if (lang == 'urdu') return ur;
    if (lang == 'roman urdu') return ro;
    return en;
  }

  @override
  void initState() {
    super.initState();
    _loadScreenTheme();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _fetchUserLocation();
    _buildSegments();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadScreenTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _themeDarkMode = prefs.getBool('dark_mode') ?? false);
  }

  Future<void> _fetchUserLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 8));
      if (mounted) {
        setState(() => _userLocation = LatLng(pos.latitude, pos.longitude));
        await _checkAiShieldDeviation(pos.latitude, pos.longitude);
      }
    } catch (_) {}
  }



  Future<void> _checkAiShieldDeviation(double lat, double lon) async {
    try {
      final result = await AiShieldService.instance.detectPathDeviation(
        currentLat: lat,
        currentLon: lon,
      );
      if (!mounted) return;
      setState(() {
        _shieldStatus = result.message;
        _shieldAlert = result.shouldAlert;
      });
      if (result.shouldAlert) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message, style: const TextStyle(fontWeight: FontWeight.w800)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {}
  }

  // ══════════════════════════════════════════════════════════════════
  //  Build route segments — fail-safe, never blank map only
  // ══════════════════════════════════════════════════════════════════
  Future<void> _buildSegments() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final List<_Segment> segs = [];
    final rawSteps = widget.tripSteps.isNotEmpty
        ? widget.tripSteps
        : <TripStep>[
      TripStep(
        mode: widget.mode.trim().isNotEmpty ? widget.mode.trim() : 'Route',
        from: widget.source.trim().isNotEmpty ? widget.source.trim() : 'Source',
        to: widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Destination',
        color: _stepColor(widget.mode),
        icon: _modeIcon(widget.mode),
        fareRs: 0,
        timeMin: 0,
        fromLatLng: _directSourceLatLng,
        toLatLng: _directDestLatLng,
      ),
    ];

    LatLng? previousTo;
    for (int i = 0; i < rawSteps.length; i++) {
      final step = rawSteps[i];
      LatLng? fromLL = step.fromLatLng ??
          previousTo ??
          _directIfSource(step.from) ??
          _latLngForName(step.from) ??
          await _firebaseLookup(step.from);
      LatLng? toLL = step.toLatLng ??
          _directIfDestination(step.to) ??
          _latLngForName(step.to) ??
          await _firebaseLookup(step.to);

      // If the step is a middle step and only one side is missing, keep path joined.
      if (fromLL == null && previousTo != null) fromLL = previousTo;
      if (toLL == null && i + 1 < rawSteps.length) {
        toLL = rawSteps[i + 1].fromLatLng ??
            _latLngForName(rawSteps[i + 1].from) ??
            await _firebaseLookup(rawSteps[i + 1].from);
      }

      // Final safety: never let OurTripScreen show only map tiles.
      fromLL ??= _fallbackPoint(i, isSource: true);
      toLL ??= _fallbackPoint(i, isSource: false);

      final fixedStep = TripStep(
        mode: step.mode.trim().isNotEmpty ? step.mode.trim() : widget.mode,
        from: step.from.trim().isNotEmpty ? step.from.trim() : widget.source,
        to: step.to.trim().isNotEmpty ? step.to.trim() : widget.destination,
        color: _stepColor(step.mode),
        icon: _modeIcon(step.mode),
        fareRs: step.fareRs,
        timeMin: step.timeMin,
        fromLatLng: fromLL,
        toLatLng: toLL,
        intermediateStops: step.intermediateStops,
      );

      final isWalk = fixedStep.mode.toLowerCase().contains('walk');
      final pts = isWalk
          ? <LatLng>[fromLL, toLL]
          : (await _osrmRoute(fromLL, toLL) ?? <LatLng>[fromLL, toLL]);

      segs.add(_Segment(
        step: fixedStep,
        from: fromLL,
        to: toLL,
        polyline: pts.length >= 2 ? pts : <LatLng>[fromLL, toLL],
      ));
      previousTo = toLL;
    }

    if (!mounted) return;
    setState(() {
      _segments = segs;
      _activeStep = 0;
      _loading = false;
    });
    _fitAll();
  }

  LatLng? get _directSourceLatLng {
    if (widget.sourceLat != null && widget.sourceLng != null) {
      return LatLng(widget.sourceLat!, widget.sourceLng!);
    }
    return null;
  }

  LatLng? get _directDestLatLng {
    if (widget.destLat != null && widget.destLng != null) {
      return LatLng(widget.destLat!, widget.destLng!);
    }
    return null;
  }

  LatLng? _directIfSource(String name) {
    if (_sameName(name, widget.source)) return _directSourceLatLng;
    return null;
  }

  LatLng? _directIfDestination(String name) {
    if (_sameName(name, widget.destination)) return _directDestLatLng;
    return null;
  }

  LatLng _fallbackPoint(int index, {required bool isSource}) {
    // Small deterministic offsets around Lahore center. This prevents a blank map
    // even for custom/private addresses that are not present in the stop table.
    final offset = (index + 1) * 0.012;
    return LatLng(
      _lahoreCenter.latitude + (isSource ? -offset : offset),
      _lahoreCenter.longitude + (isSource ? -offset : offset),
    );
  }

  Future<List<LatLng>?> _osrmRoute(LatLng src, LatLng dst) async {
    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
            '${src.longitude},${src.latitude};${dst.longitude},${dst.latitude}'
            '?overview=full&geometries=geojson',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final routes = data['routes'] as List?;
      if (routes == null || routes.isEmpty) return null;
      final coords = routes[0]['geometry']['coordinates'] as List;
      return coords
          .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<LatLng?> _firebaseLookup(String name) async {
    if (name.trim().isEmpty) return null;
    final db = FirebaseFirestore.instance;
    final cols = [
      'metro_bus_stations',
      'orange_line_stations',
      'electric_bus_stops',
      'interchange_points',
      'speedo_bus_routes',
      'feeder_bus_routes',
      'qingqi_van_routes',
    ];

    for (final col in cols) {
      try {
        final q = await db
            .collection(col)
            .where('stop_name', isEqualTo: name)
            .limit(1)
            .get();
        if (q.docs.isNotEmpty) {
          final d = q.docs.first.data();
          final lat = _toDouble(d['lat'] ?? d['latitude']);
          final lng = _toDouble(d['lon'] ?? d['lng'] ?? d['longitude']);
          if (lat != null && lng != null) return LatLng(lat, lng);
        }
      } catch (_) {}
    }
    return null;
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString());
  }

  bool _sameName(String a, String b) =>
      a.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
          b.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  // ══════════════════════════════════════════════════════════════════
  //  Offline Lahore coordinates — common stops/areas
  // ══════════════════════════════════════════════════════════════════
  static const Map<String, LatLng> _lahoreStops = {
    'Abid Market': LatLng(31.5368, 74.2938),
    'Adda Plot (Thokar Bypass)': LatLng(31.3698, 74.2688),
    'Akbar Chowk': LatLng(31.4888, 74.2458),
    'Ali Town': LatLng(31.4455, 74.2735),
    'Ali Town Terminal': LatLng(31.4455, 74.2735),
    'Allama Iqbal Town': LatLng(31.5025, 74.3195),
    'Airport': LatLng(31.5216, 74.4036),
    'Anarkali': LatLng(31.5682, 74.3582),
    'Atari Saroba': LatLng(31.4845, 74.347),
    'Awan Town': LatLng(31.494, 74.3175),
    'Azadi Chowk': LatLng(31.5998, 74.3188),
    'Babu Sabu Interchange': LatLng(31.6302, 74.3712),
    'Badami Bagh': LatLng(31.5908, 74.3438),
    'Badami Bagh Terminal': LatLng(31.5908, 74.3438),
    'Bagh-e-Jinnah': LatLng(31.5518, 74.3088),
    'Baghbanpura': LatLng(31.5888, 74.3958),
    'Bahria Town': LatLng(31.4378, 74.2698),
    'Bahria Town Gate': LatLng(31.4378, 74.2698),
    'Barkat Market': LatLng(31.5178, 74.3288),
    'Bedian Road Chowk': LatLng(31.4458, 74.2848),
    'Bhatti Chowk': LatLng(31.5935, 74.3205),
    'Bund Road': LatLng(31.5228, 74.3418),
    'Campus Bridge': LatLng(31.5098, 74.2668),
    'Canal': LatLng(31.549, 74.328),
    'Canal View': LatLng(31.4655, 74.2932),
    'Cantt': LatLng(31.55, 74.36),
    'Charing Cross': LatLng(31.5458, 74.3028),
    'Chauburji': LatLng(31.5495, 74.3635),
    'Chungi Amar Sidhu': LatLng(31.4975, 74.344),
    'Civil Secretariat': LatLng(31.5828, 74.3225),
    'DHA': LatLng(31.4698, 74.3058),
    'DHA Phase 1': LatLng(31.4698, 74.3058),
    'DHA Phase 5': LatLng(31.4618, 74.2988),
    'DHA Phase 6': LatLng(31.4538, 74.2918),
    'Data Darbar': LatLng(31.5783, 74.3079),
    'Dera Gujran': LatLng(31.6192, 74.4258),
    'Dera Gujran Terminal': LatLng(31.6192, 74.4258),
    'Dullu Khurd': LatLng(31.4645, 74.3515),
    'Emporium Mall': LatLng(31.4882, 74.3178),
    'Expo Centre': LatLng(31.4868, 74.3168),
    'Expo Centre Lahore': LatLng(31.4868, 74.3168),
    'Faisal Town': LatLng(31.516, 74.352),
    'Ferozepur Road': LatLng(31.5, 74.28),
    'Firdous Market': LatLng(31.4988, 74.3298),
    'GPO': LatLng(31.5622, 74.374),
    'Gajjumata': LatLng(31.4578, 74.353),
    'Gajjumata Terminal': LatLng(31.4578, 74.353),
    'Garden Town': LatLng(31.5128, 74.2698),
    'Ghazi Chowk': LatLng(31.5042, 74.3425),
    'Gulberg': LatLng(31.52, 74.345),
    'Gulberg Main Boulevard': LatLng(31.5298, 74.3578),
    'Gulshan-e-Ravi': LatLng(31.542, 74.3578),
    'Hanjarwal': LatLng(31.475, 74.301),
    'Harbanspura': LatLng(31.5778, 74.4048),
    'Ichhra': LatLng(31.5278, 74.2848),
    'Ichra': LatLng(31.5545, 74.3272),
    'Iqbal Town': LatLng(31.5025, 74.3195),
    'Islam Park': LatLng(31.6092, 74.4158),
    'Ittefaq Hospital': LatLng(31.5172, 74.3392),
    'Janazgah': LatLng(31.5718, 74.3248),
    'Johar Town': LatLng(31.4818, 74.3108),
    'Johar Town Chowk': LatLng(31.4818, 74.3108),
    'Kalma Chowk': LatLng(31.537, 74.333),
    'Kamahan': LatLng(31.491, 74.3455),
    'Katchery': LatLng(31.588, 74.3215),
    'Khatam-e-Nabuwat': LatLng(31.508, 74.3295),
    'Kot Lakhpat': LatLng(31.4838, 74.3148),
    'Lahore Railway Station': LatLng(31.5728, 74.3818),
    'Lahore Zoo': LatLng(31.5488, 74.3058),
    'Liberty': LatLng(31.5048, 74.3358),
    'Liberty Chowk': LatLng(31.5048, 74.3358),
    'MAO College': LatLng(31.5772, 74.3235),
    'Mall Road': LatLng(31.56, 74.33),
    'Manga Mandi': LatLng(31.2985, 74.2418),
    'Minar-e-Pakistan': LatLng(31.5923, 74.31),
    'Model Town': LatLng(31.53, 74.3355),
    'Mozang': LatLng(31.5338, 74.2908),
    'Mughalpura': LatLng(31.5718, 74.3988),
    'Multan Chungi': LatLng(31.4798, 74.3228),
    'Naseerabad': LatLng(31.5235, 74.3375),
    'New Garden Town': LatLng(31.5128, 74.2698),
    'Niazi Chowk': LatLng(31.612, 74.316),
    'Nishtar Colony': LatLng(31.4778, 74.3485),
    'Qaddafi Stadium': LatLng(31.543, 74.33),
    'Qainchi': LatLng(31.5108, 74.3408),
    'Qartaba Chowk': LatLng(31.5665, 74.3258),
    'Railway Station': LatLng(31.5728, 74.3818),
    'Raiwind': LatLng(31.2475, 74.2168),
    'Ravi Road': LatLng(31.58, 74.33),
    'Sabzazar': LatLng(31.5038, 74.3258),
    'Salahudin Road': LatLng(31.5132, 74.3338),
    'Samanabad': LatLng(31.5325, 74.3498),
    'Shahdara': LatLng(31.618, 74.3142),
    'Shahdara Terminal': LatLng(31.618, 74.3142),
    'Shalamar Garden': LatLng(31.594, 74.401),
    'Shama': LatLng(31.5605, 74.3265),
    'Thokar': LatLng(31.4558, 74.2832),
    'Thokar Niaz Baig': LatLng(31.4558, 74.2832),
    'Timber Market': LatLng(31.6065, 74.317),
    'Township': LatLng(31.4858, 74.2428),
    'UET': LatLng(31.5835, 74.3908),
    'Valencia': LatLng(31.3978, 74.2748),
    'Valencia Town': LatLng(31.3978, 74.2748),
    'Wahdat Road': LatLng(31.4845, 74.3092),
    'Wapda Town': LatLng(31.4678, 74.2968),
    'Youhanabad': LatLng(31.471, 74.35),
  };

  LatLng? _latLngForName(String name) {
    final q = name.trim().toLowerCase();
    if (q.isEmpty) return null;

    for (final e in _lahoreStops.entries) {
      if (e.key.toLowerCase() == q) return e.value;
    }
    for (final e in _lahoreStops.entries) {
      final k = e.key.toLowerCase();
      if (k.contains(q) || q.contains(k)) return e.value;
    }
    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  Helpers
  // ══════════════════════════════════════════════════════════════════
  Color _stepColor(String mode) {
    final m = mode.toLowerCase();
    if (m.contains('walk')) return const Color(0xFF95A5A6);
    if (m.contains('metro')) return const Color(0xFF27AE60);
    if (m.contains('orange')) return const Color(0xFFE67E22);
    if (m.contains('electric')) return const Color(0xFF2980B9);
    if (m.contains('feeder')) return const Color(0xFF16A085);
    if (m.contains('speedo')) return const Color(0xFF8E44AD);
    if (m.contains('qingqi') || m.contains('van')) return const Color(0xFFF39C12);
    if (m.contains('rickshaw') ||
        m.contains('bike') ||
        m.contains('car') ||
        m.contains('private')) {
      return const Color(0xFFE74C3C);
    }
    return _orange;
  }

  IconData _modeIcon(String mode) {
    final m = mode.toLowerCase();
    if (m.contains('walk')) return Icons.directions_walk_rounded;
    if (m.contains('orange')) return Icons.train_rounded;
    if (m.contains('metro')) return Icons.directions_bus_rounded;
    if (m.contains('electric')) return Icons.directions_bus_filled_rounded;
    if (m.contains('feeder')) return Icons.airport_shuttle_rounded;
    if (m.contains('speedo')) return Icons.directions_bus_filled_rounded;
    if (m.contains('qingqi') || m.contains('van')) return Icons.electric_rickshaw_rounded;
    if (m.contains('rickshaw')) return Icons.electric_rickshaw_rounded;
    if (m.contains('bike')) return Icons.motorcycle_rounded;
    if (m.contains('car') || m.contains('private')) return Icons.directions_car_rounded;
    return Icons.route_rounded;
  }

  List<TripStep> get _displaySteps => _segments.map((s) => s.step).toList();

  TripStep? get _currentStep {
    final steps = _displaySteps;
    if (steps.isEmpty) return null;
    final safeIndex = _activeStep.clamp(0, steps.length - 1);
    return steps[safeIndex];
  }

  LatLng get _mapCenter {
    if (_segments.isNotEmpty) {
      final all = _segments.expand((s) => s.polyline).toList();
      if (all.isNotEmpty) {
        double lat = 0, lng = 0;
        for (final p in all) {
          lat += p.latitude;
          lng += p.longitude;
        }
        return LatLng(lat / all.length, lng / all.length);
      }
    }
    return _lahoreCenter;
  }

  String _stepInstruction(TripStep step) {
    final mode = step.mode.trim().isEmpty ? 'Route' : step.mode.trim();
    final from = step.from.trim().isEmpty ? widget.source : step.from.trim();
    final to = step.to.trim().isEmpty ? widget.destination : step.to.trim();

    if (mode.toLowerCase().contains('walk')) {
      return _t(
        '$from سے $to تک پیدل جائیں',
        '$from se $to tak paidal jayen',
        'Walk from $from to $to',
      );
    }
    return _t(
      '$from سے $to تک $mode سے جائیں',
      '$from se $to tak $mode se jayen',
      'Take $mode from $from to $to',
    );
  }

  void _fitAll() {
    if (_segments.isEmpty) return;
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final all = _segments.expand((s) => s.polyline).toList();
      if (all.length < 2) {
        _mapController.move(all.first, 14);
        return;
      }

      double minLat = all.first.latitude;
      double maxLat = all.first.latitude;
      double minLng = all.first.longitude;
      double maxLng = all.first.longitude;
      for (final p in all) {
        minLat = min(minLat, p.latitude);
        maxLat = max(maxLat, p.latitude);
        minLng = min(minLng, p.longitude);
        maxLng = max(maxLng, p.longitude);
      }

      try {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds(LatLng(minLat, minLng), LatLng(maxLat, maxLng)),
            padding: const EdgeInsets.fromLTRB(44, 170, 44, 275),
          ),
        );
      } catch (_) {
        _mapController.move(LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2), 13);
      }
    });
  }

  String _short(String value, {int maxLen = 22}) {
    if (value.length <= maxLen) return value;
    return '${value.substring(0, maxLen - 1)}…';
  }

  // ══════════════════════════════════════════════════════════════════
  //  UI
  // ══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final activeStep = _currentStep;
    final steps = _displaySteps;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned.fill(child: _buildMap()),
          if (_loading) _buildLoadingOverlay(),
          if (!_loading && activeStep != null) _buildTopInstruction(activeStep),
          if (!_loading && steps.length > 1) _buildStepDots(steps),
          if (!_loading) _buildAiShieldTripPanel(),
          _buildCancelButton(activeStep != null),
          if (!_loading) _buildFloatingButtons(steps, bottomInset),
          if (!_loading) _buildModeLegend(bottomInset),
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomInset + 10,
            child: _buildBottomPanel(steps),
          ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _mapCenter,
        initialZoom: 13,
        minZoom: 5,
        maxZoom: 18,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.golahore.app',
        ),
        if (_segments.isNotEmpty)
          PolylineLayer(
            polylines: _segments.asMap().entries.expand((entry) {
              final index = entry.key;
              final seg = entry.value;
              final active = index == _activeStep;
              final color = seg.step.color.withOpacity(active ? 0.95 : 0.42);
              final width = active ? 6.0 : 3.5;
              if (seg.step.mode.toLowerCase().contains('walk')) {
                return _dottedPolyline(seg.polyline, color, width);
              }
              return [
                Polyline(
                  points: seg.polyline,
                  color: color,
                  strokeWidth: width,
                  borderColor: Colors.black.withOpacity(0.22),
                  borderStrokeWidth: 1.4,
                ),
              ];
            }).toList(),
          ),
        MarkerLayer(markers: _buildMarkers()),
        const RichAttributionWidget(
          attributions: [TextSourceAttribution('OpenStreetMap contributors')],
        ),
      ],
    );
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];
    if (_segments.isNotEmpty) {
      markers.add(
        Marker(
          point: _segments.first.from,
          width: 170,
          height: 78,
          child: _locationMarker(
            label: widget.source.trim().isNotEmpty ? widget.source : _segments.first.step.from,
            color: const Color(0xFF27AE60),
            icon: Icons.trip_origin_rounded,
          ),
        ),
      );
      markers.add(
        Marker(
          point: _segments.last.to,
          width: 170,
          height: 78,
          child: _locationMarker(
            label: widget.destination.trim().isNotEmpty ? widget.destination : _segments.last.step.to,
            color: _orange,
            icon: Icons.location_on_rounded,
          ),
        ),
      );
      for (int i = 0; i < _segments.length; i++) {
        final seg = _segments[i];
        markers.add(
          Marker(
            point: seg.from,
            width: 42,
            height: 42,
            child: GestureDetector(
              onTap: () => _goToStep(i),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: seg.step.color.withOpacity(i == _activeStep ? 0.95 : 0.78),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8)],
                ),
                child: Icon(seg.step.icon, color: Colors.white, size: 18),
              ),
            ),
          ),
        );
      }
    }

    if (_userLocation != null) {
      markers.add(
        Marker(
          point: _userLocation!,
          width: 54,
          height: 54,
          child: AnimatedBuilder(
            animation: _pulseAnim,
            builder: (_, __) => Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 46 * _pulseAnim.value,
                  height: 46 * _pulseAnim.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent.withOpacity(0.18 * _pulseAnim.value),
                    border: Border.all(color: Colors.blueAccent.withOpacity(0.5), width: 1.5),
                  ),
                ),
                Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blueAccent,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: const [BoxShadow(color: Colors.blueAccent, blurRadius: 8)],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return markers;
  }

  Widget _locationMarker({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 5)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 12),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  _short(label, maxLen: 18),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.location_on_rounded, color: color, size: 26),
      ],
    );
  }

  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(color: _orange, strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Text(
                  _t('راستہ بن رہا ہے...', 'Rasta ban raha hai...', 'Building full trip path...'),
                  style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopInstruction(TripStep step) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: step.color.withOpacity(0.94),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.36), blurRadius: 14, offset: const Offset(0, 5))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), shape: BoxShape.circle),
                    child: Icon(step.icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.mode,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _stepInstruction(step),
                          style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.25), borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      step.timeMin > 0 ? '${step.timeMin} min' : widget.time,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              if (_activeStep + 1 < _displaySteps.length) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_t("پھر", "Phir", "Then")}: ${_displaySteps[_activeStep + 1].mode} ${_t("سے", "se", "from")} ${_displaySteps[_activeStep + 1].from}',
                          style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 11, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepDots(List<TripStep> steps) {
    return Positioned(
      top: 132,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Colors.black.withOpacity(0.68), borderRadius: BorderRadius.circular(20)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: steps.asMap().entries.map((e) {
              final active = e.key == _activeStep;
              return GestureDetector(
                onTap: () => _goToStep(e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: active ? e.value.color : Colors.white38, borderRadius: BorderRadius.circular(4)),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }


  Widget _buildAiShieldTripPanel() {
    return Positioned(
      left: 12,
      right: 82,
      top: 168,
      child: SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: (_shieldAlert ? Colors.redAccent : const Color(0xFFFFD700)).withOpacity(0.92),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Icon(_shieldAlert ? Icons.warning_amber_rounded : Icons.verified_user_rounded, color: Colors.white, size: 17),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _shieldStatus,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, height: 1.2),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SafetyModeScreen(language: widget.language))),
                child: const Icon(Icons.sos_rounded, color: Colors.white, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCancelButton(bool hasActiveStep) {
    return Positioned(
      top: hasActiveStep ? 144 : 50,
      right: 12,
      child: SafeArea(
        child: ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black.withOpacity(0.75),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            elevation: 0,
          ),
          child: const Text(
            'Cancel Trip',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingButtons(List<TripStep> steps, double bottomInset) {
    return Positioned(
      right: 12,
      bottom: bottomInset + 228,
      child: Column(
        children: [
          _fab(
            icon: Icons.my_location_rounded,
            color: _userLocation != null ? Colors.blueAccent : Colors.black87,
            onTap: () {
              final target = _userLocation ?? _mapCenter;
              _mapController.move(target, 15);
              if (_userLocation == null) _fetchUserLocation();
            },
          ),
          if (_activeStep + 1 < steps.length) ...[
            const SizedBox(height: 10),
            _fab(
              icon: Icons.skip_next_rounded,
              color: steps[_activeStep + 1].color,
              onTap: () => _goToStep(_activeStep + 1),
            ),
          ],
          if (_activeStep > 0) ...[
            const SizedBox(height: 10),
            _fab(
              icon: Icons.skip_previous_rounded,
              color: steps[_activeStep - 1].color,
              onTap: () => _goToStep(_activeStep - 1),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fab({required IconData icon, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.45)),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8)],
        ),
        child: Icon(icon, color: Colors.white, size: 23),
      ),
    );
  }

  Widget _buildModeLegend(double bottomInset) {
    final modes = <String, Color>{};
    for (final s in _displaySteps) {
      modes[s.mode] = s.color;
    }
    if (modes.isEmpty) return const SizedBox.shrink();

    return Positioned(
      left: 12,
      right: 70,
      bottom: bottomInset + 212,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: modes.entries.map((e) {
            return Container(
              margin: const EdgeInsets.only(right: 7),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.72),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: e.value.withOpacity(0.8)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: e.value, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(e.key, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBottomPanel(List<TripStep> steps) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.36,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: _card.withOpacity(0.98),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _border, width: 1.2),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 22, offset: const Offset(0, -4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.modeTitle.trim().isNotEmpty ? widget.modeTitle : 'Full Trip Path',
                          style: TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.w900),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${widget.source} → ${widget.destination}',
                          style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(widget.price, style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w900)),
                      Text(widget.time, style: const TextStyle(color: Color(0xFF27AE60), fontSize: 13, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: steps.length,
                  separatorBuilder: (_, __) => Icon(Icons.arrow_forward_ios_rounded, color: _textMuted, size: 12),
                  itemBuilder: (_, i) {
                    final s = steps[i];
                    final active = i == _activeStep;
                    return GestureDetector(
                      onTap: () => _goToStep(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 180,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: active ? s.color.withOpacity(0.14) : _softSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: active ? s.color : _border, width: active ? 1.6 : 1),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                              child: Icon(s.icon, color: Colors.white, size: 17),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(s.mode, style: TextStyle(color: active ? s.color : _textPrimary, fontSize: 12, fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 2),
                                  Text('${_short(s.from, maxLen: 16)} → ${_short(s.to, maxLen: 16)}', style: TextStyle(color: _textSecondary, fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                                  if (s.timeMin > 0 || s.fareRs > 0)
                                    Text('${s.timeMin} min • Rs ${s.fareRs}', style: TextStyle(color: _textMuted, fontSize: 10), overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF21A65B),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TripCompletionScreen(
                        price: widget.price,
                        time: widget.time,
                        language: widget.language,
                        source: widget.source,
                        destination: widget.destination,
                        mode: widget.mode,
                      ),
                    ),
                  ),
                  child: Text(
                    _t('سفر مکمل', 'Trip Mukammal', 'TRIP COMPLETE'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  void _goToStep(int index) {
    if (index < 0 || index >= _segments.length) return;
    setState(() => _activeStep = index);
    final seg = _segments[index];
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(seg.from, seg.to),
          padding: const EdgeInsets.fromLTRB(44, 180, 44, 280),
        ),
      );
    } catch (_) {
      _mapController.move(seg.from, 15);
    }
  }

  List<Polyline> _dottedPolyline(List<LatLng> points, Color color, double width) {
    if (points.length < 2) return [];
    final result = <Polyline>[];
    for (int i = 0; i < points.length - 1; i++) {
      if (i.isEven) {
        result.add(Polyline(points: [points[i], points[i + 1]], color: color, strokeWidth: width));
      }
    }
    if (result.isEmpty) {
      result.add(Polyline(points: points, color: color, strokeWidth: width));
    }
    return result;
  }
}
