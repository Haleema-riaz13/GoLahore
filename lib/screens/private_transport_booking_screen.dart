// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — private_transport_booking_screen.dart  [CORRECTED]
//
//  Place in: lib/screens/private_transport_booking_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'help_support_screen.dart';
import 'safety_mode_screen.dart';
import 'search_routes_screen.dart';
import 'transport_mode_screen.dart';
import 'user_mode_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  CONSTANTS
// ══════════════════════════════════════════════════════════════════════

const double _kLahoreLat = 31.5204;
const double _kLahoreLng = 74.3587;
const double _kLahoreLatMin = 31.3;
const double _kLahoreLatMax = 31.7;
const double _kLahoreLngMin = 74.0;
const double _kLahoreLngMax = 74.7;
const double _kWaitRatePerMinute = 3.0;

bool _isInsideLahoreBounds(double? lat, double? lng) {
  if (lat == null || lng == null) return false;
  if (lat == 0 || lng == 0) return false;
  return lat >= _kLahoreLatMin &&
      lat <= _kLahoreLatMax &&
      lng >= _kLahoreLngMin &&
      lng <= _kLahoreLngMax;
}

const String _kLahoreOnlyMessage = 'GoLahore is currently available only inside Lahore.';


// Offline Lahore landmark fallback used when the screen is opened from
// Route Result / Hybrid screens and online geocoding is slow or fails.
const Map<String, List<double>> _kKnownLahorePlaces = {
  'lahore zoo': [31.5563, 74.3264],
  'zoo': [31.5563, 74.3264],
  'data darbar': [31.5789, 74.3106],
  'data darbar lahore': [31.5789, 74.3106],
  'anarkali': [31.5682, 74.3582],
  'gpo': [31.5689, 74.3082],
  'gpo station': [31.5689, 74.3082],
  'mall road': [31.5578, 74.3248],
  'liberty': [31.5108, 74.3441],
  'liberty market': [31.5108, 74.3441],
  'kalma chowk': [31.5370, 74.3330],
  'model town': [31.5300, 74.3355],
  'shahdara terminal': [31.6180, 74.3142],
  'gajjumata terminal': [31.4578, 74.3530],
  'ali town terminal': [31.4455, 74.2735],
  'dera gujran terminal': [31.6192, 74.4258],
  'thokar niaz baig': [31.4558, 74.2832],
  'ucp': [31.4479, 74.2682],
  'university of central punjab': [31.4479, 74.2682],
  'emporium mall': [31.4678, 74.2659],
  'expo centre': [31.4706, 74.2547],
  'badshahi mosque': [31.5880, 74.3090],
  'minar e pakistan': [31.5925, 74.3095],
  'railway station': [31.5743, 74.3360],
  'lahore railway station': [31.5743, 74.3360],
};

LatLng? _knownLahorePlaceLatLng(String value) {
  final clean = value.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ');
  if (clean.isEmpty) return null;
  for (final entry in _kKnownLahorePlaces.entries) {
    if (clean == entry.key || clean.contains(entry.key) || entry.key.contains(clean)) {
      final lat = entry.value[0];
      final lng = entry.value[1];
      if (_isInsideLahoreBounds(lat, lng)) return LatLng(lat, lng);
    }
  }
  return null;
}

LatLng _safeLahoreFallbackLatLng(
    String value, {
      LatLng? near,
      bool isDrop = false,
    }) {
  final known = _knownLahorePlaceLatLng(value);
  if (known != null) return known;

  // This fallback is only for Route Result / Hybrid prefilled flows.
  // If a public hub name is not present in our small known-place map and
  // online geocoding fails, we still keep the booking inside Lahore instead
  // of blocking a valid generated route.
  final base = near ?? const LatLng(_kLahoreLat, _kLahoreLng);
  final clean = value.toLowerCase().trim();
  var seed = isDrop ? 97 : 31;
  for (final unit in clean.codeUnits) {
    seed = (seed * 37 + unit) % 100000;
  }

  final latOffset = (((seed % 180) - 90) / 90.0) * 0.035;
  final lngOffset = (((seed ~/ 180 % 180) - 90) / 90.0) * 0.045;

  var lat = base.latitude + latOffset;
  var lng = base.longitude + lngOffset;

  lat = lat.clamp(_kLahoreLatMin + 0.01, _kLahoreLatMax - 0.01).toDouble();
  lng = lng.clamp(_kLahoreLngMin + 0.01, _kLahoreLngMax - 0.01).toDouble();

  return LatLng(lat, lng);
}


// ══════════════════════════════════════════════════════════════════════
//  SURGE ZONES
// ══════════════════════════════════════════════════════════════════════

class _SurgeZone {
  final double lat;
  final double lng;
  final double radiusMeters;
  final String name;

  const _SurgeZone(this.lat, this.lng, this.radiusMeters, this.name);
}

const List<_SurgeZone> _kSurgeZones = [
  _SurgeZone(31.5642, 74.3115, 1200, 'Shahdara'),
  _SurgeZone(31.4210, 74.2755, 1000, 'Thokar Niaz Baig'),
  _SurgeZone(31.5197, 74.3431, 800, 'Barkat Market'),
  _SurgeZone(31.5269, 74.3400, 700, 'Liberty Market'),
  _SurgeZone(31.4700, 74.4018, 900, 'DHA Toll Plaza'),
  _SurgeZone(31.5488, 74.3210, 800, 'Kalma Chowk'),
  _SurgeZone(31.5560, 74.3740, 700, 'MM Alam Road'),
  _SurgeZone(31.5820, 74.3290, 600, 'Wapda Town'),
];

bool _isInSurgeZone(LatLng point) {
  for (final zone in _kSurgeZones) {
    final distM = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      zone.lat,
      zone.lng,
    );
    if (distM <= zone.radiusMeters) return true;
  }
  return false;
}

String? _getSurgeZoneName(LatLng point) {
  for (final zone in _kSurgeZones) {
    final distM = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      zone.lat,
      zone.lng,
    );
    if (distM <= zone.radiusMeters) return zone.name;
  }
  return null;
}

// ══════════════════════════════════════════════════════════════════════
//  PROMO CODES
// ══════════════════════════════════════════════════════════════════════

class _Promo {
  final int discount;
  final String type;
  final String label;

  const _Promo({
    required this.discount,
    required this.type,
    required this.label,
  });

  double apply(double fare) {
    if (type == 'percent') return fare * (1 - discount / 100);
    return (fare - discount).clamp(0, double.infinity);
  }
}

const Map<String, _Promo> _kPromoCodes = {
  'GOLAHORE50': _Promo(discount: 50, type: 'flat', label: 'Rs. 50 off'),
  'NEWUSER20': _Promo(discount: 20, type: 'percent', label: '20% off'),
  'EID2025': _Promo(discount: 100, type: 'flat', label: 'Rs. 100 off'),
  'WELCOME30': _Promo(discount: 30, type: 'flat', label: 'Rs. 30 off'),
};

// ══════════════════════════════════════════════════════════════════════
//  MODELS
// ══════════════════════════════════════════════════════════════════════

class _DriverOffer {
  final String driverId;
  final String driverName;
  final String vehicleModel;
  final String vehicleNumber;
  final String driverPhone;
  final double rating;
  final int offerFare;
  final int etaMin;
  final IconData vehicleIcon;
  final Color vehicleColor;
  final double? driverLat;
  final double? driverLng;
  final double? heading;
  final String profileUrl;

  const _DriverOffer({
    required this.driverId,
    required this.driverName,
    required this.vehicleModel,
    required this.vehicleNumber,
    this.driverPhone = '',
    required this.rating,
    required this.offerFare,
    required this.etaMin,
    required this.vehicleIcon,
    required this.vehicleColor,
    this.driverLat,
    this.driverLng,
    this.heading,
    this.profileUrl = '',
  });
}

class _PlaceSuggestion {
  final String placeId;
  final String mainText;
  final String secondaryText;

  const _PlaceSuggestion({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
  });
}

class _Vehicle {
  final String key;
  final IconData icon;
  final Color color;
  final int baseFarePerKm;
  final int minimumFare;
  final double avgSpeedKmh;

  const _Vehicle({
    required this.key,
    required this.icon,
    required this.color,
    required this.baseFarePerKm,
    required this.minimumFare,
    required this.avgSpeedKmh,
  });

  int calculateSmartFare(
      double km,
      int estMinutes, {
        bool inSurgeZone = false,
      }) {
    if (km < 2.0) {
      return inSurgeZone ? (minimumFare * 1.5).ceil() : minimumFare;
    }

    final distanceCost = km * baseFarePerKm;
    final timeCost = estMinutes * _kWaitRatePerMinute;

    double trafficFactor = 1.0;
    final hour = DateTime.now().hour;
    if ((hour >= 8 && hour <= 11) || (hour >= 17 && hour <= 21)) {
      trafficFactor = 1.25;
    }

    final surgeFactor = inSurgeZone ? 1.5 : 1.0;
    final total = (minimumFare + distanceCost + timeCost) * trafficFactor * surgeFactor;

    return ((total / 10).round() * 10).toInt();
  }

  int estimateMinutes(double km) {
    return (km / avgSpeedKmh * 60).round().clamp(3, 90);
  }
}

const List<_Vehicle> _kVehicles = [
  _Vehicle(
    key: 'Bike',
    icon: Icons.motorcycle_rounded,
    color: Color(0xFF2ECC71),
    baseFarePerKm: 25,
    minimumFare: 80,
    avgSpeedKmh: 30,
  ),
  _Vehicle(
    key: 'Rickshaw',
    icon: Icons.electric_rickshaw_rounded,
    color: Color(0xFF3498DB),
    baseFarePerKm: 40,
    minimumFare: 120,
    avgSpeedKmh: 22,
  ),
  _Vehicle(
    key: 'Car',
    icon: Icons.directions_car_filled_rounded,
    color: Color(0xFFE28A2B),
    baseFarePerKm: 65,
    minimumFare: 200,
    avgSpeedKmh: 25,
  ),
];

// ══════════════════════════════════════════════════════════════════════
//  MAIN SCREEN
// ══════════════════════════════════════════════════════════════════════

class PrivateTransportBookingScreen extends StatefulWidget {
  final String language;
  final String? initialPickup;
  final String? initialDrop;
  final double? initialPickupLat;
  final double? initialPickupLng;
  final double? initialDropLat;
  final double? initialDropLng;

  final String? initialVehicleType;
  final int? initialFareRs;
  final int? initialTimeMin;
  final double? initialDistanceKm;

  const PrivateTransportBookingScreen({
    super.key,
    this.language = 'English',
    this.initialPickup,
    this.initialDrop,
    this.initialPickupLat,
    this.initialPickupLng,
    this.initialDropLat,
    this.initialDropLng,
    this.initialVehicleType,
    this.initialFareRs,
    this.initialTimeMin,
    this.initialDistanceKm,
  });

  @override
  State<PrivateTransportBookingScreen> createState() =>
      _PrivateTransportBookingScreenState();
}

class _PrivateTransportBookingScreenState extends State<PrivateTransportBookingScreen>
    with SingleTickerProviderStateMixin {
  String _stage = 'input';

  _Vehicle? _vehicle;
  String _payment = 'Cash';
  String? _appliedPromo;
  _Promo? _promoData;

  double _distanceKm = 0;
  int _suggestedFare = 0;
  int _myFare = 0;
  int _etaMinutes = 0;
  late TextEditingController _fareCtrl;

  final Map<String, int> _vehicleEtaMap = {};
  List<_DriverOffer> _offers = [];
  _DriverOffer? _acceptedDriver;

  String _activeRideId = '';
  LatLng? _driverLatLng;
  double _driverHeading = 0.0;
  int _liveEtaMin = 0;
  double _liveDriverDistanceKm = 0.0;
  String _rideStatus = '';
  bool _passengerComingSent = false;
  bool _privateTripSaved = false;
  bool _ratingDialogShown = false;
  int _driverWaitSecondsLeft = 0;
  Timer? _driverWaitUiTimer;

  StreamSubscription? _rideListener;
  StreamSubscription<Position>? _locationStream;
  Timer? _counterOfferTimer;
  Timer? _debounce;
  bool _showRaiseFare = false;

  bool _pickupInSurge = false;
  bool _dropInSurge = false;
  String? _surgeZoneName;

  bool _isDraggingPickup = false;
  bool _initialRouteResultApplied = false;

  Future<void> _updatePickupFromMapCenter(LatLng center) async {
    if (!_isInsideLahoreBounds(center.latitude, center.longitude)) {
      if (mounted) {
        _snack(
          _t(
            'GoLahore فی الحال صرف لاہور کی حدود میں دستیاب ہے!',
            'GoLahore filhal sirf Lahore ki hadood mein available hai!',
            _kLahoreOnlyMessage,
          ),
          Colors.redAccent,
        );
        final safe = _srcLatLng ?? const LatLng(_kLahoreLat, _kLahoreLng);
        try {
          _mapCtrl.move(safe, _mapCtrl.camera.zoom);
        } catch (_) {}
      }
      return;
    }

    setState(() {
      _srcLatLng = center;
      _srcCtrl.text = 'Updating...';
    });
    final addr = await _reverseGeocode(center.latitude, center.longitude);
    if (mounted) {
      setState(() => _srcCtrl.text = addr);
    }
  }

  final MapController _mapCtrl = MapController();
  LatLng? _srcLatLng;
  LatLng? _dstLatLng;
  List<LatLng> _routePts = [];
  bool _mapReady = false;
  bool _isCentered = true;

  final _srcCtrl = TextEditingController(text: 'Fetching location...');
  final _dstCtrl = TextEditingController();
  final _promoCtrl = TextEditingController();
  final FocusNode _dstFocus = FocusNode();

  List<_PlaceSuggestion> _suggestions = [];
  bool _showSuggestions = false;
  bool _isSearching = false;
  bool _isBooking = false;

  bool _darkMode = false;
  String _currentLanguage = 'English';
  String _userName = '';
  String _userEmail = '';
  bool _isLoadingUser = true;
  bool _profileLoading = true;

  static const Color _orange = Color(0xFFE28A2B);
  static const Color _orangeLight = Color(0xFFF5A623);
  static const Color _darkBg = Color(0xFF0D0D0D);
  static const Color _darkCard = Color(0xFF1A1A1A);
  static const Color _darkSurface = Color(0xFF242424);

  Color get _bg => _darkMode ? _darkBg : const Color(0xFFF4F4F4);
  Color get _card => _darkMode ? _darkCard : Colors.white;
  Color get _surface => _darkMode ? _darkSurface : const Color(0xFFEEEEEE);
  Color get _textPrimary => _darkMode ? Colors.white : const Color(0xFF111111);
  Color get _textSecond => _darkMode ? Colors.white60 : Colors.black54;
  Color get _textHint => _darkMode ? Colors.white30 : Colors.black38;
  Color get _divider => _darkMode ? Colors.white10 : _orange.withOpacity(0.35);

  String _t(String ur, String ro, String en) {
    final l = _currentLanguage.trim().toLowerCase();
    if (l == 'urdu') return ur;
    if (l == 'roman urdu') return ro;
    return en;
  }

  bool get _hasInitialPickup => widget.initialPickup?.trim().isNotEmpty == true;
  bool get _hasInitialDrop => widget.initialDrop?.trim().isNotEmpty == true;
  bool get _hasInitialPickupCoords => _isInsideLahoreBounds(widget.initialPickupLat, widget.initialPickupLng);
  bool get _hasInitialDropCoords => _isInsideLahoreBounds(widget.initialDropLat, widget.initialDropLng);
  bool get _hasInitialRouteResultData =>
      widget.initialVehicleType?.trim().isNotEmpty == true ||
          widget.initialFareRs != null ||
          widget.initialTimeMin != null;


  bool get _screenDark => _darkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);

  @override
  void initState() {
    super.initState();
    _fareCtrl = TextEditingController();
    _currentLanguage = widget.language;

    final initialVehicle = _vehicleFromKey(widget.initialVehicleType);
    if (initialVehicle != null) {
      _vehicle = initialVehicle;
    }

    if (_hasInitialPickup) {
      _srcCtrl.text = widget.initialPickup!.trim();
    }
    if (_hasInitialDrop) {
      _dstCtrl.text = widget.initialDrop!.trim();
    }

    // When coming from Route Result or Hybrid cards, coordinates are passed
    // directly. This prevents Photon/Nominatim geocoding failures such as
    // "Please select a drop location inside Lahore" for valid places.
    if (_hasInitialPickupCoords) {
      _srcLatLng = LatLng(widget.initialPickupLat!, widget.initialPickupLng!);
      _isCentered = false;
    }
    if (_hasInitialDropCoords) {
      _dstLatLng = LatLng(widget.initialDropLat!, widget.initialDropLng!);
    }

    if (widget.initialFareRs != null && widget.initialFareRs! > 0) {
      _suggestedFare = widget.initialFareRs!;
      _myFare = widget.initialFareRs!;
      _fareCtrl.text = widget.initialFareRs!.toString();
    }

    if (widget.initialTimeMin != null && widget.initialTimeMin! > 0) {
      _etaMinutes = widget.initialTimeMin!;
      if (_vehicle != null) {
        _vehicleEtaMap[_vehicle!.key] = widget.initialTimeMin!;
      }
    }

    if (widget.initialDistanceKm != null && widget.initialDistanceKm! > 0) {
      _distanceKm = widget.initialDistanceKm!;
    }

    _fetchLocation();
    _loadThemeAndLanguage();
    _loadUserData();

    _dstFocus.addListener(() {
      if (!_dstFocus.hasFocus) {
        Future.delayed(const Duration(milliseconds: 150), () {
          if (mounted) setState(() => _showSuggestions = false);
        });
      }
    });

    if (_hasInitialPickup && _hasInitialDrop) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _prepareInitialPickupAndDrop();
        if (mounted) await _search();
      });
    }
  }

  @override
  void dispose() {
    _fareCtrl.dispose();
    _srcCtrl.dispose();
    _dstCtrl.dispose();
    _promoCtrl.dispose();
    _dstFocus.dispose();
    _debounce?.cancel();
    _rideListener?.cancel();
    _locationStream?.cancel();
    _counterOfferTimer?.cancel();
    _driverWaitUiTimer?.cancel();
    super.dispose();
  }

  _Vehicle? _vehicleFromKey(String? key) {
    if (key == null || key.trim().isEmpty) return null;
    final clean = key.trim().toLowerCase();
    for (final v in _kVehicles) {
      if (v.key.toLowerCase() == clean) return v;
    }
    return null;
  }

  Future<void> _prepareInitialPickupAndDrop() async {
    if (_hasInitialPickupCoords && mounted) {
      setState(() {
        _srcLatLng = LatLng(widget.initialPickupLat!, widget.initialPickupLng!);
        _isCentered = false;
      });
    } else if (_hasInitialPickup) {
      final src = _knownLahorePlaceLatLng(widget.initialPickup!.trim()) ??
          await _geocode(widget.initialPickup!.trim()) ??
          _safeLahoreFallbackLatLng(widget.initialPickup!.trim());
      if (mounted) {
        setState(() {
          _srcLatLng = src;
          _isCentered = false;
        });
      }
    }

    if (_hasInitialDropCoords && mounted) {
      setState(() => _dstLatLng = LatLng(widget.initialDropLat!, widget.initialDropLng!));
    } else if (_hasInitialDrop) {
      final dst = _knownLahorePlaceLatLng(widget.initialDrop!.trim()) ??
          await _geocode(widget.initialDrop!.trim()) ??
          _safeLahoreFallbackLatLng(
            widget.initialDrop!.trim(),
            near: _srcLatLng,
            isDrop: true,
          );
      if (mounted) {
        setState(() => _dstLatLng = dst);
      }
    }
  }

  Future<void> _loadThemeAndLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _darkMode = prefs.getBool('dark_mode') ?? (_screenDark));
  }

  Future<void> _saveTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', isDark);
    if (mounted) setState(() => _darkMode = isDark);
  }

  Future<void> _loadUserData() async {
    if (mounted) {
      setState(() {
        _isLoadingUser = true;
        _profileLoading = true;
      });
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await user.reload();
      } catch (_) {}
      final freshUser = FirebaseAuth.instance.currentUser;
      final authName = freshUser?.displayName?.trim().isNotEmpty == true
          ? freshUser!.displayName!.trim()
          : (freshUser?.email?.split('@').first ?? 'User');

      if (mounted) {
        setState(() {
          _userName = authName;
          _userEmail = freshUser?.email ?? user.email ?? '';
          _isLoadingUser = false;
        });
      }

      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (mounted && doc.exists) {
          final d = doc.data()!;
          final fsName = (d['name'] is String) ? (d['name'] as String).trim() : '';
          final fsEmail = (d['email'] is String) ? (d['email'] as String).trim() : '';
          setState(() {
            _userName = fsName.isNotEmpty ? fsName : authName;
            _userEmail = fsEmail.isNotEmpty ? fsEmail : (freshUser?.email ?? user.email ?? '');
          });
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _profileLoading = false;
        _isLoadingUser = false;
      });
    }
  }

  Future<void> _fetchLocation({bool triggerRecenter = false}) async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) {
        if (!_hasInitialPickup) _setDefaultLocation();
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      if (!mounted) return;

      LatLng liveCoord = LatLng(pos.latitude, pos.longitude);

      if (!_isInsideLahoreBounds(liveCoord.latitude, liveCoord.longitude)) {
        if (!_hasInitialPickup) _setDefaultLocation();
        if (mounted) {
          _snack(
            _t(
              'آپ کی موجودہ جگہ لاہور سے باہر ہے، براہ کرم لاہور کے اندر سرچ کریں۔',
              'Aap ki current location Lahore se bahir hai, Lahore ke andar search karein.',
              'Your current location is outside Lahore. Please search inside Lahore.',
            ),
            Colors.redAccent,
          );
        }
        return;
      }

      if (!_hasInitialPickup || triggerRecenter) {
        final addr = await _reverseGeocode(pos.latitude, pos.longitude);
        if (mounted) {
          setState(() {
            _srcLatLng = liveCoord;
            _srcCtrl.text = addr;
            _isCentered = true;
          });
          if (_mapReady) {
            _mapCtrl.move(liveCoord, 16.0);
          }
        }
      } else {
        _srcLatLng ??= liveCoord;
      }

      _locationStream?.cancel();
      _locationStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen((p) {
        if (!mounted) return;
        final live = LatLng(p.latitude, p.longitude);
        if (!_isInsideLahoreBounds(live.latitude, live.longitude)) return;

        if (!_hasInitialPickup) {
          setState(() => _srcLatLng = live);
        }

        if (_driverLatLng != null && _stage == 'accepted') {
          _updateLiveDriverDistance();
        }

        if (!_hasInitialPickup && _isCentered && _stage == 'input' && _mapReady) {
          try {
            _mapCtrl.move(live, _mapCtrl.camera.zoom);
          } catch (_) {}
        }
      });
    } catch (_) {
      if (!_hasInitialPickup) _setDefaultLocation();
    }
  }

  void _setDefaultLocation() {
    if (!mounted) return;
    setState(() {
      _srcLatLng = const LatLng(_kLahoreLat, _kLahoreLng);
      _srcCtrl.text = 'Lahore, Pakistan';
    });
  }

  void _recenterToLive() async {
    setState(() {
      _srcCtrl.text = 'Fetching current location...';
    });
    await _fetchLocation(triggerRecenter: true);
  }

  Future<String> _reverseGeocode(double lat, double lng) async {
    if (!_isInsideLahoreBounds(lat, lng)) return 'Lahore, Pakistan';
    try {
      final r = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json'),
        headers: {'User-Agent': 'GoLahore/1.0'},
      );
      final a = jsonDecode(r.body)['address'];
      final pts = <String>[
        if (a['road'] != null) a['road'].toString(),
        if (a['suburb'] != null) a['suburb'].toString(),
      ];
      return pts.isNotEmpty ? pts.take(2).join(', ') : 'Current Location';
    } catch (_) {
      return 'Current Location';
    }
  }

  Future<LatLng?> _geocode(String addr) async {
    final query = addr.trim();
    if (query.isEmpty) return null;

    final offline = _knownLahorePlaceLatLng(query);
    if (offline != null) return offline;

    try {
      final q = Uri.encodeComponent('$query, Lahore, Punjab, Pakistan');
      final r = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/search'
              '?q=$q'
              '&format=json'
              '&limit=5'
              '&bounded=1'
              '&viewbox=$_kLahoreLngMin,$_kLahoreLatMax,$_kLahoreLngMax,$_kLahoreLatMin',
        ),
        headers: {'User-Agent': 'GoLahore/1.0'},
      ).timeout(const Duration(seconds: 8));

      final results = jsonDecode(r.body) as List;
      for (final item in results) {
        final lat = double.tryParse(item['lat'].toString());
        final lng = double.tryParse(item['lon'].toString());
        final displayName = (item['display_name'] ?? '').toString().toLowerCase();

        if (_isInsideLahoreBounds(lat, lng) &&
            (displayName.contains('lahore') || displayName.contains('punjab'))) {
          return LatLng(lat!, lng!);
        }
      }
    } catch (_) {}
    return null;
  }

  void _updateLiveDriverDistance() {
    if (_driverLatLng == null || _srcLatLng == null) return;
    final distM = Geolocator.distanceBetween(
      _srcLatLng!.latitude,
      _srcLatLng!.longitude,
      _driverLatLng!.latitude,
      _driverLatLng!.longitude,
    );
    setState(() => _liveDriverDistanceKm = distM / 1000);
  }

  Future<void> _getPlaceSuggestions(String input) async {
    final query = input.trim();
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _showSuggestions = false;
        });
      }
      return;
    }

    try {
      final url = Uri.parse(
        'https://photon.komoot.io/api/'
            '?q=${Uri.encodeComponent('$query Lahore')}'
            '&lat=$_kLahoreLat&lon=$_kLahoreLng'
            '&limit=10'
            '&bbox=$_kLahoreLngMin,$_kLahoreLatMin,$_kLahoreLngMax,$_kLahoreLatMax',
      );

      final response = await http.get(url, headers: {'User-Agent': 'GoLahore/6.0'});
      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final features = data['features'] as List? ?? [];

        final results = features.where((f) {
          final props = f['properties'] as Map<String, dynamic>? ?? {};
          final coords = f['geometry']?['coordinates'] as List?;
          if (coords == null || coords.length < 2) return false;
          final lng = (coords[0] as num).toDouble();
          final lat = (coords[1] as num).toDouble();
          if (!_isInsideLahoreBounds(lat, lng)) return false;

          final city = (props['city'] ?? '').toString().toLowerCase();
          final state = (props['state'] ?? '').toString().toLowerCase();
          final district = (props['district'] ?? '').toString().toLowerCase();
          final name = (props['name'] ?? '').toString().toLowerCase();
          final text = '$name $city $district $state';
          return text.contains('lahore') || text.contains('punjab') || city.isEmpty;
        }).take(6).toList();

        setState(() {
          _suggestions = results.map((f) {
            final props = f['properties'] as Map<String, dynamic>? ?? {};
            final coords = f['geometry']?['coordinates'] as List?;
            final lat = coords != null ? (coords[1] as num).toDouble() : 0.0;
            final lng = coords != null ? (coords[0] as num).toDouble() : 0.0;

            final placeId = '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
            final name = props['name'] ?? '';
            final street = props['street'] ?? '';
            final district = props['district'] ?? props['suburb'] ?? '';
            final city = props['city'] ?? 'Lahore';

            final mainText = name.toString().isNotEmpty
                ? name.toString()
                : street.toString().isNotEmpty
                ? street.toString()
                : district.toString();

            final parts = <String>[
              if (street.toString().isNotEmpty && name.toString().isNotEmpty) street.toString(),
              if (district.toString().isNotEmpty) district.toString(),
              city.toString().isNotEmpty ? city.toString() : 'Lahore',
            ];

            return _PlaceSuggestion(
              placeId: placeId,
              mainText: mainText.isNotEmpty ? mainText : parts.join(', '),
              secondaryText: parts.where((p) => p.isNotEmpty).take(2).join(', '),
            );
          }).where((s) => s.mainText.isNotEmpty).toList();

          _showSuggestions = _suggestions.isNotEmpty;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _showSuggestions = false;
        });
      }
    }
  }

  Future<LatLng?> _getPlaceFromPhotonId(String placeId) async {
    try {
      final parts = placeId.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0]);
        final lng = double.tryParse(parts[1]);
        if (lat != null && lng != null && _isInsideLahoreBounds(lat, lng)) {
          return LatLng(lat, lng);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _fetchRoute(LatLng s, LatLng d) async {
    try {
      final url = 'https://router.project-osrm.org/route/v1/driving/'
          '${s.longitude},${s.latitude};${d.longitude},${d.latitude}'
          '?overview=simplified&geometries=geojson';
      final r = await http.get(Uri.parse(url));
      final data = jsonDecode(r.body);
      final coords = data['routes'][0]['geometry']['coordinates'] as List;
      final distM = (data['routes'][0]['distance'] as num).toDouble();
      final durationS = (data['routes'][0]['duration'] as num).toInt();

      if (mounted) {
        setState(() {
          _routePts = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
          _distanceKm = widget.initialDistanceKm != null &&
              widget.initialDistanceKm! > 0 &&
              !_initialRouteResultApplied
              ? widget.initialDistanceKm!
              : distM / 1000;
          _etaMinutes = (durationS / 60).ceil();
          _vehicleEtaMap['Car'] = _etaMinutes;
          _vehicleEtaMap['Rickshaw'] = (_etaMinutes * 1.3).ceil();
          _vehicleEtaMap['Bike'] = (_etaMinutes * 0.85).ceil();

          if (widget.initialTimeMin != null &&
              widget.initialTimeMin! > 0 &&
              !_initialRouteResultApplied &&
              _vehicle != null) {
            _etaMinutes = widget.initialTimeMin!;
            _vehicleEtaMap[_vehicle!.key] = widget.initialTimeMin!;
          }
        });
      }
    } catch (_) {
      final km = _haversine(s, d);
      if (mounted) {
        setState(() {
          _routePts = [s, d];
          _distanceKm = widget.initialDistanceKm != null &&
              widget.initialDistanceKm! > 0 &&
              !_initialRouteResultApplied
              ? widget.initialDistanceKm!
              : km;
          _etaMinutes = _vehicle?.estimateMinutes(_distanceKm) ?? 15;
          for (final v in _kVehicles) {
            _vehicleEtaMap[v.key] = v.estimateMinutes(_distanceKm);
          }

          if (widget.initialTimeMin != null &&
              widget.initialTimeMin! > 0 &&
              !_initialRouteResultApplied &&
              _vehicle != null) {
            _etaMinutes = widget.initialTimeMin!;
            _vehicleEtaMap[_vehicle!.key] = widget.initialTimeMin!;
          }
        });
      }
    }
  }

  double _haversine(LatLng s, LatLng d) {
    const r = 6371.0;
    final dLat = (d.latitude - s.latitude) * pi / 180;
    final dLon = (d.longitude - s.longitude) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(s.latitude * pi / 180) * cos(d.latitude * pi / 180) *
            sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  int _calcSuggested() {
    if (_vehicle == null) return 0;
    final estMin = _vehicleEtaMap[_vehicle!.key] ?? _vehicle!.estimateMinutes(_distanceKm);
    var inSurge = false;
    if (_srcLatLng != null) inSurge = inSurge || _isInSurgeZone(_srcLatLng!);
    if (_dstLatLng != null) inSurge = inSurge || _isInSurgeZone(_dstLatLng!);
    return _vehicle!.calculateSmartFare(_distanceKm, estMin, inSurgeZone: inSurge);
  }

  void _applyInitialRouteResultFareIfNeeded() {
    if (_initialRouteResultApplied) return;
    if (!_hasInitialRouteResultData) return;
    if (_vehicle == null) return;

    if (widget.initialTimeMin != null && widget.initialTimeMin! > 0) {
      _etaMinutes = widget.initialTimeMin!;
      _vehicleEtaMap[_vehicle!.key] = widget.initialTimeMin!;
    }

    if (widget.initialDistanceKm != null && widget.initialDistanceKm! > 0) {
      _distanceKm = widget.initialDistanceKm!;
    }

    if (widget.initialFareRs != null && widget.initialFareRs! > 0) {
      final passedFare = widget.initialFareRs!;
      _suggestedFare = passedFare;
      _myFare = passedFare;
      _fareCtrl.text = passedFare.toString();
    }

    _initialRouteResultApplied = true;
  }

  double _applyPromo(double fare) => _promoData != null ? _promoData!.apply(fare) : fare;
  int get _finalFare => _applyPromo(_myFare.toDouble()).round();
  bool get _fareBelowMin => _vehicle != null && _myFare > 0 && _myFare < _vehicle!.minimumFare;

  Future<void> _search() async {
    if (_dstCtrl.text.trim().isEmpty) return;

    if (_vehicle == null) {
      _snack(
        _t(
          'براہ کرم آگے بڑھنے کے لیے ایک سواری منتخب کریں!',
          'Baraye mehrbani agay barhnay k liye aik sawari muntakhib karein!',
          'Please select a vehicle type to proceed!',
        ),
        Colors.amber.shade900,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _showSuggestions = false;
    });

    if (_srcLatLng == null) {
      _srcLatLng = await _geocode(_srcCtrl.text.trim());
      if (_srcLatLng == null && _hasInitialPickup) {
        _srcLatLng = _safeLahoreFallbackLatLng(_srcCtrl.text.trim());
      }
      if (_srcLatLng == null) {
        setState(() => _isSearching = false);
        _snack(
          _t(
            'براہ کرم لاہور کے اندر پک اپ جگہ منتخب کریں۔',
            'Baraye mehrbani Lahore ke andar pickup jagah select karein.',
            'Please select a pickup location inside Lahore.',
          ),
          Colors.redAccent,
        );
        return;
      }
    }

    _dstLatLng ??= await _geocode(_dstCtrl.text.trim());
    if (_dstLatLng == null && _hasInitialDrop) {
      _dstLatLng = _safeLahoreFallbackLatLng(
        _dstCtrl.text.trim(),
        near: _srcLatLng,
        isDrop: true,
      );
    }
    if (_dstLatLng == null) {
      setState(() => _isSearching = false);
      _snack(
        _t(
          'براہ کرم لاہور کے اندر ڈراپ جگہ منتخب کریں۔',
          'Baraye mehrbani Lahore ke andar drop jagah select karein.',
          'Please select a drop location inside Lahore.',
        ),
        Colors.redAccent,
      );
      return;
    }

    if (!_isInsideLahoreBounds(_srcLatLng!.latitude, _srcLatLng!.longitude) ||
        !_isInsideLahoreBounds(_dstLatLng!.latitude, _dstLatLng!.longitude)) {
      setState(() => _isSearching = false);
      _snack(
        _t(
          'GoLahore فی الحال صرف لاہور کی حدود تک محدود ہے!',
          'GoLahore filhal sirf Lahore ki hadood tak mahdood hai!',
          _kLahoreOnlyMessage,
        ),
        Colors.redAccent,
      );
      return;
    }

    await _fetchRoute(_srcLatLng!, _dstLatLng!);

    try {
      final bounds = LatLngBounds.fromPoints([_srcLatLng!, _dstLatLng!]);
      _mapCtrl.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(40, 40, 40, 320),
        ),
      );
    } catch (_) {}

    final srcSurge = _srcLatLng != null && _isInSurgeZone(_srcLatLng!);
    final dstSurge = _dstLatLng != null && _isInSurgeZone(_dstLatLng!);
    final surgeName = _srcLatLng != null
        ? _getSurgeZoneName(_srcLatLng!)
        : _dstLatLng != null
        ? _getSurgeZoneName(_dstLatLng!)
        : null;

    _suggestedFare = _calcSuggested();
    _myFare = _suggestedFare;
    _fareCtrl.text = _myFare.toString();

    _applyInitialRouteResultFareIfNeeded();

    if (mounted) {
      setState(() {
        _isSearching = false;
        _stage = 'fare_negotiate';
        _isCentered = false;
        _pickupInSurge = srcSurge;
        _dropInSurge = dstSurge;
        _surgeZoneName = surgeName;
      });
    }

    if ((srcSurge || dstSurge) && !_hasInitialRouteResultData) {
      _snack(
        _t(
          'سرج زون: کرایہ 1.5x ہے — ${surgeName ?? "مصروف علاقہ"}',
          'Surge zone: Kiraya 1.5x hai — ${surgeName ?? "masroof illaqa"}',
          '🔥 Surge zone active: ${surgeName ?? "busy area"} — 1.5x fare',
        ),
        Colors.deepOrange,
      );
    }
  }

  void _startCounterOfferTimer() {
    _counterOfferTimer?.cancel();
    _showRaiseFare = false;
    _counterOfferTimer = Timer(const Duration(seconds: 30), () {
      if (mounted && _stage == 'waiting_offers') {
        setState(() => _showRaiseFare = true);
      }
    });
  }

  void _raiseFare() {
    HapticFeedback.lightImpact();
    final newFare = (_myFare * 1.2).round();
    final rounded = ((newFare / 10).round() * 10);
    setState(() {
      _myFare = rounded;
      _fareCtrl.text = rounded.toString();
      _showRaiseFare = false;
    });

    if (_activeRideId.isNotEmpty) {
      FirebaseFirestore.instance.collection('rideRequests').doc(_activeRideId).update({
        'riderFareOffer': rounded,
        'finalFare': rounded,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    _snack(
      _t(
        'کرایہ بڑھا دیا: Rs. $rounded — مزید ڈرائیور آئیں گے',
        'Kiraya barha diya: Rs. $rounded — zyada drivers aayenge',
        'Fare raised to Rs. $rounded — more drivers will respond!',
      ),
      const Color(0xFF27AE60),
    );

    _startCounterOfferTimer();
  }

  Future<void> _sendRequest() async {
    if (_isBooking || _fareBelowMin || _vehicle == null) return;
    setState(() => _isBooking = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _snack(_t('پہلے لاگ ان کریں', 'Pehle login karein', 'Please login first'), Colors.redAccent);
        setState(() => _isBooking = false);
        return;
      }

      double riderRating = 4.5;
      try {
        final rd = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (rd.exists) riderRating = ((rd.data()?['rating'] ?? 4.5) as num).toDouble();
      } catch (_) {}

      final docRef = await FirebaseFirestore.instance.collection('rideRequests').add({
        'riderId': user.uid,
        'riderName': user.displayName ?? 'Rider',
        'riderEmail': user.email ?? '',
        'riderRating': riderRating,
        'pickupAddress': _srcCtrl.text,
        'pickupLat': _srcLatLng?.latitude ?? _kLahoreLat,
        'pickupLng': _srcLatLng?.longitude ?? _kLahoreLng,
        'dropAddress': _dstCtrl.text.trim(),
        'dropLat': _dstLatLng?.latitude ?? 31.48,
        'dropLng': _dstLatLng?.longitude ?? 74.42,
        'distanceKm': _distanceKm,
        'etaMinutes': _vehicleEtaMap[_vehicle!.key] ?? _etaMinutes,
        'vehicleType': _vehicle!.key,
        'suggestedFare': _suggestedFare,
        'riderFareOffer': _myFare,
        'finalFare': _finalFare,
        'paymentMethod': _payment,
        'promoCode': _appliedPromo ?? '',
        'promoDiscount': _promoData != null ? (_myFare - _finalFare) : 0,
        'inSurgeZone': _pickupInSurge || _dropInSurge,
        'surgeZoneName': _surgeZoneName ?? '',
        'status': 'searching',
        'driverId': '',
        'driverName': '',
        'driverPhone': '',
        'driverLat': 0,
        'driverLng': 0,
        'driverRating': 0,
        'vehicleNumber': '',
        'vehicleModel': '',
        'riderOffers': [],
        'createdAt': FieldValue.serverTimestamp(),
      });

      _activeRideId = docRef.id;
      _privateTripSaved = false;
      _ratingDialogShown = false;
      setState(() {
        _isBooking = false;
        _stage = 'waiting_offers';
        _offers = [];
      });
      _listenForRealDriverOffers(docRef.id);
      _startCounterOfferTimer();
    } catch (e) {
      if (mounted) {
        setState(() => _isBooking = false);
        _snack('Error: $e', Colors.redAccent);
      }
    }
  }

  void _listenForRealDriverOffers(String rideId) {
    _rideListener?.cancel();
    _rideListener = FirebaseFirestore.instance.collection('rideRequests').doc(rideId).snapshots().listen((snap) {
      if (!snap.exists || !mounted || _vehicle == null) return;
      final data = snap.data()!;
      final status = data['status'] as String? ?? '';
      final firestoreOffers = data['riderOffers'] as List? ?? [];
      final updatedOffers = <_DriverOffer>[];

      for (final o in firestoreOffers) {
        final dId = o['driverId'] as String? ?? '';
        final etaM = (o['etaMin'] as num?)?.toInt() ?? 5;
        if (dId.isEmpty || updatedOffers.any((x) => x.driverId == dId)) continue;
        if (etaM > 15) continue;

        updatedOffers.add(_DriverOffer(
          driverId: dId,
          driverName: o['driverName'] ?? 'Driver',
          vehicleModel: o['vehicleModel'] ?? '',
          vehicleNumber: o['vehicleNumber'] ?? '',
          driverPhone: (o['driverPhone'] as String?) ?? '',
          rating: (o['driverRating'] as num?)?.toDouble() ?? 4.0,
          offerFare: (o['fareOffer'] as num?)?.toInt() ?? _myFare,
          etaMin: etaM,
          vehicleIcon: _vehicle!.icon,
          vehicleColor: _vehicle!.color,
          driverLat: (o['driverLat'] as num?)?.toDouble(),
          driverLng: (o['driverLng'] as num?)?.toDouble(),
          heading: (o['heading'] as num?)?.toDouble(),
          profileUrl: (o['profileUrl'] as String?) ?? '',
        ));
      }

      setState(() {
        _offers = updatedOffers;
        if (_offers.isNotEmpty && _stage == 'waiting_offers') {
          _stage = 'offers';
          _counterOfferTimer?.cancel();
        }
      });

      if (status == 'accepted' || status == 'driver_arrived' || status == 'ongoing') {
        final dLat = (data['driverLat'] as num?)?.toDouble();
        final dLng = (data['driverLng'] as num?)?.toDouble();
        final dHeading = (data['driverHeading'] as num?)?.toDouble() ?? 0.0;

        if (_acceptedDriver == null && (data['driverId'] as String? ?? '').isNotEmpty) {
          final driverId = data['driverId'] as String? ?? '';
          final offerMatch = updatedOffers.where((o) => o.driverId == driverId).toList();
          if (offerMatch.isNotEmpty) {
            _acceptedDriver = offerMatch.first;
          } else if (_vehicle != null) {
            _acceptedDriver = _DriverOffer(
              driverId: driverId,
              driverName: data['driverName'] as String? ?? 'Driver',
              vehicleModel: data['vehicleModel'] as String? ?? '',
              vehicleNumber: data['vehicleNumber'] as String? ?? '',
              driverPhone: data['driverPhone'] as String? ?? '',
              rating: (data['driverRating'] as num?)?.toDouble() ?? 4.0,
              offerFare: (data['finalFare'] as num?)?.toInt() ?? _finalFare,
              etaMin: (data['etaMin'] as num?)?.toInt() ?? _liveEtaMin,
              vehicleIcon: _vehicle!.icon,
              vehicleColor: _vehicle!.color,
              driverLat: dLat,
              driverLng: dLng,
              heading: dHeading,
            );
          }
        }

        if (mounted) {
          setState(() {
            _stage = 'accepted';
            _rideStatus = status;
          });
        }

        if (dLat != null && dLng != null && dLat != 0 && dLng != 0 && mounted) {
          setState(() {
            _driverLatLng = LatLng(dLat, dLng);
            _driverHeading = dHeading;
          });
          _updateLiveDriverDistance();
          try {
            _mapCtrl.move(_driverLatLng!, _mapCtrl.camera.zoom);
          } catch (_) {}
        }

        _syncDriverArrivalState(data);
      }

      if (status == 'completed' && mounted) {
        setState(() => _stage = 'completed');
        _savePrivateRideHistoryIfNeeded(data);
        if (!_ratingDialogShown) {
          _ratingDialogShown = true;
          _showRatingDialog();
        }
      }

      if (status == 'cancelled' && mounted) {
        _snack(_t('رائڈ منسوخ', 'Ride cancel', 'Ride cancelled'), Colors.orangeAccent);
        _resetState();
      }
    });
  }


  void _syncDriverArrivalState(Map<String, dynamic> data) {
    final status = data['status'] as String? ?? '';
    final passengerComing = data['passengerComing'] == true;
    final deadlineTs = data['waitDeadlineAt'];

    setState(() {
      _rideStatus = status;
      _passengerComingSent = passengerComing;
      if (status == 'driver_arrived') {
        _stage = 'accepted';
      }
    });

    if (status == 'driver_arrived' && deadlineTs is Timestamp) {
      void updateCountdown() {
        if (!mounted) return;
        final seconds = deadlineTs.toDate().difference(DateTime.now()).inSeconds;
        setState(() => _driverWaitSecondsLeft = seconds.clamp(0, 300));
      }

      updateCountdown();
      _driverWaitUiTimer?.cancel();
      _driverWaitUiTimer = null;
      _driverWaitUiTimer = Timer.periodic(const Duration(seconds: 1), (_) => updateCountdown());
    } else {
      _driverWaitUiTimer?.cancel();
      _driverWaitUiTimer = null;
      if (mounted) setState(() => _driverWaitSecondsLeft = 0);
    }
  }

  Future<void> _confirmPassengerComing() async {
    if (_activeRideId.isEmpty || _passengerComingSent) return;
    HapticFeedback.mediumImpact();

    try {
      await FirebaseFirestore.instance.collection('rideRequests').doc(_activeRideId).update({
        'passengerComing': true,
        'passengerComingAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        setState(() => _passengerComingSent = true);
        _snack(
          _t('ڈرائیور کو بتا دیا گیا کہ آپ آ رہے ہیں',
              'Driver ko bata diya gaya ke aap aa rahe hain',
              'Driver notified that you are coming'),
          const Color(0xFF27AE60),
        );
      }
    } catch (e) {
      _snack('Error: $e', Colors.redAccent);
    }
  }

  Future<void> _acceptOffer(_DriverOffer driver) async {
    if (_activeRideId.isEmpty) return;
    HapticFeedback.mediumImpact();

    try {
      final rideRef = FirebaseFirestore.instance.collection('rideRequests').doc(_activeRideId);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(rideRef);
        if (!snap.exists) {
          throw Exception('Ride request no longer exists.');
        }
        final data = snap.data() as Map<String, dynamic>;
        final status = (data['status'] as String?) ?? '';
        final currentDriverId = (data['driverId'] as String?) ?? '';

        if (status != 'searching' && !(status == 'accepted' && currentDriverId == driver.driverId)) {
          throw Exception('This ride has already been accepted by another driver.');
        }

        tx.update(rideRef, {
          'status': 'accepted',
          'driverId': driver.driverId,
          'driverName': driver.driverName,
          'vehicleModel': driver.vehicleModel,
          'vehicleNumber': driver.vehicleNumber,
          'driverPhone': driver.driverPhone,
          'driverRating': driver.rating,
          'driverLat': driver.driverLat ?? 0,
          'driverLng': driver.driverLng ?? 0,
          'finalFare': driver.offerFare,
          'acceptedAt': FieldValue.serverTimestamp(),
          'passengerComing': false,
        });
      });

      FirebaseFirestore.instance.collection('drivers').doc(driver.driverId).set({
        'activeRideId': _activeRideId,
        'isAvailable': false,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((_) {});

      setState(() {
        _acceptedDriver = driver;
        _liveEtaMin = driver.etaMin;
        _stage = 'accepted';
        _counterOfferTimer?.cancel();
        if (driver.driverLat != null && driver.driverLng != null) {
          _driverLatLng = LatLng(driver.driverLat!, driver.driverLng!);
          _driverHeading = driver.heading ?? 0.0;
          _updateLiveDriverDistance();
        }
      });

      Timer.periodic(const Duration(seconds: 30), (t) {
        if (!mounted || _stage != 'accepted') {
          t.cancel();
          return;
        }
        if (_liveEtaMin > 1) {
          setState(() => _liveEtaMin--);
        } else {
          t.cancel();
        }
      });
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), Colors.redAccent);
      if (mounted && _stage == 'accepted') {
        setState(() => _stage = _offers.isNotEmpty ? 'offers' : 'waiting_offers');
      }
    }
  }

  Future<void> _cancelRide() async {
    _counterOfferTimer?.cancel();
    if (_activeRideId.isNotEmpty) {
      await FirebaseFirestore.instance.collection('rideRequests').doc(_activeRideId).update({
        'status': 'cancelled',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': 'passenger',
        'cancelReason': 'Passenger cancelled the ride.',
      });
    }
    _resetState();
    _snack(_t('رائڈ منسوخ', 'Ride cancel ho gayi', 'Ride cancelled'), Colors.orangeAccent);
  }

  void _resetState() {
    if (!mounted) return;
    _rideListener?.cancel();
    _counterOfferTimer?.cancel();
    setState(() {
      _stage = 'input';
      _vehicle = null;
      _offers = [];
      _acceptedDriver = null;
      _driverLatLng = null;
      _rideStatus = '';
      _passengerComingSent = false;
      _privateTripSaved = false;
      _ratingDialogShown = false;
      _driverWaitSecondsLeft = 0;
      _activeRideId = '';
      _routePts = [];
      _dstLatLng = null;
      _isCentered = true;
      _suggestions = [];
      _showSuggestions = false;
      _vehicleEtaMap.clear();
      _showRaiseFare = false;
      _pickupInSurge = false;
      _dropInSurge = false;
      _surgeZoneName = null;
      _liveDriverDistanceKm = 0.0;
      _driverHeading = 0.0;
      _initialRouteResultApplied = false;

      if (!_hasInitialDrop) _dstCtrl.clear();
    });
    _recenterToLive();
  }

  void _showRatingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        double rating = 5;
        final commentCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setDs) => AlertDialog(
            backgroundColor: _card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: _orange.withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.star_rounded, color: _orange, size: 36),
                ),
                const SizedBox(height: 12),
                Text(
                  _t('ڈرائیور کو ریٹ کریں', 'Driver rate karein', 'Rate Your Driver'),
                  style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _t('سفر کیسا رہا؟', 'Safar kaisa raha?', 'How was your ride?'),
                  style: TextStyle(color: _textSecond, fontSize: 13),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                        (i) => GestureDetector(
                      onTap: () => setDs(() => rating = i + 1.0),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(
                          i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: Colors.amber,
                          size: 42,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: commentCtrl,
                  maxLines: 2,
                  style: TextStyle(color: _textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: _t('تبصرہ (اختیاری)', 'Comment (optional)', 'Leave a comment (optional)'),
                    hintStyle: TextStyle(color: _textHint),
                    filled: true,
                    fillColor: _surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_t('چھوڑیں', 'Skip', 'Skip'), style: TextStyle(color: _textHint)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _submitRating(rating, commentCtrl.text);
                  _snack('Thank you! ⭐', Colors.greenAccent);
                  _resetState();
                },
                child: Text('Submit', style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _savePrivateRideHistoryIfNeeded(Map<String, dynamic> rideData) async {
    if (_privateTripSaved) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _activeRideId.isEmpty) return;

    _privateTripSaved = true;
    final history = {
      'rideId': _activeRideId,
      'type': 'Private Ride',
      'mode': _vehicle?.key ?? rideData['vehicleType'] ?? 'Private',
      'pickupAddress': rideData['pickupAddress'] ?? _srcCtrl.text,
      'dropAddress': rideData['dropAddress'] ?? _dstCtrl.text.trim(),
      'pickupLat': rideData['pickupLat'] ?? _srcLatLng?.latitude,
      'pickupLng': rideData['pickupLng'] ?? _srcLatLng?.longitude,
      'dropLat': rideData['dropLat'] ?? _dstLatLng?.latitude,
      'dropLng': rideData['dropLng'] ?? _dstLatLng?.longitude,
      'fare': rideData['finalFare'] ?? _finalFare,
      'distanceKm': rideData['distanceKm'] ?? _distanceKm,
      'timeMinutes': rideData['etaMinutes'] ?? _etaMinutes,
      'driverId': rideData['driverId'] ?? _acceptedDriver?.driverId ?? '',
      'driverName': rideData['driverName'] ?? _acceptedDriver?.driverName ?? '',
      'vehicleNumber': rideData['vehicleNumber'] ?? _acceptedDriver?.vehicleNumber ?? '',
      'vehicleModel': rideData['vehicleModel'] ?? _acceptedDriver?.vehicleModel ?? '',
      'status': 'completed',
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': rideData['completedAt'] ?? FieldValue.serverTimestamp(),
    };

    try {
      final userDoc = FirebaseFirestore.instance.collection('users').doc(user.uid);
      await userDoc.collection('travelHistory').doc(_activeRideId).set(history, SetOptions(merge: true));
      await userDoc.collection('travel_history').doc(_activeRideId).set(history, SetOptions(merge: true));
    } catch (_) {
      try {
        await FirebaseFirestore.instance.collection('travelHistory').doc(_activeRideId).set({
          ...history,
          'userId': user.uid,
        }, SetOptions(merge: true));
      } catch (_) {}
    }
  }

  Future<void> _submitRating(double rating, String comment) async {
    final user = FirebaseAuth.instance.currentUser;
    final driver = _acceptedDriver;
    if (user == null || driver == null) return;
    if (_activeRideId.isNotEmpty) {
      await FirebaseFirestore.instance.collection('rideRequests').doc(_activeRideId).set({
        'passengerRating': rating,
        'passengerRatingComment': comment,
        'passengerRatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    await FirebaseFirestore.instance.collection('drivers').doc(driver.driverId).collection('ratings').add({
      'rideId': _activeRideId,
      'riderId': user.uid,
      'riderName': user.displayName ?? 'Rider',
      'rating': rating,
      'comment': comment,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(_t('لاگ آؤٹ', 'Logout', 'Logout'), style: TextStyle(color: _textPrimary)),
        content: Text(
          _t('کیا آپ لاگ آؤٹ کرنا چاہتے ہیں؟', 'Logout karna chahte hain?', 'Are you sure you want to logout?'),
          style: TextStyle(color: _textSecond),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('نہیں', 'Nahi', 'Cancel'))),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('جی ہاں', 'Haan', 'Yes'))),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await FirebaseAuth.instance.signOut();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => TransportModeScreen(language: _currentLanguage)),
            (route) => false,
      );
    }
  }

  void _switchToPublicMode() {
    SharedPreferences.getInstance().then((p) => p.setString('last_mode', 'public'));
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SearchRoutesScreen(language: _currentLanguage)),
    );
  }

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w600)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          Positioned.fill(child: _buildMap()),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 160,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _darkMode ? Colors.black.withOpacity(0.88) : Colors.white.withOpacity(0.92),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Builder(builder: (ctx) => _circleBtn(Icons.menu_rounded, () => Scaffold.of(ctx).openDrawer())),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _stage == 'accepted'
                          ? (_rideStatus == 'driver_arrived'
                          ? _t('ڈرائیور پہنچ گیا', 'Driver pohanch gaya', 'Driver arrived')
                          : _rideStatus == 'ongoing'
                          ? _t('سفر شروع', 'Safar shuru', 'Ride started')
                          : _t('سواری آ رہی ہے', 'Sawari aa rahi hai', 'Ride on the way'))
                          : _stage == 'offers' || _stage == 'waiting_offers'
                          ? _t('ڈرائیور آفرز', 'Driver Offers', 'Driver Offers')
                          : _stage == 'fare_negotiate'
                          ? _t('کرایہ طے کریں', 'Kiraya Tay Karein', 'Set Your Fare')
                          : _t('پرائیویٹ سواری', 'Private Sawari', 'Private Ride'),
                      style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_stage == 'input')
                    _circleBtn(Icons.gps_fixed_rounded, () {
                      _recenterToLive();
                    }),
                ],
              ),
            ),
          ),
          if (_stage == 'input') _inputSheet(),
          if (_stage == 'fare_negotiate') _fareNegotiateSheet(),
          if (_stage == 'waiting_offers') _waitingSheet(),
          if (_stage == 'offers') _offersSheet(),
          if (_stage == 'accepted') _acceptedSheet(),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapCtrl,
          options: MapOptions(
            initialCenter: _srcLatLng ?? const LatLng(_kLahoreLat, _kLahoreLng),
            initialZoom: 14,
            minZoom: 11,
            maxZoom: 18,
            cameraConstraint: CameraConstraint.contain(
              bounds: LatLngBounds(
                const LatLng(_kLahoreLatMin, _kLahoreLngMin),
                const LatLng(_kLahoreLatMax, _kLahoreLngMax),
              ),
            ),
            onMapReady: () => setState(() => _mapReady = true),
            onPositionChanged: (camera, hasGesture) {
              final center = camera.center;
              if (center == null) return;

              if (hasGesture && _isCentered) setState(() => _isCentered = false);
              if (hasGesture && _stage == 'input') {
                if (_isInsideLahoreBounds(center.latitude, center.longitude)) {
                  setState(() {
                    _isDraggingPickup = true;
                    _srcLatLng = center;
                  });
                }
              }
            },
            onMapEvent: (event) {
              if (event is MapEventMoveEnd && _stage == 'input' && _isDraggingPickup) {
                _isDraggingPickup = false;
                final center = event.camera.center;
                if (center != null) {
                  _updatePickupFromMapCenter(center);
                }
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.golahore.app',
            ),
            if (_routePts.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _routePts,
                    color: _orange,
                    strokeWidth: 5,
                    borderColor: Colors.black26,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (_srcLatLng != null)
                  Marker(
                    point: _srcLatLng!,
                    width: 56,
                    height: 56,
                    child: const _LiveLocationDot(),
                  ),
                if (_dstLatLng != null && _stage != 'accepted')
                  Marker(
                    point: _dstLatLng!,
                    width: 40,
                    height: 50,
                    alignment: Alignment.bottomCenter,
                    child: const Icon(Icons.location_pin, color: Color(0xFFE74C3C), size: 48),
                  ),
                if (_driverLatLng != null && _stage == 'accepted' && _vehicle != null)
                  Marker(
                    point: _driverLatLng!,
                    width: 54,
                    height: 54,
                    child: _RotatingDriverIcon(
                      vehicleIcon: _vehicle!.icon,
                      color: _vehicle!.color,
                      heading: _driverHeading,
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (_stage == 'input')
          IgnorePointer(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.location_pin,
                      color: _isDraggingPickup ? Colors.greenAccent : const Color(0xFF27AE60),
                      size: _isDraggingPickup ? 52 : 44,
                      shadows: const [Shadow(color: Colors.black38, blurRadius: 8)],
                    ),
                  ),
                  Container(
                    width: 8, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if ((_pickupInSurge || _dropInSurge) && (_stage == 'fare_negotiate' || _stage == 'waiting_offers'))
          Positioned(
            top: 80,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.deepOrange.withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 14),
                  const SizedBox(width: 4),
                  Text('Surge 1.5x', style: TextStyle(color: _screenTextPrimary, fontSize: 10, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ),
        if (!_isCentered && _stage == 'input')
          Positioned(
            bottom: 240,
            right: 16,
            child: GestureDetector(
              onTap: _recenterToLive,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _card,
                  shape: BoxShape.circle,
                  border: Border.all(color: _orange.withOpacity(0.4), width: 1.5),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)],
                ),
                child: const Icon(Icons.my_location_rounded, color: _orange, size: 20),
              ),
            ),
          ),
      ],
    );
  }

  Widget _inputSheet() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: _sheetDecor(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _editableSourceRow(),
                  Divider(color: _divider, height: 1),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: Colors.redAccent, size: 16),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _dstCtrl,
                          focusNode: _dstFocus,
                          readOnly: _hasInitialDrop,
                          style: TextStyle(color: _textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                            hintText: _t('کہاں جانا ہے؟', 'Kahan jana hai?', 'Where to?'),
                            hintStyle: TextStyle(color: _textHint),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            suffixIcon: _dstCtrl.text.isNotEmpty && !_hasInitialDrop
                                ? IconButton(
                              icon: Icon(Icons.clear, color: _textHint, size: 16),
                              onPressed: () {
                                _dstCtrl.clear();
                                setState(() {
                                  _suggestions = [];
                                  _showSuggestions = false;
                                });
                              },
                            )
                                : null,
                          ),
                          onChanged: (val) {
                            if (_hasInitialDrop) return;
                            _debounce?.cancel();
                            _debounce = Timer(const Duration(milliseconds: 400), () {
                              _getPlaceSuggestions(val);
                            });
                          },
                          onSubmitted: (_) => _search(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_showSuggestions && _suggestions.isNotEmpty) _suggestionBox(),
            const SizedBox(height: 14),
            _vehicleSelector(),
            const SizedBox(height: 12),

            _privateAiShieldWarning(),
            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orange,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _isSearching ? null : _search,
                  child: _isSearching
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.search_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        _t('راستہ تلاش کریں', 'Rasta Talash Karein', 'Find Ride'),
                        style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }


  Widget _privateAiShieldWarning() {
    final hour = DateTime.now().hour;
    final isNight = hour >= 20 || hour <= 5;
    final vehicle = _vehicle?.key ?? widget.initialVehicleType ?? 'Car';
    final riskyVehicle = vehicle == 'Bike' || vehicle == 'Rickshaw';
    if (!isNight && !riskyVehicle) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: (riskyVehicle ? Colors.redAccent : const Color(0xFFFFD700)).withOpacity(_darkMode ? 0.12 : 0.09),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: (riskyVehicle ? Colors.redAccent : const Color(0xFFFFD700)).withOpacity(0.38)),
        ),
        child: Row(
          children: [
            Icon(riskyVehicle ? Icons.warning_amber_rounded : Icons.verified_user_rounded, color: riskyVehicle ? Colors.redAccent : const Color(0xFFFFD700), size: 18),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                riskyVehicle
                    ? _t('Night/Rain safety: Bike/Rickshaw se bachna behtar hai. Car ya AI Shield public route safer hai.', 'Night/Rain safety: Bike/Rickshaw se bachna behtar hai. Car ya AI Shield public route safer hai.', 'Night/Rain safety: avoid Bike/Rickshaw where possible. Car or AI Shield public route is safer.')
                    : _t('AI Shield tip: ride start hone ke baad live location family/friend ko share karein.', 'AI Shield tip: ride start hone ke baad live location family/friend ko share karein.', 'AI Shield tip: share your live location with family/friend after ride starts.'),
                style: TextStyle(color: riskyVehicle ? Colors.redAccent : _textSecond, fontSize: 11, fontWeight: FontWeight.w800, height: 1.25),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _suggestionBox() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _divider),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8)],
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: _suggestions.length,
        itemBuilder: (_, i) {
          final s = _suggestions[i];
          return ListTile(
            dense: true,
            leading: const Icon(Icons.place_rounded, color: _orange, size: 18),
            title: Text(
              s.mainText,
              style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: s.secondaryText.isNotEmpty
                ? Text(s.secondaryText, style: TextStyle(color: _textHint, fontSize: 11))
                : null,
            onTap: () async {
              _dstCtrl.text = s.mainText;
              setState(() {
                _showSuggestions = false;
                _suggestions = [];
              });
              FocusScope.of(context).unfocus();
              _dstLatLng = await _getPlaceFromPhotonId(s.placeId);
              _dstLatLng ??= await _geocode(s.mainText);
              if (_dstLatLng != null) await _search();
            },
          );
        },
      ),
    );
  }

  Widget _vehicleSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: _kVehicles.map((v) {
          final sel = _vehicle != null && v.key == _vehicle!.key;
          final etaMin = _vehicleEtaMap[v.key];
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _vehicle = v;
                  _initialRouteResultApplied = true;
                  if (_distanceKm > 0) {
                    _suggestedFare = _calcSuggested();
                    _myFare = _suggestedFare;
                    _fareCtrl.text = _myFare.toString();
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: sel ? v.color.withOpacity(0.15) : _surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: sel ? v.color : _divider, width: sel ? 1.5 : 1),
                ),
                child: Column(
                  children: [
                    Icon(v.icon, color: sel ? v.color : _textHint, size: 26),
                    const SizedBox(height: 4),
                    Text(v.key, style: TextStyle(color: sel ? v.color : _textHint, fontSize: 11, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Rs.${v.baseFarePerKm}/km', style: TextStyle(color: _textHint, fontSize: 9)),
                    if (etaMin != null) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: v.color.withOpacity(0.12), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          '~$etaMin min',
                          style: TextStyle(color: sel ? v.color : _textHint, fontSize: 9, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _fareNegotiateSheet() {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (ctx, ctrl) => Container(
        decoration: _sheetDecor(),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            _sheetHandle(),
            const SizedBox(height: 4),
            _routeSummaryTile(),
            const SizedBox(height: 16),
            _distanceEtaTile(),
            _buildPeakHourBadge(),
            _buildSurgeBadge(),
            const SizedBox(height: 20),
            Text(
              _t('اپنا کرایہ طے کریں', 'Apna kiraya tay karein', 'Set Your Fare'),
              style: TextStyle(color: _textSecond, fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            _fareInputBox(),
            const SizedBox(height: 16),
            _buildFareSlider(),
            if (_fareBelowMin) _minimumFareWarning(),
            if (!_fareBelowMin && _myFare > 0 && _distanceKm > 0) _farePerKmText(),
            const SizedBox(height: 20),
            Text(
              _t('ادائیگی کا طریقہ', 'Payment Method', 'Payment Method'),
              style: TextStyle(color: _textHint, fontSize: 10, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _payChip('Cash', Icons.payments_outlined, Colors.green),
                const SizedBox(width: 8),
                _payChip('JazzCash', Icons.wallet, const Color(0xFFD42027)),
                const SizedBox(width: 8),
                _payChip('EasyPaisa', Icons.phonelink_ring_rounded, const Color(0xFF1CB14B)),
              ],
            ),
            const SizedBox(height: 16),
            _promoTile(),
            if (_appliedPromo != null) _promoAppliedBox(),
            const SizedBox(height: 22),
            _sendRequestButton(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _distanceEtaTile() {
    if (_distanceKm <= 0 && _etaMinutes <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _divider),
      ),
      child: Row(
        children: [
          Icon(Icons.route_rounded, color: _textHint, size: 16),
          const SizedBox(width: 8),
          Text('${_distanceKm.toStringAsFixed(1)} km', style: TextStyle(color: _textSecond, fontSize: 12)),
          if (_vehicle != null && (_vehicleEtaMap[_vehicle!.key] ?? _etaMinutes) > 0) ...[
            const SizedBox(width: 12),
            Icon(Icons.access_time_rounded, color: _textHint, size: 14),
            const SizedBox(width: 4),
            Text('~${_vehicleEtaMap[_vehicle!.key] ?? _etaMinutes} min', style: TextStyle(color: _textSecond, fontSize: 12)),
          ],
          const Spacer(),
          if (_vehicle != null) ...[
            Icon(_vehicle!.icon, color: _vehicle!.color, size: 14),
            const SizedBox(width: 6),
            Text('Rs. $_suggestedFare', style: TextStyle(color: _vehicle!.color, fontSize: 12, fontWeight: FontWeight.w800)),
          ]
        ],
      ),
    );
  }

  Widget _fareInputBox() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _fareBelowMin ? Colors.redAccent : (_vehicle != null ? _vehicle!.color.withOpacity(0.7) : _orange), width: 1.8),
      ),
      child: Row(
        children: [
          Text(
            'Rs.',
            style: TextStyle(color: _fareBelowMin ? Colors.redAccent : (_vehicle != null ? _vehicle!.color : _orange), fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _fareCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                color: _fareBelowMin ? Colors.redAccent : _textPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w900,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: '0',
                hintStyle: TextStyle(color: _textHint, fontSize: 32),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (v) {
                final val = int.tryParse(v) ?? 0;
                setState(() => _myFare = val);
              },
            ),
          ),
          Column(
            children: [
              _fareAdjBtn(Icons.add, 20),
              const SizedBox(height: 4),
              _fareAdjBtn(Icons.remove, -20),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFareSlider() {
    if (_vehicle == null) return const SizedBox.shrink();
    final minFare = _vehicle!.minimumFare.toDouble();
    final maxFare = (_suggestedFare * 2.0).clamp(minFare + 100, 2000.0);
    final goodFare = _suggestedFare.toDouble();
    final lowFare = (goodFare * 0.75).clamp(minFare, goodFare);

    String fareLabel;
    Color fareColor;
    if (_myFare <= 0 || _myFare < _vehicle!.minimumFare) {
      fareLabel = _t('بہت کم', 'Bahut Kam', 'Too Low');
      fareColor = Colors.redAccent;
    } else if (_myFare < lowFare) {
      fareLabel = _t('کم قیمت', 'Low Price', 'Low Price');
      fareColor = Colors.orange;
    } else if (_myFare <= goodFare * 1.1) {
      fareLabel = _t('اچھی قیمت', 'Good Price', 'Good Price');
      fareColor = const Color(0xFF27AE60);
    } else {
      fareLabel = _t('زیادہ قیمت', 'High Price', 'High Price');
      fareColor = const Color(0xFF4A90E2);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_t('قیمت کا پیمانہ', 'Price Scale', 'Price Scale'), style: TextStyle(color: _textHint, fontSize: 11, fontWeight: FontWeight.w600)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: fareColor.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(fareLabel, style: TextStyle(color: fareColor, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: fareColor,
            inactiveTrackColor: _surface,
            thumbColor: fareColor,
            overlayColor: fareColor.withOpacity(0.15),
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
          ),
          child: Slider(
            value: _myFare.toDouble().clamp(minFare, maxFare),
            min: minFare,
            max: maxFare,
            divisions: ((maxFare - minFare) / 10).round().clamp(1, 200),
            onChanged: (val) {
              final rounded = ((val / 10).round() * 10).toInt();
              setState(() => _myFare = rounded);
              _fareCtrl.text = rounded.toString();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Rs. ${minFare.toInt()}', style: TextStyle(color: _textHint, fontSize: 10)),
              Text('Rs. ${goodFare.toInt()} ${_t("تجویز", "Suggested", "Suggested")}', style: TextStyle(color: _vehicle!.color, fontSize: 10, fontWeight: FontWeight.w700)),
              Text('Rs. ${maxFare.toInt()}', style: TextStyle(color: _textHint, fontSize: 10)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _minimumFareWarning() {
    if (_vehicle == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(Icons.block_rounded, color: Colors.redAccent, size: 14),
          const SizedBox(width: 6),
          Text(
            _t('کم از کم کرایہ Rs. ${_vehicle!.minimumFare} ہے', 'Minimum kiraya Rs. ${_vehicle!.minimumFare} hai', 'Minimum fare is Rs. ${_vehicle!.minimumFare}'),
            style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _farePerKmText() {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Rs. ${(_myFare / _distanceKm).round()}/km · ${_t('Rs. $_myFare بھیجا جائے گا', 'Rs. $_myFare bheja jayega', 'Offer: Rs. $_myFare')}',
        style: TextStyle(color: _textHint, fontSize: 11),
      ),
    );
  }

  Widget _buildPeakHourBadge() {
    final hour = DateTime.now().hour;
    final isPeak = (hour >= 8 && hour <= 11) || (hour >= 17 && hour <= 21);
    if (!isPeak || _hasInitialRouteResultData) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.schedule_rounded, color: Colors.orange, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _t('پیک اوقات: 25% اضافی کرایہ شامل', 'Peak hours: 25% izafa kiraye mein', 'Peak hour: 25% traffic surcharge applied'),
                style: const TextStyle(color: Colors.orange, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSurgeBadge() {
    if (!_pickupInSurge && !_dropInSurge) return const SizedBox.shrink();
    if (_hasInitialRouteResultData) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.deepOrange.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.deepOrange.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.local_fire_department_rounded, color: Colors.deepOrange, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _t(
                  'سرج زون: 1.5x کرایہ — ${_surgeZoneName ?? "مصروف علاقہ"}',
                  'Surge zone: 1.5x kiraya — ${_surgeZoneName ?? "masroof illaqa"}',
                  'Surge zone: 1.5x fare — ${_surgeZoneName ?? "busy area"}',
                ),
                style: const TextStyle(color: Colors.deepOrange, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _promoTile() {
    return GestureDetector(
      onTap: _showPromoSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _appliedPromo != null ? const Color(0xFF27AE60).withOpacity(0.1) : _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _appliedPromo != null ? const Color(0xFF27AE60).withOpacity(0.4) : _divider),
        ),
        child: Row(
          children: [
            Icon(Icons.local_offer_rounded, color: _appliedPromo != null ? const Color(0xFF27AE60) : _textHint, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _appliedPromo != null ? '✅ $_appliedPromo — ${_promoData!.label}' : _t('پروموکوڈ ڈالیں', 'Promo code daalein', 'Add Promo Code'),
                style: TextStyle(
                  color: _appliedPromo != null ? const Color(0xFF27AE60) : _textHint,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: _textHint, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _promoAppliedBox() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF27AE60).withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Text(_t('اصل:', 'Original:', 'Original:'), style: TextStyle(color: _textHint, fontSize: 12)),
            const SizedBox(width: 6),
            Text('Rs. $_myFare', style: TextStyle(color: _textHint, fontSize: 12, decoration: TextDecoration.lineThrough)),
            const Spacer(),
            Text(_t('رعایت کے بعد:', 'After discount:', 'After discount:'), style: TextStyle(color: _textSecond, fontSize: 12)),
            const SizedBox(width: 6),
            Text('Rs. $_finalFare', style: const TextStyle(color: Color(0xFF27AE60), fontSize: 14, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }

  Widget _sendRequestButton() {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _fareBelowMin ? Colors.grey.shade600 : _orange,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          elevation: 0,
        ),
        onPressed: (_fareBelowMin || _isBooking) ? null : _sendRequest,
        child: _isBooking
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_fareBelowMin ? Icons.block_rounded : Icons.send_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Text(
              _fareBelowMin ? _t('کرایہ بہت کم ہے', 'Kiraya kam hai', 'Fare too low') : _t('درخواست بھیجیں', 'Request Bhejein', 'Send Request'),
              style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900, fontSize: 15),
            ),
            if (!_fareBelowMin) ...[
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.18), borderRadius: BorderRadius.circular(10)),
                child: Text('Rs. $_finalFare', style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900, fontSize: 13)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _waitingSheet() {
    if (_vehicle == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(28),
        decoration: _sheetDecor(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            const SizedBox(height: 24),
            _PulsingCar(vehicleIcon: _vehicle!.icon, color: _vehicle!.color),
            const SizedBox(height: 24),
            Text(
              _t('ڈرائیور آفر کا انتظار...', 'Driver offer ka intezaar...', 'Waiting for driver offers...'),
              style: TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '${_t("آپ کی پیشکش:", "Aapki offer:", "Your offer:")} Rs. $_myFare',
              style: TextStyle(color: _vehicle!.color, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_rounded, color: Colors.green, size: 14),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      _t('اصلی ڈرائیوروں کو اطلاع دی جا رہی ہے...', 'Real drivers ko notify kiya ja raha hai...', 'Real drivers are being notified...'),
                      style: TextStyle(color: _textHint, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            if (_showRaiseFare) _raiseFareBox(),
            const SizedBox(height: 20),
            TextButton(
              onPressed: _cancelRide,
              child: Text(
                _t('درخواست منسوخ کریں', 'Request Cancel Karein', 'Cancel Request'),
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _raiseFareBox() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF27AE60).withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.35)),
        ),
        child: Column(
          children: [
            Text(
              _t('کوئی ڈرائیور نہیں ملا — کرایہ بڑھائیں؟', 'Koi driver nahi mila — kiraya barhain?', 'No drivers yet — try raising your fare?'),
              style: TextStyle(color: _textSecond, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27AE60),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 18),
                label: Text(
                  _t(
                    'کرایہ 20% بڑھائیں — Rs. ${(_myFare * 1.2).round()}',
                    'Kiraya 20% barhain — Rs. ${(_myFare * 1.2).round()}',
                    'Raise Fare 20% → Rs. ${(_myFare * 1.2).round()}',
                  ),
                  style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onPressed: _raiseFare,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _offersSheet() {
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.38,
      maxChildSize: 0.92,
      builder: (ctx, ctrl) => Container(
        decoration: _sheetDecor(),
        child: Column(
          children: [
            _sheetHandle(),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${_offers.length} ${_offers.length == 1 ? "offer" : "offers"} received', style: TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(_t('پسندیدہ ڈرائیور چنیں', 'Pasandida driver chunein', 'Choose your preferred driver'), style: TextStyle(color: _textSecond, fontSize: 11)),
                      ],
                    ),
                  ),
                  if (_vehicle != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: _vehicle!.color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                      child: Text('${_t("آپ کی پیشکش", "Aapki offer", "Your offer")}: Rs. $_myFare', style: TextStyle(color: _vehicle!.color, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                controller: ctrl,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _offers.length,
                itemBuilder: (_, i) => _AnimatedOfferCard(
                  key: ValueKey(_offers[i].driverId),
                  index: i,
                  child: _offerTile(_offers[i]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: TextButton(
                onPressed: _cancelRide,
                child: Text(_t('درخواست منسوخ کریں', 'Request Cancel', 'Cancel Request'), style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _offerTile(_DriverOffer driver) {
    if (_vehicle == null) return const SizedBox.shrink();
    final isCheaper = driver.offerFare < _myFare;
    final isHigher = driver.offerFare > _myFare;
    final initial = driver.driverName.isNotEmpty ? driver.driverName.substring(0, 1).toUpperCase() : 'D';

    double? driverDistKm;
    if (driver.driverLat != null && driver.driverLng != null && _srcLatLng != null) {
      final distM = Geolocator.distanceBetween(_srcLatLng!.latitude, _srcLatLng!.longitude, driver.driverLat!, driver.driverLng!);
      driverDistKm = distM / 1000;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCheaper
              ? const Color(0xFF27AE60).withOpacity(0.4)
              : isHigher
              ? Colors.redAccent.withOpacity(0.2)
              : _vehicle!.color.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: _vehicle!.color,
            backgroundImage: driver.profileUrl.isNotEmpty ? NetworkImage(driver.profileUrl) : null,
            child: driver.profileUrl.isEmpty ? Text(initial, style: TextStyle(color: _screenTextPrimary, fontSize: 22, fontWeight: FontWeight.w900)) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(driver.driverName, style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(_vehicle!.icon, color: _textHint, size: 12),
                    const SizedBox(width: 4),
                    Flexible(child: Text(driver.vehicleModel, overflow: TextOverflow.ellipsis, style: TextStyle(color: _textHint, fontSize: 10))),
                    const SizedBox(width: 8),
                    Text(driver.vehicleNumber, style: TextStyle(color: _textHint, fontSize: 9, fontFamily: 'monospace')),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, color: Colors.black26, size: 11),
                    const SizedBox(width: 4),
                    Text('${driver.etaMin} ${_t("منٹ", "min", "min")}', style: TextStyle(color: _textHint, fontSize: 10)),
                    if (driverDistKm != null) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.near_me_rounded, color: Colors.blueAccent, size: 11),
                      const SizedBox(width: 3),
                      Text('${driverDistKm.toStringAsFixed(1)} km ${_t("دور", "door", "away")}', style: const TextStyle(color: Colors.blueAccent, fontSize: 10, fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Rs. ${driver.offerFare}', style: TextStyle(color: isCheaper ? const Color(0xFF27AE60) : isHigher ? Colors.redAccent : _textPrimary, fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _acceptOffer(driver),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(12)),
                  child: Text(_t('قبول کریں', 'Accept', 'Accept'), style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900, fontSize: 12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _acceptedSheet() {
    final driver = _acceptedDriver;
    if (driver == null || _vehicle == null) return const SizedBox.shrink();

    final driverArrived = _rideStatus == 'driver_arrived';
    final rideStarted = _rideStatus == 'ongoing';
    final minLeft = (_driverWaitSecondsLeft / 60).floor();
    final secLeft = _driverWaitSecondsLeft % 60;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: _sheetDecor(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            const SizedBox(height: 14),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: _vehicle!.color.withOpacity(0.15),
                  child: Text(driver.driverName.substring(0, 1).toUpperCase(), style: TextStyle(color: _vehicle!.color, fontSize: 22, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(driver.driverName, style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, color: Colors.amber, size: 13),
                          const SizedBox(width: 3),
                          Text(driver.rating.toStringAsFixed(1), style: TextStyle(color: _textSecond, fontSize: 12)),
                          const SizedBox(width: 10),
                          Text(driver.vehicleNumber, style: TextStyle(color: _vehicle!.color, fontSize: 11, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Rs. ${driver.offerFare}', style: TextStyle(color: _vehicle!.color, fontSize: 20, fontWeight: FontWeight.w900)),
                    Text(_payment, style: TextStyle(color: _textHint, fontSize: 11)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _divider)),
              child: Row(
                children: [
                  Icon(
                    rideStarted
                        ? Icons.route_rounded
                        : driverArrived
                        ? Icons.location_on_rounded
                        : _vehicle!.icon,
                    color: rideStarted
                        ? Colors.orange
                        : driverArrived
                        ? const Color(0xFF27AE60)
                        : _vehicle!.color,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      rideStarted
                          ? _t('آپ کا سفر شروع ہو چکا ہے', 'Aap ka safar shuru ho chuka hai', 'Your ride has started')
                          : driverArrived
                          ? _t('ڈرائیور pickup پر پہنچ گیا ہے', 'Driver pickup par pohanch gaya hai', 'Driver has arrived at pickup')
                          : driver.vehicleModel,
                      style: TextStyle(color: _textSecond, fontSize: 13, fontWeight: driverArrived ? FontWeight.w800 : FontWeight.normal),
                    ),
                  ),
                  Text(
                    rideStarted
                        ? _t('On Trip', 'Trip par', 'On Trip')
                        : driverArrived
                        ? '${minLeft.toString().padLeft(1, '0')}:${secLeft.toString().padLeft(2, '0')}'
                        : (_liveEtaMin <= 1 ? _t('ابھی آ رہا ہے', 'Abhi aa raha hai', 'Arriving now') : '$_liveEtaMin ${_t("منٹ", "min", "min away")}'),
                    style: TextStyle(
                      color: driverArrived ? Colors.redAccent : const Color(0xFF27AE60),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (driverArrived) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.30)),
                ),
                child: Column(children: [
                  Row(children: [
                    const Icon(Icons.timer_rounded, color: Color(0xFF27AE60), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _t(
                          'ڈرائیور صرف 5 منٹ انتظار کرے گا۔',
                          'Driver sirf 5 min wait karega.',
                          'Driver will wait maximum 5 minutes.',
                        ),
                        style: const TextStyle(color: Color(0xFF27AE60), fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _passengerComingSent ? null : _confirmPassengerComing,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _passengerComingSent ? _surface : const Color(0xFF27AE60),
                        foregroundColor: _passengerComingSent ? _textHint : Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(
                        _passengerComingSent ? Icons.check_circle_rounded : Icons.directions_walk_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _passengerComingSent
                            ? _t('ڈرائیور کو بتا دیا گیا', 'Driver ko bata diya', 'Driver notified')
                            : _t('میں آ رہا ہوں', 'Main aa raha hoon', 'I AM COMING'),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
            if (_driverLatLng != null && _liveDriverDistanceKm > 0 && !driverArrived && !rideStarted) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.blueAccent.withOpacity(0.2))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.near_me_rounded, color: Colors.blueAccent, size: 14),
                    const SizedBox(width: 8),
                    Text(
                      _liveDriverDistanceKm < 0.1
                          ? _t('ڈرائیور قریب آ گیا!', 'Driver paas aa gaya!', 'Driver is very close!')
                          : _t(
                        'ڈرائیور ${_liveDriverDistanceKm.toStringAsFixed(1)} کلومیٹر دور ہے',
                        'Driver ${_liveDriverDistanceKm.toStringAsFixed(1)} km door hai',
                        'Driver is ${_liveDriverDistanceKm.toStringAsFixed(1)} km away',
                      ),
                      style: const TextStyle(color: Colors.blueAccent, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _actionBtn(label: _t('کال', 'Call', 'CALL'), icon: Icons.call_rounded, color: const Color(0xFF2ECC71), onTap: () => _snack(_t('ڈرائیور کو کال...', 'Driver ko call...', 'Calling driver...'), Colors.blueAccent))),
                const SizedBox(width: 12),
                Expanded(child: _actionBtn(label: _t('منسوخ', 'Cancel', 'CANCEL'), icon: Icons.cancel_rounded, color: Colors.redAccent, onTap: _cancelRide)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPromoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: _divider, borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text(_t('پروموکوڈ', 'Promo Code', 'Promo Code'), style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _kPromoCodes.entries.map((e) {
                return GestureDetector(
                  onTap: () => _promoCtrl.text = e.key,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xFF27AE60).withOpacity(0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF27AE60).withOpacity(0.3))),
                    child: Column(
                      children: [
                        Text(e.key, style: const TextStyle(color: Color(0xFF27AE60), fontWeight: FontWeight.w800, fontSize: 12)),
                        Text(e.value.label, style: TextStyle(color: _textHint, fontSize: 10)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _promoCtrl,
              textCapitalization: TextCapitalization.characters,
              style: TextStyle(color: _textPrimary),
              decoration: InputDecoration(
                hintText: 'GOLAHORE50',
                hintStyle: TextStyle(color: _textHint),
                filled: true,
                fillColor: _surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _orange, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: () {
                  final code = _promoCtrl.text.trim().toUpperCase();
                  final promo = _kPromoCodes[code];
                  Navigator.pop(ctx);
                  if (promo != null) {
                    setState(() {
                      _appliedPromo = code;
                      _promoData = promo;
                    });
                    _snack('✅ ${promo.label} applied!', const Color(0xFF27AE60));
                  } else if (code.isNotEmpty) {
                    _snack(_t('غلط کوڈ', 'Invalid code', 'Invalid promo code'), Colors.redAccent);
                  }
                },
                child: Text(_t('لگائیں', 'Apply', 'Apply'), style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    final avatarLetter = _userName.isNotEmpty
        ? _userName[0].toUpperCase()
        : _userEmail.isNotEmpty
        ? _userEmail[0].toUpperCase()
        : 'U';
    final shownName = _userName.isNotEmpty
        ? _userName
        : _userEmail.isNotEmpty
        ? _userEmail.split('@').first
        : '---';

    return Drawer(
      backgroundColor: _card,
      width: MediaQuery.of(context).size.width * 0.82,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _darkMode ? [(_screenDark ? const Color(0xFF1A1A1A) : Colors.white), const Color(0xFF2A2A2A)] : [_orange, _orangeLight],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: _profileLoading
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(avatarLetter, style: TextStyle(color: _screenTextPrimary, fontSize: 26, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 14),
                Text(shownName, style: TextStyle(color: _screenTextPrimary, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_userEmail, style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 12)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerSection(_t('مین مینو', 'Main Menu', 'MAIN MENU')),
                _drawerTile(Icons.home_rounded, _t('ہوم', 'Home', 'Home'), onTap: () => Navigator.pop(context)),
                _drawerTile(Icons.directions_bus_rounded, _t('پبلک موڈ', 'Public Mode', 'Switch to Public Mode'), onTap: () {
                  Navigator.pop(context);
                  _switchToPublicMode();
                }),
                _drawerTile(Icons.drive_eta_rounded, _t('ڈرائیور موڈ', 'Driver Mode', 'Switch to Driver Mode'),
                    iconColor: _orange,
                    onTap: () {
                      Navigator.pop(context);
                      _switchToDriverMode();
                    }),
                _drawerSection(_t('حفاظت', 'Safety', 'SAFETY')),
                _drawerTile(Icons.security_rounded, _t('حفاظتی موڈ', 'Safety Mode', 'Safety Mode'), iconColor: Colors.redAccent, onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => SafetyModeScreen(language: _currentLanguage)));
                }),
                _drawerSection(_t('ترتیبات', 'Settings', 'SETTINGS')),
                ListTile(
                  leading: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _darkMode ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                      color: Colors.blueGrey, size: 18,
                    ),
                  ),
                  title: Text(
                    _darkMode
                        ? _t('لائٹ موڈ', 'Light Mode', 'Light Mode')
                        : _t('ڈارک موڈ', 'Dark Mode', 'Dark Mode'),
                    style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  trailing: Switch(
                    value: _darkMode,
                    activeColor: _orange,
                    onChanged: (val) {
                      _saveTheme(val);
                    },
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onTap: () {
                    _saveTheme(!_darkMode);
                  },
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                _drawerSection(_t('زبان', 'Zaban', 'LANGUAGE')),
                _buildLangTile('English', 'Official Language', Icons.language_rounded, 'English'),
                _buildLangTile('اردو', 'قومی زبان', Icons.translate_rounded, 'Urdu'),
                _buildLangTile('Roman Urdu', 'Urdu in English Script', Icons.text_fields_rounded, 'Roman Urdu'),
                _drawerTile(Icons.help_center_rounded, _t('مدد اور سپورٹ', 'Help aur Support', 'Help & Support'), onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => HelpSupportScreen(language: _currentLanguage)));
                }),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: _divider))),
            child: _drawerTile(Icons.logout_rounded, _t('لاگ آؤٹ', 'Logout', 'Logout'), iconColor: Colors.redAccent, textColor: Colors.redAccent, onTap: () {
              Navigator.pop(context);
              _logout();
            }),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  BoxDecoration _sheetDecor() {
    return BoxDecoration(
      color: _card,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(_darkMode ? 0.6 : 0.12),
          blurRadius: _darkMode ? 30 : 20,
          offset: const Offset(0, -2),
        ),
      ],
      border: Border.all(color: _darkMode ? Colors.white.withOpacity(0.05) : Colors.orange.shade100.withOpacity(0.8)),
    );
  }

  Widget _sheetHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: Container(width: 44, height: 4, decoration: BoxDecoration(color: _divider, borderRadius: BorderRadius.circular(10))),
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _darkMode ? Colors.black.withOpacity(0.8) : Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: _darkMode ? Colors.white12 : _orange.withOpacity(0.4), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 8)],
        ),
        child: Icon(icon, color: _darkMode ? Colors.white : Colors.black87, size: 18),
      ),
    );
  }

  Widget _editableSourceRow() {
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            _recenterToLive();
          },
          child: const Icon(Icons.my_location_rounded, color: Color(0xFF27AE60), size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: _srcCtrl,
            style: TextStyle(color: _textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: _t('کہاں سے؟', 'Kahan se?', 'Pickup location'),
              hintStyle: TextStyle(color: _textHint),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onChanged: (val) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 600), () async {
                if (val.trim().isNotEmpty) {
                  final ll = await _geocode(val.trim());
                  if (ll != null && mounted) {
                    setState(() {
                      _srcLatLng = ll;
                      _isCentered = false;
                    });
                    if (_mapReady) {
                      try { _mapCtrl.move(ll, _mapCtrl.camera.zoom); } catch (_) {}
                    }
                  }
                }
              });
            },
            onSubmitted: (_) async {
              final ll = await _geocode(_srcCtrl.text.trim());
              if (ll != null && mounted) {
                setState(() {
                  _srcLatLng = ll;
                  _isCentered = false;
                });
                if (_mapReady) {
                  try { _mapCtrl.move(ll, 15.0); } catch (_) {}
                }
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _routeSummaryTile() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _divider)),
      child: Row(
        children: [
          Column(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: Color(0xFF2ECC71), shape: BoxShape.circle)),
              Container(width: 1.5, height: 20, color: Colors.white12),
              const Icon(Icons.location_pin, color: Color(0xFFE74C3C), size: 12),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_srcCtrl.text, style: TextStyle(color: _textSecond, fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text(_dstCtrl.text, style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (_vehicle != null) Icon(_vehicle!.icon, color: _vehicle!.color, size: 20),
        ],
      ),
    );
  }

  Widget _fareAdjBtn(IconData icon, int delta) {
    return GestureDetector(
      onTap: () {
        final newVal = (_myFare + delta).clamp(0, 9999);
        setState(() => _myFare = newVal);
        _fareCtrl.text = newVal.toString();
      },
      child: Container(
        width: 32,
        height: 28,
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: _textSecond, size: 16),
      ),
    );
  }

  Widget _payChip(String method, IconData icon, Color color) {
    final sel = _payment == method;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _payment = method),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: sel ? color.withOpacity(0.12) : _surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? color : _divider, width: sel ? 1.5 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, color: sel ? color : _textHint, size: 18),
              const SizedBox(height: 4),
              Text(method, style: TextStyle(color: sel ? color : _textHint, fontSize: 9, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.3))),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _buildLangTile(String title, String subtitle, IconData icon, String langValue) {
    final bool sel = _currentLanguage == langValue;
    return ListTile(
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: sel ? _orange.withOpacity(0.18) : _surface,
          borderRadius: BorderRadius.circular(10),
          border: sel ? Border.all(color: _orange.withOpacity(0.5)) : null,
        ),
        child: Icon(icon, color: sel ? _orange : _textSecond, size: 18),
      ),
      title: Text(title, style: TextStyle(
          color: sel ? _orange : _textPrimary,
          fontSize: 14,
          fontWeight: sel ? FontWeight.w800 : FontWeight.w500)),
      subtitle: Text(subtitle, style: TextStyle(color: _textHint, fontSize: 11)),
      trailing: sel
          ? Icon(Icons.check_circle_rounded, color: _orange, size: 20)
          : Icon(Icons.chevron_right_rounded, color: _textHint, size: 18),
      onTap: () {
        setState(() => _currentLanguage = langValue);
        Navigator.pop(context);
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  void _switchToDriverMode() {
    // Always go to role selection screen first.
    // From there, user can choose Driver and DriverLoginScreen will handle login/dashboard flow.
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => UserModeScreen(language: _currentLanguage)),
    );
  }

  Widget _drawerSection(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(label, style: const TextStyle(color: _orange, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
    );
  }

  Widget _drawerTile(
      IconData icon,
      String title, {
        required VoidCallback onTap,
        Color? iconColor,
        Color? textColor,
        Widget? trailing,
      }) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: (iconColor ?? _orange).withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: iconColor ?? _orange, size: 18),
      ),
      title: Text(title, style: TextStyle(color: textColor ?? _textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
      trailing: trailing ?? Icon(Icons.chevron_right_rounded, color: _textSecond, size: 18),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
//  SUPPORT WIDGETS
// ══════════════════════════════════════════════════════════════════════

class _RotatingDriverIcon extends StatelessWidget {
  final IconData vehicleIcon;
  final Color color;
  final double heading;

  const _RotatingDriverIcon({
    required this.vehicleIcon,
    required this.color,
    required this.heading,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: heading / 360.0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: color.withOpacity(0.5), blurRadius: 14)],
        ),
        child: Icon(vehicleIcon, color: Colors.black, size: 24),
      ),
    );
  }
}

class _AnimatedOfferCard extends StatefulWidget {
  final int index;
  final Widget child;

  const _AnimatedOfferCard({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<_AnimatedOfferCard> createState() => _AnimatedOfferCardState();
}

class _AnimatedOfferCardState extends State<_AnimatedOfferCard> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 350 + widget.index * 80),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
    );
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class _LiveLocationDot extends StatefulWidget {
  const _LiveLocationDot();

  @override
  State<_LiveLocationDot> createState() => _LiveLocationDotState();
}

class _LiveLocationDotState extends State<_LiveLocationDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.7, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 52 * _pulse.value,
            height: 52 * _pulse.value,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF27AE60).withOpacity(0.15 * _pulse.value)),
          ),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF27AE60).withOpacity(0.25), border: Border.all(color: Colors.white, width: 2)),
          ),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF27AE60),
              boxShadow: [BoxShadow(color: Color(0xFF27AE60), blurRadius: 8, spreadRadius: 1)],
            ),
          ),
        ],
      ),
    );
  }
}

class _PulsingCar extends StatefulWidget {
  final IconData vehicleIcon;
  final Color color;

  const _PulsingCar({
    required this.vehicleIcon,
    required this.color,
  });

  @override
  State<_PulsingCar> createState() => _PulsingCarState();
}

class _PulsingCarState extends State<_PulsingCar> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 0.88, end: 1.12).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut)),
      child: Container(
        width: 90,
        height: 90,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withOpacity(0.1),
          border: Border.all(color: widget.color.withOpacity(0.35), width: 2),
        ),
        child: Icon(widget.vehicleIcon, color: widget.color, size: 42),
      ),
    );
  }
}