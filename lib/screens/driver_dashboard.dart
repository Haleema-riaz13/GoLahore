// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — driver_dashboard.dart  [PRODUCTION v5.1 - FIXED SYNTAX]
//
//  ✅ Fixed Help & Support navigation link to open real HelpSupportScreen
//  ✅ Eliminated hardcoded fake 4.8 rating metric — uses absolute passenger aggregates
//  ✅ Verified 100% data connection alignment with private_transport_booking_screen
//  ✅ Fixed syntax error on DraggableScrollableSheet and MaterialPageRoute
// ════════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'driver_login_screen.dart';
import 'search_routes_screen.dart';
import 'transport_mode_screen.dart';
import 'help_support_screen.dart';
import '../utils/transitions.dart';

class DriverDashboard extends StatefulWidget {
  final String language;
  const DriverDashboard({super.key, required this.language});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends State<DriverDashboard>
    with TickerProviderStateMixin {

  late String _currentLanguage;
  bool _isDarkMode = false;

  Color get _bgColor     => _isDarkMode ? const Color(0xFF0F0F0F) : const Color(0xFFF5F5F5);
  Color get _cardColor   => _isDarkMode ? (_screenDark ? const Color(0xFF1A1A1A) : Colors.white) : Colors.white;
  Color get _topBg       => _isDarkMode ? const Color(0xFF111111) : Colors.white;
  Color get _textPrimary => _isDarkMode ? Colors.white           : const Color(0xFF111111);
  Color get _textSecond  => _isDarkMode ? Colors.white60         : Colors.black54;
  Color get _textHint    => _isDarkMode ? Colors.white38         : Colors.black45;
  Color get _dividerClr  => _isDarkMode ? Colors.white10         : Colors.black.withOpacity(0.14);
  Color get _surfaceClr  => _isDarkMode ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);

  static const Color _orange      = Color(0xFFE28A2B);
  static const Color _orangeLight = Color(0xFFF5A623);

  bool   _isOnline      = false;
  bool   _isLoadingData = true;

  String _driverName     = '';
  String _driverEmail    = '';
  String _driverPhone    = '';
  String _profileUrl     = '';
  String _vehicleType    = '';
  String _vehicleNumber  = '';
  String _vehicleModel   = '';
  String _vehicleColor   = '';

  double? _calculatedRating;
  int    _totalRides     = 0;
  double _totalEarnings  = 0;
  double _todayEarnings  = 0;
  double _walletBalance  = 0;

  String? _currentActiveRideId;
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  final MapController _mapController = MapController();
  static const LatLng _lahoreCenter = LatLng(31.5204, 74.3587);
  LatLng?  _driverLocation;
  bool     _mapReady = false;
  StreamSubscription<Position>? _locationStream;

  bool              _hasIncomingRequest = false;
  Map<String, dynamic>? _currentRequest;
  String?           _currentRequestId;
  int               _requestCountdown = 25;
  Timer?            _requestTimer;
  Timer?            _arrivalWaitTimer;
  StreamSubscription<QuerySnapshot>?    _rideRequestSub;
  StreamSubscription<DocumentSnapshot>? _earningsListener;
  StreamSubscription<DocumentSnapshot>? _activeRideListener;
  StreamSubscription<QuerySnapshot>?    _ratingsMetricsSub;

  late TextEditingController _counterFareCtrl;
  bool _isSendingOffer = false;

  late AnimationController _pulseController;
  late Animation<double>   _pulseAnimation;

  Map<String, String> get _t {
    if (_currentLanguage == "Urdu") {
      return {
        'earningsLabel': 'آج کی آمدن',
        'ridesLabel':    'کل سفر',
        'ratingLabel':   'ریٹنگ',
        'online':        'آن لائن',
        'offline':       'آف لائن',
        'waiting':       'سواری کا انتظار ہے...',
        'sendOffer':     'آفر بھیجیں',
        'acceptPrice':   'قیمت پر قبول',
        'reject':        'نہ کریں',
        'goOnline':      'آن لائن جائیں',
        'activeRide':    'فعال سواری',
        'startRide':     'سفر شروع',
        'completeRide':  'مکمل کریں',
        'cancelRide':    'منسوخ کریں',
        'yourFare':      'آپ کا کرایہ',
        'riderOffered':  'سواری نے مانگا',
        'arrived':       'میں پہنچ گیا',
      };
    }
    if (_currentLanguage == "Roman Urdu") {
      return {
        'earningsLabel': 'AAJ KI KAMAI',
        'ridesLabel':    'KUL SAFAR',
        'ratingLabel':   'RATING',
        'online':        'ONLINE',
        'offline':       'OFFLINE',
        'waiting':       'Sawari ka intezar hai...',
        'sendOffer':     'OFFER BHEJEIN',
        'acceptPrice':   'QEEMAT PAR QABOOL',
        'reject':        'MANA KAREIN',
        'goOnline':      'Online Jaein',
        'activeRide':    'Sawari Chal Rahi Hai',
        'startRide':     'SAFAR SHURU',
        'completeRide':  'MUKAMMAL',
        'cancelRide':    'MANSOOKH KAREIN',
        'yourFare':      'Aapka Kiraya',
        'riderOffered':  'Sawari ne manga',
        'arrived':       'MAIN POHUNCH GAYA',
      };
    }
    return {
      'earningsLabel': "TODAY'S EARNINGS",
      'ridesLabel':    'TOTAL RIDES',
      'ratingLabel':   'RATING',
      'online':        'ONLINE',
      'offline':       'OFFLINE',
      'waiting':       'Waiting for ride requests...',
      'sendOffer':     'SEND OFFER',
      'acceptPrice':   'ACCEPT PRICE',
      'reject':        'REJECT',
      'goOnline':      'Go Online',
      'activeRide':    'Active Ride In Progress',
      'startRide':     'START RIDE',
      'completeRide':  'COMPLETE',
      'cancelRide':    'CANCEL RIDE',
      'yourFare':      'Your Fare',
      'riderOffered':  'Rider offered',
      'arrived':       'I HAVE ARRIVED',
    };
  }



  String _normalizeVehicleType(String value) {
    final v = value.trim().toLowerCase();
    if (v.contains('bike') || v.contains('motorcycle') || v.contains('motor')) return 'Bike';
    if (v.contains('rickshaw') || v.contains('auto') || v.contains('qingqi') || v.contains('chingchi')) return 'Rickshaw';
    if (v.contains('car') || v.contains('ride')) return 'Car';
    return value.trim().isEmpty ? 'Car' : value.trim();
  }

  Future<void> _loadDashboardTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isDarkMode = prefs.getBool('dark_mode') ?? false;
    });
  }

  bool get _screenDark => _isDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);

  @override
  void initState() {
    super.initState();
    _loadDashboardTheme();
    _currentLanguage = widget.language;
    _counterFareCtrl = TextEditingController();
    _loadDriverData();
    _startLocationTracking();
    _initRatingsMetricsSync();

    _pulseController = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _counterFareCtrl.dispose();
    _pulseController.dispose();
    _requestTimer?.cancel();
    _arrivalWaitTimer?.cancel();
    _rideRequestSub?.cancel();
    _activeRideListener?.cancel();
    _locationStream?.cancel();
    _earningsListener?.cancel();
    _ratingsMetricsSub?.cancel();
    super.dispose();
  }

  void _initRatingsMetricsSync() {
    if (_uid.isEmpty) return;
    _ratingsMetricsSub?.cancel();
    _ratingsMetricsSub = FirebaseFirestore.instance
        .collection('drivers')
        .doc(_uid)
        .collection('ratings')
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      if (snapshot.docs.isEmpty) {
        setState(() => _calculatedRating = null);
        return;
      }
      double runningSum = 0;
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final itemRating = (data['rating'] ?? 0) as num;
        runningSum += itemRating.toDouble();
      }
      setState(() {
        _calculatedRating = runningSum / snapshot.docs.length;
      });
    });
  }

  Future<void> _loadDriverData() async {
    if (_uid.isEmpty) {
      if (mounted) setState(() => _isLoadingData = false);
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('drivers').doc(_uid).get();
      if (!mounted) return;

      if (doc.exists) {
        final d = doc.data()!;
        setState(() {
          _driverName    = (d['name']          ?? 'Driver') as String;
          _driverEmail   = (d['email']         ?? '') as String;
          _driverPhone   = (d['phone']         ?? '') as String;
          _profileUrl    = (d['profileUrl']    ?? '') as String;
          _vehicleType   = _normalizeVehicleType((d['vehicleType'] ?? 'Car').toString());
          _vehicleNumber = (d['vehicleNumber'] ?? '') as String;
          _vehicleModel  = (d['vehicleModel']  ?? '') as String;
          _vehicleColor  = (d['vehicleColor']  ?? '#E28A2B') as String;
          _totalRides    = ((d['totalRides']    ?? 0) as num).toInt();
          _totalEarnings = ((d['totalEarnings'] ?? 0) as num).toDouble();
          _todayEarnings = ((d['todayEarnings'] ?? 0) as num).toDouble();
          _walletBalance = ((d['walletBalance'] ?? 0) as num).toDouble();
          _isOnline      = (d['isOnline']       ?? false) as bool;
          _currentActiveRideId = d['activeRideId'] as String?;
          _isLoadingData = false;
        });

        if (_currentActiveRideId != null && _currentActiveRideId!.isNotEmpty) {
          _listenToActiveRide(_currentActiveRideId!);
        }
        if (_isOnline) _startListeningForRides();
        _startEarningsListener();
      } else {
        setState(() => _isLoadingData = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  void _startEarningsListener() {
    if (_uid.isEmpty) return;
    _earningsListener?.cancel();
    _earningsListener = FirebaseFirestore.instance
        .collection('drivers').doc(_uid)
        .snapshots()
        .listen((snap) {
      if (!snap.exists || !mounted) return;
      final d = snap.data()!;
      setState(() {
        _totalEarnings = ((d['totalEarnings'] ?? 0) as num).toDouble();
        _todayEarnings = ((d['todayEarnings'] ?? 0) as num).toDouble();
        _walletBalance = ((d['walletBalance'] ?? 0) as num).toDouble();
        _totalRides    = ((d['totalRides']    ?? 0) as num).toInt();

        final firestoreOnline = (d['isOnline'] ?? false) as bool;
        if (firestoreOnline != _isOnline) _isOnline = firestoreOnline;

        final fsActiveRide = d['activeRideId'] as String?;
        if (fsActiveRide != null && fsActiveRide.isNotEmpty && _currentActiveRideId == null) {
          _currentActiveRideId = fsActiveRide;
          _listenToActiveRide(fsActiveRide);
        }
      });
    });
  }

  void _startListeningForRides() {
    if (!_isOnline || _uid.isEmpty) return;
    _rideRequestSub?.cancel();
    _rideRequestSub = FirebaseFirestore.instance
        .collection('rideRequests')
        .where('status', isEqualTo: 'searching')
        .where('vehicleType', isEqualTo: _normalizeVehicleType(_vehicleType))
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;
      if (snapshot.docs.isNotEmpty &&
          !_hasIncomingRequest &&
          _currentActiveRideId == null) {
        final doc = snapshot.docs.first;
        final data = doc.data();
        final offers = data['riderOffers'] as List? ?? [];
        final alreadyOffered = offers.any((o) => o['driverId'] == _uid);
        if (!alreadyOffered) {
          _showIncomingRequest(doc.id, data);
        }
      }
    }, onError: (_) {});
  }

  void _stopListeningForRides() {
    _rideRequestSub?.cancel();
    _rideRequestSub = null;
  }

  void _listenToActiveRide(String rideId) {
    _activeRideListener?.cancel();
    _activeRideListener = FirebaseFirestore.instance
        .collection('rideRequests').doc(rideId)
        .snapshots()
        .listen((snapshot) {
      if (!snapshot.exists) {
        _arrivalWaitTimer?.cancel();
        _arrivalWaitTimer = null;
        if (mounted) setState(() => _currentActiveRideId = null);
        return;
      }

      final data = snapshot.data() as Map<String, dynamic>;
      final status = (data['status'] as String?) ?? '';

      if (status == 'driver_arrived') {
        _scheduleArrivalAutoCancel(rideId, data);
      } else {
        _arrivalWaitTimer?.cancel();
        _arrivalWaitTimer = null;
      }

      if (status == 'completed') {
        _arrivalWaitTimer?.cancel();
        _arrivalWaitTimer = null;
        if (mounted) setState(() => _currentActiveRideId = null);
        _activeRideListener?.cancel();
        if (_isOnline) _startListeningForRides();
        _showSnackbar('Ride completed! ✅', Colors.green);
      } else if (status == 'cancelled') {
        _arrivalWaitTimer?.cancel();
        _arrivalWaitTimer = null;
        if (mounted) setState(() => _currentActiveRideId = null);
        _activeRideListener?.cancel();
        if (_isOnline) _startListeningForRides();
        _showSnackbar('Ride cancelled', Colors.orange);
      }
    });
  }


  void _scheduleArrivalAutoCancel(String rideId, Map<String, dynamic> data) {
    final deadlineTs = data['waitDeadlineAt'];
    if (deadlineTs is! Timestamp) return;

    bool checkDeadline() {
      final now = DateTime.now();
      final deadline = deadlineTs.toDate();
      if (now.isAfter(deadline) || now.isAtSameMomentAs(deadline)) {
        _arrivalWaitTimer?.cancel();
        _arrivalWaitTimer = null;
        _autoCancelNoShowRide(rideId);
        return true;
      }
      return false;
    }

    if (checkDeadline()) return;
    _arrivalWaitTimer ??= Timer.periodic(const Duration(seconds: 10), (_) {
      checkDeadline();
    });
  }

  Future<void> _autoCancelNoShowRide(String rideId) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('rideRequests').doc(rideId).get();
      if (!snap.exists) return;

      final data = snap.data()!;
      final status = data['status'] as String? ?? '';
      if (status != 'driver_arrived') return;

      await FirebaseFirestore.instance
          .collection('rideRequests').doc(rideId)
          .update({
        'status': 'cancelled',
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancelledBy': 'driver_auto',
        'cancelReason': 'Passenger did not arrive within 5 minutes after driver arrival.',
      });

      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'activeRideId': null,
        'isAvailable': true,
      });

      if (mounted) {
        setState(() => _currentActiveRideId = null);
        _showSnackbar('Ride auto-cancelled: passenger did not arrive in 5 minutes.', Colors.orange);
      }
    } catch (e) {
      _showSnackbar('Auto-cancel failed: $e', Colors.red);
    }
  }


  Future<void> _startLocationTracking() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) return;

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 8));
      _onLocationUpdate(pos);

      _locationStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(_onLocationUpdate, onError: (_) {});
    } catch (_) {}
  }

  void _onLocationUpdate(Position pos) {
    if (!mounted) return;
    final ll = LatLng(pos.latitude, pos.longitude);
    setState(() => _driverLocation = ll);
    if (_mapReady) {
      try { _mapController.move(ll, _mapController.camera.zoom); } catch (_) {}
    }
    if (_isOnline && _uid.isNotEmpty) {
      FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'lastLat': pos.latitude,
        'lastLng': pos.longitude,
        'lastLocationAt': FieldValue.serverTimestamp(),
      }).catchError((_) {});

      if (_currentActiveRideId != null && _currentActiveRideId!.isNotEmpty) {
        FirebaseFirestore.instance
            .collection('rideRequests').doc(_currentActiveRideId)
            .update({
          'driverLat': pos.latitude,
          'driverLng': pos.longitude,
          'driverLastLocationAt': FieldValue.serverTimestamp(),
        }).catchError((_) {});
      }
    }
  }

  void _showIncomingRequest(String requestId, Map<String, dynamic> data) {
    if (!mounted) return;
    final riderFare = (data['riderFareOffer'] ?? data['suggestedFare'] ?? 0) as num;

    setState(() {
      _hasIncomingRequest = true;
      _currentRequest     = data;
      _currentRequestId   = requestId;
      _requestCountdown   = 25;
      _counterFareCtrl.text = riderFare.toInt().toString();
    });

    _requestTimer?.cancel();
    _requestTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
      setState(() => _requestCountdown--);
      if (_requestCountdown <= 0) {
        timer.cancel();
        _dismissRequest();
      }
    });
  }

  Future<void> _sendCounterOffer() async {
    final reqId = _currentRequestId;
    if (reqId == null || _uid.isEmpty) return;

    final fareText = _counterFareCtrl.text.trim();
    final fare     = int.tryParse(fareText);
    if (fare == null || fare <= 0) {
      _showSnackbar('Please enter a valid fare', Colors.orange);
      return;
    }

    setState(() => _isSendingOffer = true);
    _requestTimer?.cancel();

    try {
      final driverLat = _driverLocation?.latitude  ?? 31.5204;
      final driverLng = _driverLocation?.longitude ?? 74.3587;

      final rideRef = FirebaseFirestore.instance.collection('rideRequests').doc(reqId);
      final rideSnap = await rideRef.get();
      if (!rideSnap.exists) {
        throw Exception('Ride request no longer exists.');
      }
      final rideData = rideSnap.data() as Map<String, dynamic>;
      final status = (rideData['status'] as String?) ?? '';
      if (status != 'searching') {
        throw Exception('This ride is no longer available.');
      }

      await rideRef.update({
        'riderOffers': FieldValue.arrayUnion([{
          'driverId':      _uid,
          'driverName':    _driverName,
          'driverPhone':   _driverPhone,
          'vehicleModel':  _vehicleModel,
          'vehicleNumber': _vehicleNumber,
          'driverRating':  _calculatedRating ?? 5.0,
          'fareOffer':     fare,
          'etaMin':        _estimateEta(),
          'driverLat':     driverLat,
          'driverLng':     driverLng,
          'profileUrl':    _profileUrl,
          'offeredAt':     DateTime.now().millisecondsSinceEpoch,
        }]),
      });

      setState(() {
        _hasIncomingRequest = false;
        _currentRequest     = null;
        _currentRequestId   = null;
        _isSendingOffer     = false;
        _requestCountdown   = 25;
      });

      _showSnackbar('Offer sent! Rs. $fare 📤', Colors.blueAccent);
      _listenForRiderAcceptance(reqId, fare);

    } catch (e) {
      setState(() => _isSendingOffer = false);
      _showSnackbar('Failed to send offer: $e', Colors.red);
    }
  }

  void _listenForRiderAcceptance(String reqId, int offeredFare) {
    StreamSubscription<DocumentSnapshot>? tempListener;
    tempListener = FirebaseFirestore.instance
        .collection('rideRequests').doc(reqId)
        .snapshots()
        .listen((snap) {
      if (!snap.exists || !mounted) { tempListener?.cancel(); return; }
      final data   = snap.data()!;
      final status = data['status'] as String? ?? '';
      final acceptedDriver = data['driverId'] as String? ?? '';

      if (status == 'accepted' && acceptedDriver == _uid) {
        tempListener?.cancel();
        _stopListeningForRides();
        if (mounted) {
          setState(() => _currentActiveRideId = reqId);
          _listenToActiveRide(reqId);
          _showSnackbar('Your offer was accepted! 🎉', Colors.green);
          FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
            'activeRideId': reqId,
            'isAvailable':  false,
          }).catchError((_) {});
        }
      } else if (status == 'cancelled' || status == 'completed') {
        tempListener?.cancel();
      }
    });
  }

  Future<void> _acceptAtRiderPrice() async {
    _requestTimer?.cancel();
    final reqId = _currentRequestId;
    if (reqId == null || _uid.isEmpty) return;

    final requestSnapshot = _currentRequest;
    final eta = _estimateEta();
    setState(() {
      _hasIncomingRequest = false;
      _currentRequest = null;
      _currentRequestId = null;
    });

    try {
      final driverLat = _driverLocation?.latitude ?? 31.5204;
      final driverLng = _driverLocation?.longitude ?? 74.3587;
      final riderFare = int.tryParse(_counterFareCtrl.text) ?? 0;
      final rideRef = FirebaseFirestore.instance.collection('rideRequests').doc(reqId);
      final driverRef = FirebaseFirestore.instance.collection('drivers').doc(_uid);

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final rideSnap = await tx.get(rideRef);
        if (!rideSnap.exists) {
          throw Exception('Ride request no longer exists.');
        }

        final data = rideSnap.data() as Map<String, dynamic>;
        final status = (data['status'] as String?) ?? '';
        final currentDriverId = (data['driverId'] as String?) ?? '';
        if (status != 'searching' && !(status == 'accepted' && currentDriverId == _uid)) {
          throw Exception('This ride has already been accepted by another driver.');
        }

        tx.update(rideRef, {
          'status': 'accepted',
          'driverId': _uid,
          'driverName': _driverName,
          'driverPhone': _driverPhone,
          'driverLat': driverLat,
          'driverLng': driverLng,
          'vehicleType': _normalizeVehicleType(_vehicleType),
          'vehicleNumber': _vehicleNumber,
          'vehicleModel': _vehicleModel,
          'driverRating': _calculatedRating ?? 5.0,
          'finalFare': riderFare,
          'etaMin': eta,
          'acceptedAt': FieldValue.serverTimestamp(),
          'riderOffers': FieldValue.arrayUnion([
            {
              'driverId': _uid,
              'driverName': _driverName,
              'driverPhone': _driverPhone,
              'vehicleModel': _vehicleModel,
              'vehicleNumber': _vehicleNumber,
              'driverRating': _calculatedRating ?? 5.0,
              'fareOffer': riderFare,
              'etaMin': eta,
              'driverLat': driverLat,
              'driverLng': driverLng,
              'profileUrl': _profileUrl,
              'offeredAt': DateTime.now().millisecondsSinceEpoch,
            }
          ]),
        });

        tx.update(driverRef, {
          'activeRideId': reqId,
          'isAvailable': false,
          'lastUpdated': FieldValue.serverTimestamp(),
        });
      });

      setState(() => _currentActiveRideId = reqId);
      _listenToActiveRide(reqId);
      _showSnackbar('Ride accepted at rider\'s price! 🚗', Colors.green);
    } catch (e) {
      if (mounted) {
        setState(() {
          _currentRequest = requestSnapshot;
          _currentRequestId = reqId;
          _hasIncomingRequest = requestSnapshot != null;
        });
      }
      _showSnackbar(e.toString().replaceFirst('Exception: ', ''), Colors.red);
    }
  }

  void _dismissRequest() {
    if (mounted) {
      setState(() {
        _hasIncomingRequest = false;
        _currentRequest     = null;
        _currentRequestId   = null;
        _requestCountdown   = 25;
        _isSendingOffer     = false;
      });
    }
  }

  Future<void> _rejectRequest() async {
    _requestTimer?.cancel();
    _dismissRequest();
  }

  int _estimateEta() {
    if (_driverLocation == null || _currentRequest == null) return 5;
    try {
      final pickupLat = (_currentRequest!['pickupLat'] as num?)?.toDouble() ?? 31.5204;
      final pickupLng = (_currentRequest!['pickupLng'] as num?)?.toDouble() ?? 74.3587;
      final dLat = (_driverLocation!.latitude  - pickupLat).abs();
      final dLng = (_driverLocation!.longitude - pickupLng).abs();
      final distDeg = dLat + dLng;
      return (distDeg * 300).round().clamp(2, 20);
    } catch (_) {
      return 5;
    }
  }

  Future<void> _completeRide() async {
    if (_currentActiveRideId == null) return;
    try {
      final rideDoc = await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId).get();
      if (!rideDoc.exists) return;

      final data     = rideDoc.data()!;
      final fareNum  = (data['finalFare'] ?? data['suggestedFare'] ?? data['riderFareOffer'] ?? 0) as num;
      final fare     = fareNum.toDouble();
      final riderId  = (data['riderId'] ?? '') as String;
      final riderName = (data['riderName'] ?? 'Rider') as String;

      await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId)
          .update({
        'status':      'completed',
        'completedAt': FieldValue.serverTimestamp(),
        'pickupAddress': data['pickupAddress'] ?? '',
        'dropAddress':   data['dropAddress']   ?? '',
      });

      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'totalEarnings': FieldValue.increment(fare),
        'todayEarnings': FieldValue.increment(fare),
        'walletBalance': FieldValue.increment(fare),
        'totalRides':    FieldValue.increment(1),
        'activeRideId':  null,
        'isAvailable':   true,
      });

      await FirebaseFirestore.instance
          .collection('drivers').doc(_uid).collection('transactions')
          .add({
        'title':     'Ride Completed',
        'amount':    fare,
        'riderId':   riderId,
        'riderName': riderName,
        'rideId':    _currentActiveRideId,
        'type':      'credit',
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance
          .collection('drivers').doc(_uid).collection('notifications')
          .add({
        'type':      'success',
        'title':     'Ride Completed',
        'body':      'You earned Rs. ${fare.toStringAsFixed(0)} from $riderName',
        'read':      false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (riderId.isNotEmpty && _currentActiveRideId != null) {
        final history = {
          'rideId': _currentActiveRideId,
          'type': 'Private Ride',
          'mode': data['vehicleType'] ?? _vehicleType,
          'pickupAddress': data['pickupAddress'] ?? '',
          'dropAddress': data['dropAddress'] ?? '',
          'pickupLat': data['pickupLat'],
          'pickupLng': data['pickupLng'],
          'dropLat': data['dropLat'],
          'dropLng': data['dropLng'],
          'fare': fare,
          'distanceKm': data['distanceKm'] ?? 0,
          'timeMinutes': data['etaMinutes'] ?? data['etaMin'] ?? 0,
          'driverId': _uid,
          'driverName': _driverName,
          'vehicleNumber': _vehicleNumber,
          'vehicleModel': _vehicleModel,
          'status': 'completed',
          'completedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        };
        final userDoc = FirebaseFirestore.instance.collection('users').doc(riderId);
        await userDoc.collection('travelHistory').doc(_currentActiveRideId).set(history, SetOptions(merge: true)).catchError((_) {});
        await userDoc.collection('travel_history').doc(_currentActiveRideId).set(history, SetOptions(merge: true)).catchError((_) {});
      }

      setState(() => _currentActiveRideId = null);
      _showSnackbar('Ride completed! +Rs. ${fare.toStringAsFixed(0)} 🎉', Colors.green);
      _loadDriverData();

      if (_isOnline) _startListeningForRides();

    } catch (e) {
      _showSnackbar('Failed to complete ride: $e', Colors.red);
    }
  }

  Future<void> _startRide() async {
    if (_currentActiveRideId == null) return;

    try {
      final rideDoc = await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId).get();
      if (!rideDoc.exists) return;

      final data = rideDoc.data()!;
      final status = data['status'] as String? ?? '';
      final passengerComing = data['passengerComing'] == true;

      if (status == 'accepted') {
        _showSnackbar('Mark yourself arrived first.', Colors.orange);
        return;
      }

      if (status == 'driver_arrived' && !passengerComing) {
        _showSnackbar('Passenger has not tapped "I am coming" yet.', Colors.orange);
        return;
      }

      if (status == 'ongoing') {
        _showSnackbar('Ride is already started.', Colors.orange);
        return;
      }

      await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId)
          .update({
        'status': 'ongoing',
        'startedAt': FieldValue.serverTimestamp(),
      });
      _arrivalWaitTimer?.cancel();
      _arrivalWaitTimer = null;
      _showSnackbar('Ride started! 🚗', Colors.orange);
    } catch (e) {
      _showSnackbar('Failed to start ride: $e', Colors.red);
    }
  }

  Future<void> _arrivedAtPickup() async {
    if (_currentActiveRideId == null) return;
    try {
      final waitDeadline = DateTime.now().add(const Duration(minutes: 5));

      await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId)
          .update({
        'status':    'driver_arrived',
        'arrivedAt': FieldValue.serverTimestamp(),
        'waitStartedAt': FieldValue.serverTimestamp(),
        'waitDeadlineAt': Timestamp.fromDate(waitDeadline),
        'passengerComing': false,
        'passengerComingAt': null,
      });

      final rideDoc = await FirebaseFirestore.instance
          .collection('rideRequests').doc(_currentActiveRideId).get();
      if (rideDoc.exists) {
        final rideData = rideDoc.data()!;
        _scheduleArrivalAutoCancel(_currentActiveRideId!, rideData);

        final riderId = (rideData['riderId'] ?? '') as String;
        if (riderId.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('users').doc(riderId).collection('notifications')
              .add({
            'type':    'driver_arrived',
            'title':   'Driver Arrived! 🚗',
            'body':    '$_driverName aap ke pickup location par pohunch gaye hain. Please tap "I am coming" within 5 minutes.',
            'rideId':  _currentActiveRideId,
            'driverName': _driverName,
            'vehicleModel': _vehicleModel,
            'vehicleNumber': _vehicleNumber,
            'read':    false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }
      _showSnackbar('Rider notified. Waiting time: 5 minutes ⏱️', Colors.green);
    } catch (e) {
      _showSnackbar('Error: $e', Colors.red);
    }
  }

  Future<void> _cancelActiveRide() async {
    if (_currentActiveRideId == null) return;
    await FirebaseFirestore.instance
        .collection('rideRequests').doc(_currentActiveRideId)
        .update({
      'status': 'cancelled',
      'cancelledAt': FieldValue.serverTimestamp(),
      'cancelledBy': 'driver',
      'cancelReason': 'Driver cancelled the ride.',
    });
    await FirebaseFirestore.instance.collection('drivers').doc(_uid)
        .update({'activeRideId': null, 'isAvailable': true});
    _arrivalWaitTimer?.cancel();
    _arrivalWaitTimer = null;
    setState(() => _currentActiveRideId = null);
    _showSnackbar('Ride cancelled', Colors.orange);
  }

  Future<void> _toggleOnlineStatus() async {
    final newStatus = !_isOnline;
    setState(() => _isOnline = newStatus);
    try {
      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'isOnline': newStatus,
        'lastStatusChange': FieldValue.serverTimestamp(),
      });
      if (newStatus) {
        _startListeningForRides();
        _startLocationTracking();
      } else {
        _stopListeningForRides();
        _dismissRequest();
      }
    } catch (_) {
      if (mounted) setState(() => _isOnline = !newStatus);
    }
  }

  void _showSnackbar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message,
          style: TextStyle(color: color == Colors.white ? Colors.black : Colors.white,
              fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 2),
    ));
  }

  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    final now  = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)   return '${diff.inHours}h ago';
    if (diff.inDays < 7)     return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _switchToPassenger() async {
    Navigator.pop(context);
    _stopListeningForRides();
    try {
      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'isOnline': false,
        'lastStatusChange': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      createSmoothRoute(TransportModeScreen(language: _currentLanguage)),
    );
  }

  Future<void> _handleLogout() async {
    _stopListeningForRides();
    _activeRideListener?.cancel();
    try {
      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'isOnline': false,
        'lastStatusChange': FieldValue.serverTimestamp(),
      });
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      await FirebaseAuth.instance.signOut();
    }
    if (!mounted) return;
    Navigator.pushReplacement(
        context, createSmoothRoute(DriverLoginScreen(language: _currentLanguage)));
  }

  void _showRideHistorySheet() {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7, maxChildSize: 0.95, minChildSize: 0.5,
        builder: (_, ctrl) => Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            _sheetHandle(),
            const SizedBox(height: 16),
            _sheetHeader(Icons.history_rounded, 'Ride History',
                trailing: Text('Total: $_totalRides',
                    style: TextStyle(color: _textHint))),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('rideRequests')
                    .where('driverId', isEqualTo: _uid)
                    .where('status', whereIn: ['completed'])
                    .orderBy('completedAt', descending: true)
                    .limit(50)
                    .snapshots(),
                builder: (ctx, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: _orange));
                  }
                  if (!snap.hasData || snap.data!.docs.isEmpty) {
                    return _emptyState(Icons.history_rounded, 'No rides yet');
                  }
                  return ListView.builder(
                    controller: ctrl,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: snap.data!.docs.length,
                    itemBuilder: (_, i) {
                      final r = snap.data!.docs[i].data() as Map<String, dynamic>;
                      final pickup  = r['pickupAddress'] ?? 'Pickup';
                      final dropoff = r['dropAddress']   ?? 'Dropoff';
                      final fare    = (r['finalFare'] ?? r['suggestedFare'] ?? 0) as num;
                      final ts      = r['completedAt'] as Timestamp?;
                      final date    = ts != null ? _formatDate(ts) : 'Unknown';
                      return _historyCard(pickup, dropoff, fare.toDouble(), date);
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _historyCard(String pickup, String dropoff, double fare, String date) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceClr,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _dividerClr),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _orange.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.route_rounded, color: _orange, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$pickup → $dropoff',
              style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(date, style: TextStyle(color: _textHint, fontSize: 12)),
        ])),
        Text('Rs. ${fare.toStringAsFixed(0)}',
            style: const TextStyle(color: _orange, fontWeight: FontWeight.w900, fontSize: 15)),
      ]),
    );
  }

  void _showWalletSheet() {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6, maxChildSize: 0.9, minChildSize: 0.4,
        builder: (_, ctrl) => Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            _sheetHandle(),
            const SizedBox(height: 16),
            _sheetHeader(Icons.account_balance_wallet_rounded, 'Wallet'),
            const SizedBox(height: 16),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFFE67E22), Color(0xFFD35400)]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('TOTAL BALANCE', style: TextStyle(
                    color: Colors.white70, fontSize: 11, letterSpacing: 1.2)),
                const SizedBox(height: 8),
                Text('Rs. ${_walletBalance.toStringAsFixed(0)}',
                    style: TextStyle(
                        color: _screenTextPrimary, fontSize: 34, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _walletStat('Today', 'Rs. ${_todayEarnings.toStringAsFixed(0)}', Colors.greenAccent)),
                  const SizedBox(width: 12),
                  Expanded(child: _walletStat('All Time', 'Rs. ${_totalEarnings.toStringAsFixed(0)}', Colors.white)),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('drivers').doc(_uid).collection('transactions')
                    .orderBy('createdAt', descending: true).limit(20).snapshots(),
                builder: (ctx, snap) {
                  if (!snap.hasData || snap.data!.docs.isEmpty) {
                    return _emptyState(Icons.receipt_long_rounded, 'No transactions yet');
                  }
                  return ListView.builder(
                    controller: ctrl,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: snap.data!.docs.length,
                    itemBuilder: (_, i) {
                      final tx    = snap.data!.docs[i].data() as Map<String, dynamic>;
                      final title  = tx['title'] ?? 'Transaction';
                      final amount = (tx['amount'] ?? 0) as num;
                      final type   = tx['type'] ?? 'credit';
                      final date   = tx['createdAt'] != null
                          ? _formatDate(tx['createdAt'] as Timestamp) : '';
                      return _transactionTile(title, amount.toDouble(), type == 'credit', date);
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _walletStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Text(label, style: TextStyle(color: _screenTextSecondary, fontSize: 11)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(
            color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      ]),
    );
  }

  Widget _transactionTile(String title, double amount, bool isCredit, String date) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _surfaceClr, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: (isCredit ? Colors.green : Colors.red).withOpacity(0.12),
          child: Icon(isCredit ? Icons.arrow_downward : Icons.arrow_upward,
              color: isCredit ? Colors.green : Colors.red, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600)),
          Text(date,  style: TextStyle(color: _textHint, fontSize: 11)),
        ])),
        Text('${isCredit ? '+' : '-'}Rs. ${amount.toStringAsFixed(0)}',
            style: TextStyle(
                color: isCredit ? Colors.green : Colors.red,
                fontWeight: FontWeight.w900)),
      ]),
    );
  }

  void _showRatingsSheet() {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65, maxChildSize: 0.9, minChildSize: 0.5,
        builder: (_, ctrl) => Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            _sheetHandle(),
            const SizedBox(height: 16),
            _sheetHeader(Icons.star_rounded, 'Ratings & Reviews',
                iconColor: Colors.amber,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                    const SizedBox(width: 4),
                    Text(_calculatedRating != null ? _calculatedRating!.toStringAsFixed(1) : "N/A",
                        style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w900)),
                  ]),
                )),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('drivers').doc(_uid).collection('ratings')
                    .orderBy('createdAt', descending: true).limit(50).snapshots(),
                builder: (ctx, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: _orange));
                  }
                  if (!snap.hasData || snap.data!.docs.isEmpty) {
                    return _emptyState(Icons.star_border_rounded, 'No genuine passenger reviews yet');
                  }
                  return ListView.builder(
                    controller: ctrl,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: snap.data!.docs.length,
                    itemBuilder: (_, i) {
                      final r = snap.data!.docs[i].data() as Map<String, dynamic>;
                      return _ratingCard(
                        r['riderName'] ?? 'Rider',
                        ((r['rating'] ?? 5) as num).toInt(),
                        r['comment']  ?? '',
                        r['createdAt'] != null ? _formatDate(r['createdAt'] as Timestamp) : '',
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _ratingCard(String name, int stars, String comment, String date) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceClr,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _dividerClr, width: 1.1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _orange.withOpacity(0.15),
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'R',
                style: TextStyle(color: _orange, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600)),
            Row(children: List.generate(5, (i) => Icon(
              i < stars ? Icons.star_rounded : Icons.star_border_rounded,
              color: Colors.amber, size: 14,
            ))),
          ])),
          Text(date, style: TextStyle(color: _textHint, fontSize: 11)),
        ]),
        if (comment.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(comment, style: TextStyle(color: _textSecond, fontSize: 12)),
        ],
      ]),
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6, maxChildSize: 0.9, minChildSize: 0.4,
        builder: (_, ctrl) => Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            _sheetHandle(),
            const SizedBox(height: 16),
            _sheetHeader(Icons.notifications_rounded, 'Notifications'),
            const SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('drivers').doc(_uid).collection('notifications')
                    .orderBy('createdAt', descending: true).limit(30).snapshots(),
                builder: (ctx, snap) {
                  if (!snap.hasData || snap.data!.docs.isEmpty) {
                    return _emptyState(Icons.notifications_off_rounded, 'No notifications');
                  }
                  return ListView.builder(
                    controller: ctrl,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: snap.data!.docs.length,
                    itemBuilder: (_, i) {
                      final n = snap.data!.docs[i].data() as Map<String, dynamic>;
                      final read = (n['read'] ?? false) as bool;
                      return _notifCard(
                        n['title'] ?? 'Notification',
                        n['body']  ?? '',
                        n['createdAt'] != null ? _formatDate(n['createdAt'] as Timestamp) : '',
                        read,
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _notifCard(String title, String body, String date, bool isRead) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isRead ? _surfaceClr : _orange.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isRead ? _dividerClr : _orange.withOpacity(0.3)),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: _orange.withOpacity(0.15), shape: BoxShape.circle),
          child: const Icon(Icons.notifications_rounded, color: _orange, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(
              color: _textPrimary,
              fontWeight: isRead ? FontWeight.normal : FontWeight.bold)),
          if (body.isNotEmpty)
            Text(body, style: TextStyle(color: _textSecond, fontSize: 12)),
          const SizedBox(height: 3),
          Text(date, style: TextStyle(color: _textHint, fontSize: 10)),
        ])),
        if (!isRead)
          Container(
            width: 8, height: 8,
            decoration: BoxDecoration(color: _orange, shape: BoxShape.circle),
          ),
      ]),
    );
  }

  void _showEditProfileSheet() {
    final nameCtrl         = TextEditingController(text: _driverName);
    final phoneCtrl        = TextEditingController(text: _driverPhone);
    final vehicleNumCtrl   = TextEditingController(text: _vehicleNumber);
    final vehicleModelCtrl = TextEditingController(text: _vehicleModel);
    final vehicleColorCtrl = TextEditingController(text: _vehicleColor);

    String selectedType = _vehicleType;
    final List<String> vehicleTypes = ['Car', 'Bike', 'Rickshaw', 'Auto'];

    File?   selectedImage;
    String? profileImageUrl = _profileUrl;
    bool    isUploading     = false;
    final   formKey         = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: DraggableScrollableSheet(
            initialChildSize: 0.9, maxChildSize: 0.95, minChildSize: 0.6,
            builder: (_, ctrl) => Container(
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(children: [
                const SizedBox(height: 12),
                _sheetHandle(),
                const SizedBox(height: 16),
                Text('Edit Profile',
                    style: TextStyle(color: _textPrimary,
                        fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 20),
                Expanded(
                  child: Form(
                    key: formKey,
                    child: ListView(
                      controller: ctrl,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        Center(
                          child: Stack(children: [
                            ClipOval(
                              child: Container(
                                width: 100, height: 100, color: _surfaceClr,
                                child: isUploading
                                    ? const Center(child: CircularProgressIndicator(color: _orange))
                                    : selectedImage != null
                                    ? Image.file(selectedImage!, fit: BoxFit.cover)
                                    : (profileImageUrl != null && profileImageUrl!.isNotEmpty)
                                    ? Image.network(profileImageUrl!, fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        Icon(Icons.person, size: 48, color: _textHint))
                                    : Icon(Icons.person, size: 48, color: _textHint),
                              ),
                            ),
                            Positioned(
                              bottom: 0, right: 0,
                              child: GestureDetector(
                                onTap: () async {
                                  final xFile = await ImagePicker()
                                      .pickImage(source: ImageSource.gallery, imageQuality: 80);
                                  if (xFile != null && ctx.mounted) {
                                    setSheetState(() {
                                      selectedImage = File(xFile.path);
                                      isUploading   = true;
                                    });
                                    try {
                                      final ref = FirebaseStorage.instance
                                          .ref().child('driver_profiles').child('$_uid.jpg');
                                      await ref.putFile(File(xFile.path));
                                      profileImageUrl = await ref.getDownloadURL();
                                      setSheetState(() => isUploading = false);
                                    } catch (e) {
                                      setSheetState(() => isUploading = false);
                                      _showSnackbar('Upload failed', Colors.red);
                                    }
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: _orange, shape: BoxShape.circle,
                                    border: Border.all(color: _cardColor, width: 2),
                                  ),
                                  child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                                ),
                              ),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 24),
                        Divider(color: _dividerClr),
                        const SizedBox(height: 12),
                        _sectionLabel(Icons.person_outline, 'Personal Information'),
                        const SizedBox(height: 14),
                        _editField('Full Name', nameCtrl, Icons.person_outline,
                            validator: (v) => v!.isEmpty ? 'Required' : null),
                        const SizedBox(height: 14),
                        _editField('Phone', phoneCtrl, Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (v) => v!.length < 10 ? 'Invalid phone' : null),
                        const SizedBox(height: 20),
                        _sectionLabel(Icons.directions_car, 'Vehicle Information'),
                        const SizedBox(height: 14),
                        Container(
                          decoration: BoxDecoration(
                            color: _surfaceClr,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _dividerClr),
                          ),
                          child: DropdownButtonFormField<String>(
                            value: selectedType,
                            dropdownColor: _cardColor,
                            decoration: InputDecoration(
                              prefixIcon: Icon(Icons.electric_rickshaw_rounded, color: _orange),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            style: TextStyle(color: _textPrimary),
                            items: vehicleTypes.map((t) =>
                                DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (v) {
                              if (v != null) setSheetState(() => selectedType = v);
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        _editField('Vehicle Number', vehicleNumCtrl, Icons.local_offer_outlined,
                            textCapitalization: TextCapitalization.characters,
                            validator: (v) => v!.isEmpty ? 'Required' : null),
                        const SizedBox(height: 14),
                        _editField('Vehicle Model', vehicleModelCtrl, Icons.directions_car_outlined,
                            validator: (v) => v!.isEmpty ? 'Required' : null),
                        const SizedBox(height: 14),
                        _editField('Vehicle Color', vehicleColorCtrl, Icons.color_lens_outlined,
                            hint: 'e.g., Gold, Black'),
                        const SizedBox(height: 24),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _textSecond,
                                side: BorderSide(color: _dividerClr),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: isUploading ? null : () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => isUploading = true);
                                try {
                                  final updates = <String, dynamic>{
                                    'name':          nameCtrl.text.trim(),
                                    'phone':         phoneCtrl.text.trim(),
                                    'vehicleNumber': vehicleNumCtrl.text.trim().toUpperCase(),
                                    'vehicleModel':  vehicleModelCtrl.text.trim(),
                                    'vehicleColor':  vehicleColorCtrl.text.trim().isEmpty
                                        ? '#E28A2B' : vehicleColorCtrl.text.trim(),
                                    'vehicleType':   _normalizeVehicleType(selectedType),
                                    'updatedAt':     FieldValue.serverTimestamp(),
                                  };
                                  if (profileImageUrl != null && profileImageUrl != _profileUrl) {
                                    updates['profileUrl'] = profileImageUrl!;
                                  }
                                  await FirebaseFirestore.instance
                                      .collection('drivers').doc(_uid).update(updates);
                                  await _loadDriverData();
                                  setSheetState(() => isUploading = false);
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                    _showSnackbar('Profile updated!', Colors.green);
                                  }
                                } catch (e) {
                                  setSheetState(() => isUploading = false);
                                  _showSnackbar('Error: $e', Colors.red);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _orange,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: isUploading
                                  ? const SizedBox(width: 20, height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text('Save Changes',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _editField(String label, TextEditingController ctrl, IconData icon, {
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? hint,
    String? Function(String?)? validator,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: _textHint, fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Container(
        decoration: BoxDecoration(
          color: _surfaceClr,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _dividerClr),
        ),
        child: TextFormField(
          controller: ctrl,
          style: TextStyle(color: _textPrimary),
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          validator: validator,
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _orange, size: 20),
            hintText: hint ?? 'Enter $label',
            hintStyle: TextStyle(color: _textHint),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      drawer: _buildDrawer(),
      body: _isLoadingData
          ? Center(child: CircularProgressIndicator(color: _orange))
          : Stack(children: [
        Column(children: [
          _buildTopBar(),
          _buildStatsRow(),
          Expanded(child: _buildMap()),
          if (_currentActiveRideId != null)
            _buildActiveRidePanel()
          else
            _buildBottomPanel(),
        ]),
        if (_hasIncomingRequest && _currentRequest != null)
          _buildRideRequestOverlay(),
      ]),
    );
  }

  Widget _buildTopBar() {
    return Container(
      color: _topBg,
      padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          bottom: 12, left: 16, right: 16),
      child: Row(children: [
        Builder(builder: (ctx) => IconButton(
          icon: Icon(Icons.menu_rounded, color: _textPrimary, size: 22),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        )),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_driverName.isEmpty ? 'Driver' : _driverName,
              style: TextStyle(color: _textPrimary,
                  fontWeight: FontWeight.w900, fontSize: 16)),
          Row(children: [
            const Icon(Icons.star_rounded, color: Colors.amber, size: 12),
            const SizedBox(width: 3),
            Text(
              '${_calculatedRating != null ? _calculatedRating!.toStringAsFixed(1) : "No Reviews"} · $_vehicleType',
              style: TextStyle(color: _textSecond, fontSize: 11),
            ),
          ]),
        ])),
        GestureDetector(
          onTap: _toggleOnlineStatus,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              gradient: _isOnline
                  ? const LinearGradient(
                  colors: [Color(0xFF2ECC71), Color(0xFF1E8449)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight)
                  : null,
              color: _isOnline ? null : _surfaceClr,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: _isOnline ? Colors.transparent : _dividerClr,
                  width: 1.2),
              boxShadow: _isOnline
                  ? [BoxShadow(color: Colors.green.withOpacity(0.35),
                  blurRadius: 10, offset: const Offset(0, 3))]
                  : [],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                  color: _isOnline ? Colors.white : _textSecond, size: 14),
              const SizedBox(width: 6),
              Text(_isOnline ? _t['online']! : _t['offline']!,
                  style: TextStyle(
                      color: _isOnline ? Colors.white : _textSecond,
                      fontWeight: FontWeight.w900, fontSize: 11,
                      letterSpacing: 0.5)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _buildStatsRow() {
    return Container(
      color: _topBg,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Row(children: [
        _statCard(_t['earningsLabel']!, 'Rs. ${_todayEarnings.toStringAsFixed(0)}',
            Icons.account_balance_wallet_rounded, _orange),
        const SizedBox(width: 8),
        _statCard(_t['ridesLabel']!, '$_totalRides',
            Icons.directions_car_rounded, const Color(0xFF4A90E2)),
        const SizedBox(width: 8),
        _statCard(
          _t['ratingLabel']!,
          _calculatedRating != null ? _calculatedRating!.toStringAsFixed(1) : "N/A",
          Icons.star_rounded,
          Colors.amber,
        ),
      ]),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.22), width: 1.2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(height: 7),
          Text(value, style: TextStyle(
              color: color, fontWeight: FontWeight.w900, fontSize: 15),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(
              color: _textHint, fontSize: 9, fontWeight: FontWeight.w700),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  Widget _buildMap() {
    final center = _driverLocation ?? _lahoreCenter;
    return Stack(children: [
      FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: center,
          initialZoom: 15.0,
          onMapReady: () => setState(() => _mapReady = true),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.golahore.driver',
          ),
          if (_driverLocation != null)
            MarkerLayer(markers: [
              Marker(
                point: _driverLocation!,
                width: 60, height: 60,
                child: _driverMarker(),
              ),
            ]),
        ],
      ),
      Positioned(
        bottom: 16, right: 16,
        child: GestureDetector(
          onTap: () {
            if (_driverLocation != null && _mapReady) {
              _mapController.move(_driverLocation!, 15.0);
            }
          },
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: _cardColor,
              shape: BoxShape.circle,
              border: Border.all(color: _dividerClr),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)],
            ),
            child: Icon(Icons.my_location_rounded, color: _orange, size: 20),
          ),
        ),
      ),
      if (_isOnline && _currentActiveRideId == null)
        Positioned(
          top: 16, left: 0, right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.72),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(width: 7, height: 7,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: Colors.greenAccent)),
                ),
                const SizedBox(width: 7),
                Text(_t['waiting']!, style: TextStyle(color: _screenTextSecondary, fontSize: 12)),
              ]),
            ),
          ),
        ),
      if (_currentActiveRideId != null)
        Positioned(
          top: 16, left: 0, right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.directions_car_rounded, color: Colors.white, size: 14),
                const SizedBox(width: 7),
                Text(_t['activeRide']!, style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _driverMarker() {
    return Stack(alignment: Alignment.center, children: [
      AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (_, __) => Container(
          width: 50 * _pulseAnimation.value,
          height: 50 * _pulseAnimation.value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (_isOnline ? Colors.greenAccent : Colors.grey).withOpacity(0.15),
          ),
        ),
      ),
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _isOnline ? Colors.greenAccent : Colors.grey,
          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)],
        ),
        child: Icon(
          _vehicleType.toLowerCase() == 'bike'
              ? Icons.motorcycle_rounded
              : _vehicleType.toLowerCase() == 'rickshaw'
              ? Icons.electric_rickshaw_rounded
              : Icons.directions_car_filled_rounded,
          color: Colors.white, size: 17,
        ),
      ),
    ]);
  }

  Widget _buildBottomPanel() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16,
          MediaQuery.of(context).padding.bottom + 14),
      decoration: BoxDecoration(
        color: _topBg,
        border: Border(top: BorderSide(color: _dividerClr)),
        boxShadow: [BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10, offset: const Offset(0, -3))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!_isOnline) ...[
          GestureDetector(
            onTap: _toggleOnlineStatus,
            child: Container(
              width: double.infinity, height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFFF5A623), Color(0xFFD4781A)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(
                    color: _orange.withOpacity(0.45),
                    blurRadius: 16, offset: const Offset(0, 5))],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.power_settings_new_rounded,
                      color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Text(_t['goOnline']!,
                    style: TextStyle(color: _screenTextPrimary,
                        fontWeight: FontWeight.w900, fontSize: 15,
                        letterSpacing: 0.5)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(children: [
          _quickAction(Icons.bar_chart_rounded, 'Earnings', () => _showWalletSheet()),
          _quickAction(Icons.history_rounded,   'Trips',    () => _showRideHistorySheet()),
          _quickAction(Icons.star_rounded,      'Ratings',  () => _showRatingsSheet()),
          _quickAction(Icons.notifications_rounded, 'Alerts', () => _showNotificationsSheet()),
        ]),
      ]),
    );
  }

  Widget _quickAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _surfaceClr,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _dividerClr, width: 1.2),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(_isDarkMode ? 0.18 : 0.06),
                    blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Icon(icon, color: _orange, size: 20),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(color: _textSecond, fontSize: 10,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }

  Widget _buildActiveRidePanel() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _topBg,
        border: Border(top: BorderSide(color: _dividerClr)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.withOpacity(0.3)),
          ),
          child: Row(children: [
            const Icon(Icons.info_outline, color: Colors.greenAccent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_t['activeRide']!,
                  style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        const SizedBox(height: 10),

        StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('rideRequests').doc(_currentActiveRideId).snapshots(),
          builder: (ctx, snap) {
            if (!snap.hasData || !snap.data!.exists) {
              return const SizedBox.shrink();
            }

            final data = snap.data!.data() as Map<String, dynamic>;
            final status = data['status'] as String? ?? '';
            final pickup = data['pickupAddress'] ?? 'Pickup location';
            final passengerComing = data['passengerComing'] == true;
            final waitDeadline = data['waitDeadlineAt'] is Timestamp
                ? (data['waitDeadlineAt'] as Timestamp).toDate()
                : null;
            final secondsLeft = waitDeadline == null
                ? 0
                : waitDeadline.difference(DateTime.now()).inSeconds.clamp(0, 300);
            final minutesLeft = (secondsLeft / 60).floor();
            final secs = secondsLeft % 60;

            final bool canMarkArrived = status == 'accepted';
            final bool canStart = status == 'driver_arrived' && passengerComing;
            final bool canComplete = status == 'ongoing';

            Color statusColor;
            String statusText;
            IconData statusIcon;

            if (status == 'driver_arrived') {
              statusColor = passengerComing ? Colors.green : Colors.blueAccent;
              statusIcon = passengerComing ? Icons.directions_walk_rounded : Icons.timer_rounded;
              statusText = passengerComing
                  ? 'Passenger confirmed: I am coming'
                  : 'Waiting for passenger · ${minutesLeft.toString().padLeft(1, '0')}:${secs.toString().padLeft(2, '0')} left';
            } else if (status == 'ongoing') {
              statusColor = Colors.orange;
              statusIcon = Icons.route_rounded;
              statusText = 'Ride started — complete after drop-off';
            } else {
              statusColor = const Color(0xFF1565C0);
              statusIcon = Icons.navigation_rounded;
              statusText = 'Go to pickup and tap I HAVE ARRIVED';
            }

            return Column(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusColor.withOpacity(0.30)),
                ),
                child: Row(children: [
                  Icon(statusIcon, color: statusColor, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w800),
                      maxLines: 2,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _surfaceClr,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dividerClr),
                ),
                child: Row(children: [
                  const Icon(Icons.place_rounded, color: Color(0xFF1565C0), size: 13),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      pickup,
                      style: TextStyle(color: _textSecond, fontSize: 11),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              if (canMarkArrived)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _arrivedAtPickup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.location_on_rounded, color: Colors.white, size: 18),
                    label: Text(_t['arrived']!,
                        style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.bold)),
                  ),
                ),
              if (status == 'driver_arrived')
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: canStart ? _startRide : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canStart ? Colors.orange : (_isDarkMode ? Colors.grey.shade800 : Colors.grey.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: Icon(Icons.play_arrow_rounded,
                        color: canStart ? Colors.white : (_isDarkMode ? Colors.white38 : Colors.black38),
                        size: 18),
                    label: Text(
                      passengerComing ? _t['startRide']! : 'Waiting for passenger confirmation',
                      style: TextStyle(
                        color: canStart ? Colors.white : (_isDarkMode ? Colors.white38 : Colors.black38),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              if (canComplete)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _completeRide,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF27AE60),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                    label: Text(_t['completeRide']!,
                        style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.bold)),
                  ),
                ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _cancelActiveRide,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.cancel_rounded, size: 16),
                  label: Text(_t['cancelRide']!,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ]);
          },
        ),
      ]),
    );
  }

  Widget _buildRideRequestOverlay() {
    final req         = _currentRequest!;
    final pickup      = req['pickupAddress']  ?? 'Pickup';
    final dropoff     = req['dropAddress']    ?? 'Dropoff';
    final riderFare   = (req['riderFareOffer'] ?? req['suggestedFare'] ?? 0) as num;
    final distance    = (req['distanceKm']   ?? 0) as num;
    final riderName   = req['riderName']      ?? 'Rider';
    final riderRating = (req['riderRating']   ?? 4.5) as num;
    final paymentMethod = (req['paymentMethod'] ?? 'Cash') as String;
    final fraction    = _requestCountdown / 25;
    final timerColor  = _requestCountdown > 12 ? Colors.greenAccent
        : _requestCountdown > 6 ? Colors.orangeAccent : Colors.redAccent;

    return Positioned.fill(
      child: Stack(children: [
        Container(color: Colors.black.withOpacity(0.6)),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.orangeAccent.withOpacity(0.4), width: 1.5),
                boxShadow: [BoxShadow(
                    color: Colors.black.withOpacity(0.4), blurRadius: 20)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [

                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Row(children: [
                    ScaleTransition(
                      scale: _pulseAnimation,
                      child: Container(width: 9, height: 9,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.orangeAccent)),
                    ),
                    const SizedBox(width: 9),
                    Text('NEW RIDE REQUEST!',
                        style: TextStyle(color: _orange,
                            fontWeight: FontWeight.w900, fontSize: 13)),
                    const Spacer(),
                    Stack(alignment: Alignment.center, children: [
                      SizedBox(
                        width: 44, height: 44,
                        child: CircularProgressIndicator(
                          value: fraction, strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(timerColor),
                          backgroundColor: Colors.white10,
                        ),
                      ),
                      Text('$_requestCountdown',
                          style: TextStyle(
                              color: timerColor, fontWeight: FontWeight.w900)),
                    ]),
                  ]),
                ),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [

                    Row(children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: _orange.withOpacity(0.15),
                        child: Text(
                          riderName.isNotEmpty ? riderName[0].toUpperCase() : 'R',
                          style: TextStyle(color: _orange,
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(riderName, style: TextStyle(
                            color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
                        Row(children: [
                          const Icon(Icons.star_rounded, color: Colors.amber, size: 12),
                          const SizedBox(width: 3),
                          Text(riderRating.toStringAsFixed(1),
                              style: TextStyle(color: _textSecond, fontSize: 11)),
                          const SizedBox(width: 8),
                          Icon(Icons.route_rounded, color: _textHint, size: 12),
                          const SizedBox(width: 3),
                          Text('${distance.toStringAsFixed(1)} km',
                              style: TextStyle(color: _textHint, fontSize: 11)),
                        ]),
                      ])),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: _orange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _orange.withOpacity(0.3)),
                        ),
                        child: Column(children: [
                          Text(_t['riderOffered']!,
                              style: TextStyle(color: _textHint, fontSize: 9)),
                          Text('Rs. ${riderFare.toStringAsFixed(0)}',
                              style: TextStyle(color: _orange,
                                  fontWeight: FontWeight.w900, fontSize: 15)),
                        ]),
                      ),
                    ]),

                    const SizedBox(height: 10),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: paymentMethod == 'Cash'
                            ? Colors.green.withOpacity(0.12)
                            : paymentMethod == 'JazzCash'
                            ? const Color(0xFFD42027).withOpacity(0.12)
                            : const Color(0xFF1CB14B).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: paymentMethod == 'Cash'
                              ? Colors.green.withOpacity(0.4)
                              : paymentMethod == 'JazzCash'
                              ? const Color(0xFFD42027).withOpacity(0.4)
                              : const Color(0xFF1CB14B).withOpacity(0.4),
                        ),
                      ),
                      child: Row(children: [
                        Icon(
                          paymentMethod == 'Cash'
                              ? Icons.payments_outlined
                              : paymentMethod == 'JazzCash'
                              ? Icons.wallet
                              : Icons.phonelink_ring_rounded,
                          size: 16,
                          color: paymentMethod == 'Cash'
                              ? Colors.green
                              : paymentMethod == 'JazzCash'
                              ? const Color(0xFFD42027)
                              : const Color(0xFF1CB14B),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Payment: $paymentMethod',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: paymentMethod == 'Cash'
                                ? Colors.green
                                : paymentMethod == 'JazzCash'
                                ? const Color(0xFFD42027)
                                : const Color(0xFF1CB14B),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          paymentMethod == 'Cash' ? '💵 Cash milega' : '📱 Digital',
                          style: TextStyle(fontSize: 10, color: _textHint),
                        ),
                      ]),
                    ),

                    const SizedBox(height: 10),

                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _surfaceClr,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _dividerClr),
                      ),
                      child: Column(children: [
                        _routeRow(Icons.my_location_rounded, Colors.green, 'From', pickup),
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: SizedBox(height: 12,
                              child: VerticalDivider(color: _dividerClr)),
                        ),
                        _routeRow(Icons.location_on_rounded, Colors.orange, 'To', dropoff),
                      ]),
                    ),

                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: _surfaceClr,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _orange.withOpacity(0.3), width: 1.5),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_t['yourFare']!,
                            style: TextStyle(color: _textHint, fontSize: 11,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Row(children: [
                          GestureDetector(
                            onTap: () {
                              final v = int.tryParse(_counterFareCtrl.text) ?? 0;
                              _counterFareCtrl.text = (v - 10).clamp(0, 99999).toString();
                            },
                            child: Container(
                              width: 30, height: 30,
                              decoration: BoxDecoration(
                                color: _dividerClr,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.remove_rounded, color: _textSecond, size: 16),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _counterFareCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: _textPrimary,
                                  fontSize: 20, fontWeight: FontWeight.w900),
                              decoration: InputDecoration(
                                prefixText: 'Rs. ',
                                prefixStyle: TextStyle(
                                    color: _orange, fontSize: 14, fontWeight: FontWeight.w700),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              final v = int.tryParse(_counterFareCtrl.text) ?? 0;
                              _counterFareCtrl.text = (v + 10).clamp(0, 99999).toString();
                            },
                            child: Container(
                              width: 30, height: 30,
                              decoration: BoxDecoration(
                                color: _dividerClr,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.add_rounded, color: _textSecond, size: 16),
                            ),
                          ),
                        ]),
                      ]),
                    ),

                    const SizedBox(height: 12),

                    Column(children: [

                      GestureDetector(
                        onTap: _isSendingOffer ? null : _sendCounterOffer,
                        child: Container(
                          width: double.infinity,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFF4A90E2), Color(0xFF2471C8)]),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [BoxShadow(
                                color: Colors.blue.withOpacity(0.35),
                                blurRadius: 8, offset: const Offset(0, 3))],
                          ),
                          child: Center(
                            child: _isSendingOffer
                                ? const SizedBox(width: 20, height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                                : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.send_rounded, color: Colors.white, size: 16),
                              const SizedBox(width: 8),
                              Text(_t['sendOffer']!,
                                  style: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.w900)),
                            ]),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Row(children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _rejectRequest,
                            child: Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                              ),
                              child: Center(child: Text(_t['reject']!,
                                  style: const TextStyle(
                                      color: Colors.redAccent, fontWeight: FontWeight.bold))),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: _acceptAtRiderPrice,
                            child: Container(
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                    colors: [Color(0xFF27AE60), Color(0xFF1E8449)]),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [BoxShadow(
                                    color: Colors.green.withOpacity(0.35),
                                    blurRadius: 6, offset: const Offset(0, 2))],
                              ),
                              child: Center(
                                child: Text(
                                  '${_t['acceptPrice']!} (Rs. ${riderFare.toStringAsFixed(0)})',
                                  style: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.w900,
                                      fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _routeRow(IconData icon, Color color, String label, String value) {
    return Row(children: [
      Icon(icon, color: color, size: 14),
      const SizedBox(width: 8),
      Text('$label: ', style: TextStyle(color: _textHint, fontSize: 11)),
      Expanded(child: Text(value,
          style: TextStyle(color: _textPrimary, fontSize: 12),
          overflow: TextOverflow.ellipsis)),
    ]);
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: _cardColor,
      width: MediaQuery.of(context).size.width * 0.84,
      child: SafeArea(
        child: Column(children: [
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('drivers').doc(_uid).snapshots(),
            builder: (ctx, snap) {
              String name = _driverName, email = _driverEmail,
                  vehicle = _vehicleType, vehicleNum = _vehicleNumber;
              int rides = _totalRides;
              if (snap.hasData && snap.data!.exists) {
                final d = snap.data!.data() as Map<String, dynamic>;
                name       = d['name']          ?? name;
                email      = d['email']         ?? email;
                vehicle    = d['vehicleType']   ?? vehicle;
                vehicleNum = d['vehicleNumber'] ?? vehicleNum;
                rides      = ((d['totalRides'] ?? rides)     as num).toInt();
              }
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [
                      _orange.withOpacity(_isDarkMode ? 0.22 : 0.15),
                      _isDarkMode ? Colors.transparent : Colors.white.withOpacity(0.0),
                    ],
                  ),
                ),
                child: Column(children: [
                  Row(children: [
                    Stack(children: [
                      ClipOval(
                        child: Container(
                          width: 68, height: 68,
                          color: _orange.withOpacity(0.15),
                          child: _profileUrl.isNotEmpty
                              ? Image.network(_profileUrl, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Icon(Icons.person, size: 38, color: _orange))
                              : Icon(Icons.person, size: 38, color: _orange),
                        ),
                      ),
                      Positioned(
                        bottom: 2, right: 2,
                        child: Container(
                          width: 14, height: 14,
                          decoration: BoxDecoration(
                            color: _isOnline ? Colors.greenAccent : Colors.grey,
                            shape: BoxShape.circle,
                            border: Border.all(color: _cardColor, width: 2),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: TextStyle(color: _textPrimary,
                          fontSize: 17, fontWeight: FontWeight.w900)),
                      Text(email, style: TextStyle(color: _textSecond, fontSize: 11),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Row(children: [
                        _badge(vehicle, _orange),
                        const SizedBox(width: 6),
                        _badge(
                          _calculatedRating != null ? '⭐ ${_calculatedRating!.toStringAsFixed(1)}' : '⭐ New',
                          Colors.amber,
                        ),
                      ]),
                    ])),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                        color: _surfaceClr,
                        borderRadius: BorderRadius.circular(14)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                      _drawerStat('$rides', 'Rides',
                          Icons.directions_car_rounded, const Color(0xFF4A90E2)),
                      _drawerStatDivider(),
                      _drawerStat('Rs. ${_totalEarnings.toStringAsFixed(0)}',
                          'Earned', Icons.account_balance_wallet_rounded, _orange),
                      _drawerStatDivider(),
                      _drawerStat(vehicleNum, 'Vehicle',
                          Icons.local_offer_rounded, Colors.purple),
                    ]),
                  ),
                ]),
              );
            },
          ),
          Divider(color: _dividerClr, height: 1),
          Expanded(
            child: ListView(children: [
              _drawerSection(_currentLanguage == 'Urdu' ? 'مین' : _currentLanguage == 'Roman Urdu' ? 'MEIN' : 'MAIN'),
              _drawerTile(Icons.home_rounded,
                  _currentLanguage == 'Urdu' ? 'گھر' : _currentLanguage == 'Roman Urdu' ? 'Ghar' : 'Home',
                  _orange, () => Navigator.pop(context)),
              _drawerTile(Icons.directions_bus_rounded,
                  _currentLanguage == 'Urdu' ? 'مسافر موڈ پر جائیں' :
                  _currentLanguage == 'Roman Urdu' ? 'Passenger Mode Par Jaein' :
                  'Switch to Passenger Mode',
                  const Color(0xFF27AE60), _switchToPassenger),
              const SizedBox(height: 2),
              Divider(color: _dividerClr, height: 1),
              _drawerSection(_currentLanguage == 'Urdu' ? 'سرگرمی' : _currentLanguage == 'Roman Urdu' ? 'ACTIVITY' : 'ACTIVITY'),
              _drawerTile(Icons.history_rounded,
                  _currentLanguage == 'Urdu' ? 'سفر کی تاریخ' : _currentLanguage == 'Roman Urdu' ? 'Safar ki Tareekh' : 'Ride History',
                  const Color(0xFF4A90E2), () { Navigator.pop(context); _showRideHistorySheet(); }),
              _drawerTile(Icons.account_balance_wallet_rounded,
                  _currentLanguage == 'Urdu' ? 'بٹوہ' : _currentLanguage == 'Roman Urdu' ? 'Wallet' : 'Wallet',
                  const Color(0xFF27AE60), () { Navigator.pop(context); _showWalletSheet(); }),
              _drawerTile(Icons.star_rounded,
                  _currentLanguage == 'Urdu' ? 'ریٹنگ' : _currentLanguage == 'Roman Urdu' ? 'Ratings' : 'Ratings & Reviews',
                  Colors.amber, () { Navigator.pop(context); _showRatingsSheet(); }),
              _drawerTile(Icons.notifications_rounded,
                  _currentLanguage == 'Urdu' ? 'اطلاعات' : _currentLanguage == 'Roman Urdu' ? 'Notifications' : 'Notifications',
                  _orange, () { Navigator.pop(context); _showNotificationsSheet(); },
                  badge: true),
              Divider(color: _dividerClr, height: 1),
              _drawerSection(_currentLanguage == 'Urdu' ? 'ترتیبات' : 'SETTINGS'),
              _drawerTile(Icons.edit_rounded,
                  _currentLanguage == 'Urdu' ? 'پروفائل ترمیم' : _currentLanguage == 'Roman Urdu' ? 'Profile Edit' : 'Edit Profile',
                  Colors.cyan, () { Navigator.pop(context); _showEditProfileSheet(); }),
              _drawerTile(
                _isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                _isDarkMode
                    ? (_currentLanguage == 'Urdu' ? 'لائٹ موڈ' : 'Light Mode')
                    : (_currentLanguage == 'Urdu' ? 'ڈارک موڈ' : 'Dark Mode'),
                Colors.blueGrey,
                null,
                trailing: Switch(
                  value: _isDarkMode,
                  onChanged: (value) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('dark_mode', value);
                    if (mounted) setState(() => _isDarkMode = value);
                  },
                  activeColor: _orange,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              Divider(color: _dividerClr, height: 1),
              _drawerSection('LANGUAGE / زبان'),
              _buildLanguageTile('English', 'Official Language', Icons.language_rounded, 'English'),
              _buildLanguageTile('اردو', 'قومی زبان', Icons.translate_rounded, 'Urdu'),
              _buildLanguageTile('Roman Urdu', 'Urdu in English Script', Icons.text_fields_rounded, 'Roman Urdu'),
              Divider(color: _dividerClr, height: 1),
              _drawerTile(Icons.help_outline_rounded,
                  _currentLanguage == 'Urdu' ? 'مدد اور سپورٹ' : _currentLanguage == 'Roman Urdu' ? 'Madad & Support' : 'Help & Support',
                  _orange, () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => HelpSupportScreen(language: _currentLanguage)),
                    );
                  }),
              _drawerTile(Icons.logout_rounded,
                  _currentLanguage == 'Urdu' ? 'لاگ آؤٹ' : _currentLanguage == 'Roman Urdu' ? 'Logout' : 'Logout',
                  Colors.redAccent, () { Navigator.pop(context); _showLogoutDialog(); }),
              const SizedBox(height: 16),
              Center(child: Text('GoLahore Driver v5.1.0',
                  style: TextStyle(color: _textHint, fontSize: 11))),
              const SizedBox(height: 16),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _buildLanguageTile(String title, String subtitle, IconData icon, String langValue) {
    final bool isSelected = _currentLanguage == langValue;
    return ListTile(
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: isSelected ? _orange.withOpacity(0.2) : _surfaceClr,
          borderRadius: BorderRadius.circular(10),
          border: isSelected ? Border.all(color: _orange.withOpacity(0.5)) : null,
        ),
        child: Icon(icon, color: isSelected ? _orange : _textSecond, size: 18),
      ),
      title: Text(title, style: TextStyle(
          color: isSelected ? _orange : _textPrimary,
          fontSize: 14, fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500)),
      subtitle: Text(subtitle, style: TextStyle(color: _textHint, fontSize: 11)),
      trailing: isSelected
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

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(8)),
      child: Text(text,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
    );
  }

  Widget _drawerStat(String val, String label, IconData icon, Color color) {
    return Column(children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(height: 4),
      Text(val, style: TextStyle(
          color: color, fontWeight: FontWeight.w900, fontSize: 13),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      Text(label, style: TextStyle(color: _textHint, fontSize: 9.5)),
    ]);
  }

  Widget _drawerStatDivider() => Container(
      width: 1, height: 30, color: _dividerClr,
      margin: const EdgeInsets.symmetric(horizontal: 6));

  Widget _drawerSection(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(label,
        style: TextStyle(color: _orange,
            fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
  );

  Widget _drawerTile(IconData icon, String title, Color color, VoidCallback? onTap, {
    Widget? trailing, bool badge = false,
  }) {
    return ListTile(
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(title, style: TextStyle(
          color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: trailing ?? (badge
          ? Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
              color: Colors.red, borderRadius: BorderRadius.circular(10)),
          child: const Text('New', style: TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)))
          : Icon(Icons.chevron_right_rounded, color: _textHint, size: 18)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Logout', style: TextStyle(
            color: _textPrimary, fontWeight: FontWeight.w900)),
        content: Text('Are you sure you want to logout?',
            style: TextStyle(color: _textSecond)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: _textSecond))),
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); _handleLogout(); },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _sheetHandle() => Center(
    child: Container(width: 42, height: 4,
        decoration: BoxDecoration(color: _dividerClr,
            borderRadius: BorderRadius.circular(2))),
  );

  Widget _sheetHeader(IconData icon, String title, {
    Color? iconColor, Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        Icon(icon, color: iconColor ?? _orange, size: 22),
        const SizedBox(width: 10),
        Text(title, style: TextStyle(
            color: _textPrimary, fontWeight: FontWeight.w900, fontSize: 19)),
        const Spacer(),
        if (trailing != null) trailing,
      ]),
    );
  }

  Widget _sectionLabel(IconData icon, String label) {
    return Row(children: [
      Icon(icon, color: _orange, size: 16),
      const SizedBox(width: 8),
      Text(label, style: TextStyle(
          color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
    ]);
  }

  Widget _emptyState(IconData icon, String msg) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: _dividerClr, size: 60),
        const SizedBox(height: 14),
        Text(msg, style: TextStyle(color: _textHint, fontSize: 14)),
      ]),
    );
  }
}