// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — map_screen.dart (100% REAL)
//  Interactive map using OpenStreetMap + Firestore default location
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GoLahoreMapScreen extends StatefulWidget {
  final String language;
  final String sourceName;
  final String destName;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;

  const GoLahoreMapScreen({
    super.key,
    this.language = 'English',
    this.sourceName = '',
    this.destName = '',
    this.sourceLat,
    this.sourceLng,
    this.destLat,
    this.destLng,
  });

  @override
  State<GoLahoreMapScreen> createState() => _GoLahoreMapScreenState();
}

class _GoLahoreMapScreenState extends State<GoLahoreMapScreen> {
  static const Color _bg = Color(0xFF0D0D0D);
  static const Color _card = Color(0xFF1A1A1A);
  static const Color _orange = Color(0xFFE28A2B);

  late LatLng _defaultCenter; // loaded from Firestore
  final MapController _mapController = MapController();
  double _currentZoom = 13.0;
  List<LatLng> _routePoints = [];
  bool _loadingRoute = false;
  LatLng? _userLocation;

  String _t(String ur, String ro, String en) {
    final lang = widget.language.trim().toLowerCase();
    if (lang == 'urdu') return ur;
    if (lang == 'roman urdu') return ro;
    return en;
  }

  LatLng? get _sourceLatLng => (widget.sourceLat != null && widget.sourceLng != null)
      ? LatLng(widget.sourceLat!, widget.sourceLng!)
      : null;
  LatLng? get _destLatLng => (widget.destLat != null && widget.destLng != null)
      ? LatLng(widget.destLat!, widget.destLng!)
      : null;

  LatLng get _initialCenter {
    if (_sourceLatLng != null && _destLatLng != null) {
      return LatLng(
        (_sourceLatLng!.latitude + _destLatLng!.latitude) / 2,
        (_sourceLatLng!.longitude + _destLatLng!.longitude) / 2,
      );
    }
    if (_sourceLatLng != null) return _sourceLatLng!;
    if (_destLatLng != null) return _destLatLng!;
    return _defaultCenter;
  }

  @override
  void initState() {
    super.initState();
    _loadDefaultCenter();
    _fetchUserLocation();
    if (_sourceLatLng != null && _destLatLng != null) {
      _fetchOsrmRoute();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Load default map center from Firestore + cache
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _loadDefaultCenter() async {
    const fallback = LatLng(31.5204, 74.3587);
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedLat = prefs.getDouble('default_center_lat');
      final cachedLng = prefs.getDouble('default_center_lng');
      if (cachedLat != null && cachedLng != null) {
        setState(() => _defaultCenter = LatLng(cachedLat, cachedLng));
        return;
      }

      final doc = await FirebaseFirestore.instance
          .collection('appSettings')
          .doc('mapConfig')
          .get();
      if (doc.exists) {
        final lat = (doc.data()?['defaultLat'] as num?)?.toDouble() ?? fallback.latitude;
        final lng = (doc.data()?['defaultLng'] as num?)?.toDouble() ?? fallback.longitude;
        final center = LatLng(lat, lng);
        await prefs.setDouble('default_center_lat', lat);
        await prefs.setDouble('default_center_lng', lng);
        if (mounted) setState(() => _defaultCenter = center);
      } else {
        if (mounted) setState(() => _defaultCenter = fallback);
      }
    } catch (_) {
      if (mounted) setState(() => _defaultCenter = fallback);
    }
  }

  Future<void> _fetchUserLocation() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      ).timeout(const Duration(seconds: 8));
      if (mounted) setState(() => _userLocation = LatLng(pos.latitude, pos.longitude));
    } catch (_) {}
  }

  Future<void> _fetchOsrmRoute() async {
    if (_sourceLatLng == null || _destLatLng == null) return;
    setState(() => _loadingRoute = true);
    try {
      final src = '${_sourceLatLng!.longitude},${_sourceLatLng!.latitude}';
      final dst = '${_destLatLng!.longitude},${_destLatLng!.latitude}';
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/$src;$dst'
            '?overview=full&geometries=geojson',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List;
        final points = coords
            .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList();
        if (mounted) setState(() {
          _routePoints = points;
          _loadingRoute = false;
        });
      } else {
        if (mounted) setState(() {
          _routePoints = [_sourceLatLng!, _destLatLng!];
          _loadingRoute = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() {
        _routePoints = [_sourceLatLng!, _destLatLng!];
        _loadingRoute = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _card,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _t('لاہور کا نقشہ', 'Lahore ka Naqsha', 'Lahore Map'),
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            if (widget.sourceName.isNotEmpty && widget.destName.isNotEmpty)
              Text(
                '${widget.sourceName} → ${widget.destName}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white70),
            onPressed: () {
              setState(() => _currentZoom = (_currentZoom + 1).clamp(5, 18));
              _mapController.move(_mapController.camera.center, _currentZoom);
            },
          ),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: Colors.white70),
            onPressed: () {
              setState(() => _currentZoom = (_currentZoom - 1).clamp(5, 18));
              _mapController.move(_mapController.camera.center, _currentZoom);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: _currentZoom,
              minZoom: 5,
              maxZoom: 18,
              onMapEvent: (event) {
                if (event is MapEventMove) {
                  setState(() => _currentZoom = event.camera.zoom);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.golahore.app',
              ),
              MarkerLayer(
                markers: [
                  if (_sourceLatLng != null)
                    Marker(
                      point: _sourceLatLng!,
                      width: 60,
                      height: 70,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF27AE60),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.sourceName.length > 10
                                  ? '${widget.sourceName.substring(0, 10)}…'
                                  : widget.sourceName,
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Icon(Icons.location_on, color: Color(0xFF27AE60), size: 28),
                        ],
                      ),
                    ),
                  if (_destLatLng != null)
                    Marker(
                      point: _destLatLng!,
                      width: 60,
                      height: 70,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: _orange,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.destName.length > 10
                                  ? '${widget.destName.substring(0, 10)}…'
                                  : widget.destName,
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const Icon(Icons.location_on, color: Color(0xFFE28A2B), size: 28),
                        ],
                      ),
                    ),
                  if (_userLocation != null)
                    Marker(
                      point: _userLocation!,
                      width: 50,
                      height: 50,
                      child: Stack(alignment: Alignment.center, children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blueAccent.withOpacity(0.2),
                            border: Border.all(color: Colors.blueAccent.withOpacity(0.4), width: 1.5),
                          ),
                        ),
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blueAccent,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [BoxShadow(color: Colors.blueAccent.withOpacity(0.5), blurRadius: 6)],
                          ),
                        ),
                      ]),
                    ),
                ],
              ),
              if (_routePoints.isNotEmpty)
                PolylineLayer(polylines: [
                  Polyline(points: _routePoints, color: _orange, strokeWidth: 3.5),
                ]),
              const RichAttributionWidget(
                attributions: [TextSourceAttribution('OpenStreetMap contributors')],
              ),
            ],
          ),
          if (_loadingRoute)
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5)),
                    const SizedBox(width: 8),
                    Text(
                      _t('راستہ بن رہا ہے...', 'Rasta ban raha hai...', 'Building route...'),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ]),
                ),
              ),
            ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _card.withOpacity(0.95),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline_rounded, color: Colors.white38, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.sourceName.isNotEmpty && widget.destName.isNotEmpty
                        ? '${widget.sourceName} → ${widget.destName}'
                        : _t(
                      'لاہور کا مکمل ٹرانسپورٹ نیٹ ورک',
                      'Lahore ka poora transport network',
                      'Lahore transport network map',
                    ),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _orange.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _orange.withOpacity(0.3)),
                  ),
                  child: Text(
                    'z${_currentZoom.toInt()}',
                    style: const TextStyle(color: _orange, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            ),
          ),
          Positioned(
            bottom: 90,
            right: 16,
            child: GestureDetector(
              onTap: () {
                final target = _userLocation ?? _initialCenter;
                _mapController.move(target, 15.0);
                if (_userLocation == null) _fetchUserLocation();
              },
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _userLocation != null ? Colors.blueAccent : _card,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8)],
                ),
                child: Icon(
                  Icons.my_location_rounded,
                  color: _userLocation != null ? Colors.white : Colors.white70,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}