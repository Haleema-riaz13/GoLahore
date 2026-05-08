// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — public_transport_routes_screen.dart
//  Real SQLite + Dijkstra routing — NO Firebase dependency
//  Place in: lib/screens/public_transport_routes_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../services/routing_engine.dart';
import 'our_trip_screen.dart';

class PublicTransportRoutesScreen extends StatefulWidget {
  final String language;
  final String source;
  final String destination;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;

  const PublicTransportRoutesScreen({
    super.key,
    this.language    = 'English',
    required this.source,
    required this.destination,
    this.sourceLat,
    this.sourceLng,
    this.destLat,
    this.destLng,
  });

  @override
  State<PublicTransportRoutesScreen> createState() =>
      _PublicTransportRoutesScreenState();
}

class _PublicTransportRoutesScreenState
    extends State<PublicTransportRoutesScreen>
    with SingleTickerProviderStateMixin {

  bool   _isLoading  = true;
  String _loadingMsg = 'Finding best routes...';
  List<RouteResult> _routes = [];
  String? _errorMsg;
  late AnimationController _animCtrl;

  // ── Colors ────────────────────────────────────────────────────────
  static const Color _bg      = Color(0xFF0D0D0D);
  static const Color _card    = Color(0xFF161616);
  static const Color _border  = Color(0xFF2A2A2A);
  static const Color _orange  = Color(0xFFE28A2B);
  static const Color _grey    = Color(0xFF888888);

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _loadRoutes();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  // ── Load routes from SQLite via RoutingEngine ─────────────────────
  Future<void> _loadRoutes() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _errorMsg = null; });

    try {
      setState(() => _loadingMsg = _t('calculating'));
      final routes = await RoutingEngine.findRoutes(
        sourceName: widget.source,
        destName:   widget.destination,
        sourceLat:  widget.sourceLat,
        sourceLon:  widget.sourceLng,
        destLat:    widget.destLat,
        destLon:    widget.destLng,
      );
      if (!mounted) return;
      setState(() {
        _routes    = routes;
        _isLoading = false;
      });
      _animCtrl.forward();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMsg  = 'Could not load routes: $e';
      });
    }
  }

  // ── Localization ──────────────────────────────────────────────────
  String _t(String key) {
    const Map<String, Map<String, String>> s = {
      'calculating': {
        'English':    'Calculating routes from database...',
        'Urdu':       'ڈیٹابیس سے راستے حساب ہو رہے ہیں...',
        'Roman Urdu': 'Database se routes calculate ho rahe hain...',
      },
      'publicRoutes': {
        'English':    'Public Routes',
        'Urdu':       'عوامی راستے',
        'Roman Urdu': 'Public Routes',
      },
      'offline': {
        'English':    '📴 Offline Mode',
        'Urdu':       '📴 آف لائن',
        'Roman Urdu': '📴 Offline',
      },
      'startTrip': {
        'English':    'START TRIP',
        'Urdu':       'سفر شروع کریں',
        'Roman Urdu': 'Safar Shuru Karein',
      },
      'fare':  {'English': 'Fare',    'Urdu': 'کرایہ',   'Roman Urdu': 'Kiraya'},
      'time':  {'English': 'Time',    'Urdu': 'وقت',     'Roman Urdu': 'Waqt'},
      'steps': {'English': 'Steps',   'Urdu': 'مراحل',   'Roman Urdu': 'Steps'},
      'free':  {'English': 'FREE',    'Urdu': 'مفت',     'Roman Urdu': 'Free'},
      'walk':  {'English': 'Walk',    'Urdu': 'پیدل',    'Roman Urdu': 'Paidal'},
      'retry': {'English': 'Try Again','Urdu': 'دوبارہ', 'Roman Urdu': 'Dobara'},
      'stops': {'English': 'stops',   'Urdu': 'اسٹاپ',  'Roman Urdu': 'stops'},
    };
    return s[key]?[widget.language] ?? s[key]?['English'] ?? key;
  }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(children: [
        Positioned.fill(child: Opacity(
          opacity: 0.05,
          child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
        )),
        SafeArea(child: Column(children: [
          _buildHeader(),
          Expanded(child: _isLoading
              ? _buildLoading()
              : _errorMsg != null
              ? _buildError()
              : _buildList()),
        ])),
      ]),
    );
  }

  // ── Header ────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF161616),
        border: Border(bottom: BorderSide(color: Color(0xFF2A2A2A))),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // Back button
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                  color: const Color(0xFF252525),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border)),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: Colors.white, size: 16),
            ),
          ),
          const SizedBox(width: 12),
          // Route info
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_t('publicRoutes'),
                style: const TextStyle(color: _grey, fontSize: 11)),
            const SizedBox(height: 3),
            Row(children: [
              Flexible(child: Text(widget.source,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Color(0xFF4CAF50),
                      fontSize: 13, fontWeight: FontWeight.w700))),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward,
                    color: Color(0xFF555555), size: 14),
              ),
              Flexible(child: Text(widget.destination,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: _orange,
                      fontSize: 13, fontWeight: FontWeight.w700))),
            ]),
          ])),
          // Offline badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
                color: const Color(0xFF1A2A1A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: const Color(0xFF27AE60).withOpacity(0.4))),
            child: const Text('📴 Offline',
                style: TextStyle(color: Color(0xFF27AE60),
                    fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ]),
        const SizedBox(height: 12),
        // Mode chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _chip(Icons.directions_bus_rounded,  'Metro Bus',   const Color(0xFF27AE60)),
            _chip(Icons.train_rounded,           'Orange Line', const Color(0xFFE67E22)),
            _chip(Icons.electric_rickshaw,       'Qingqi',      const Color(0xFFF39C12)),
            _chip(Icons.directions_bus_filled,   'Speedo',      const Color(0xFF8E44AD)),
            _chip(Icons.directions_walk_rounded, _t('walk'),    Colors.grey),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(IconData icon, String label, Color color) => Container(
    margin: const EdgeInsets.only(right: 8),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.25))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 12),
      const SizedBox(width: 5),
      Text(label, style: TextStyle(
          color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    ]),
  );

  // ── Loading ───────────────────────────────────────────────────────
  Widget _buildLoading() => Center(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
    Container(
      width: 72, height: 72,
      decoration: BoxDecoration(
          color: _orange.withOpacity(0.1), shape: BoxShape.circle,
          border: Border.all(color: _orange.withOpacity(0.3), width: 2)),
      child: const Center(child: CircularProgressIndicator(
          color: _orange, strokeWidth: 2.5)),
    ),
    const SizedBox(height: 20),
    Text(_loadingMsg,
        style: const TextStyle(color: _grey, fontSize: 14)),
    const SizedBox(height: 8),
    Text('${widget.source} → ${widget.destination}',
        style: const TextStyle(color: _orange,
            fontSize: 13, fontWeight: FontWeight.bold)),
  ]));

  // ── Error ─────────────────────────────────────────────────────────
  Widget _buildError() => Center(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.error_outline_rounded,
        color: Color(0xFF555555), size: 56),
    const SizedBox(height: 16),
    Text(_errorMsg!,
        style: const TextStyle(color: _grey, fontSize: 13),
        textAlign: TextAlign.center),
    const SizedBox(height: 24),
    ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
          backgroundColor: _orange, foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12))),
      onPressed: _loadRoutes,
      icon: const Icon(Icons.refresh, size: 18),
      label: Text(_t('retry')),
    ),
  ]));

  // ── Routes List ───────────────────────────────────────────────────
  Widget _buildList() => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    itemCount: _routes.length,
    itemBuilder: (ctx, i) {
      final delay = i * 0.15;
      return AnimatedBuilder(
        animation: _animCtrl,
        builder: (_, child) {
          final p = ((_animCtrl.value - delay).clamp(0.0, 1.0) /
              (1.0 - delay).clamp(0.01, 1.0)).clamp(0.0, 1.0);
          return Transform.translate(
            offset: Offset(0, 30 * (1 - p)),
            child: Opacity(opacity: p, child: child),
          );
        },
        child: _buildRouteCard(_routes[i]),
      );
    },
  );

  // ── Route Card ────────────────────────────────────────────────────
  Widget _buildRouteCard(RouteResult route) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [BoxShadow(
            color: route.accentColor.withOpacity(0.08),
            blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

        // ── Card header ──────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: route.accentColor.withOpacity(0.07),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: const Border(bottom: BorderSide(color: _border)),
          ),
          child: Row(children: [
            // Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: route.accentColor,
                  borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(route.accentIcon, color: Colors.white, size: 12),
                const SizedBox(width: 5),
                Text(route.label.toUpperCase(),
                    style: const TextStyle(color: Colors.white,
                        fontSize: 10, fontWeight: FontWeight.w900)),
              ]),
            ),
            const SizedBox(width: 10),
            // Mode icons
            Expanded(child: _buildModeIcons(route.legs)),
            // Total fare
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('PKR ${route.totalFare}',
                  style: TextStyle(color: route.accentColor,
                      fontSize: 20, fontWeight: FontWeight.w900)),
              Text(route.timeString,
                  style: const TextStyle(color: _grey, fontSize: 11)),
            ]),
          ]),
        ),

        // ── Steps timeline ────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: route.legs.asMap().entries.map((e) =>
                _buildLegRow(e.value, e.key, route.legs.length)
            ).toList(),
          ),
        ),

        // ── Summary row ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
                color: const Color(0xFF0D0D0D),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF252525))),
            child: Row(children: [
              _summaryCell(Icons.receipt_long_outlined,
                  'PKR ${route.totalFare}', _t('fare'), route.accentColor),
              _dividerV(),
              _summaryCell(Icons.access_time_outlined,
                  route.timeString, _t('time'), const Color(0xFF3498DB)),
              _dividerV(),
              _summaryCell(Icons.route_outlined,
                  '${route.legs.length} ${_t('steps')}',
                  '${route.legs.where((l) => l.mode != 'Walk').length} modes',
                  const Color(0xFF9B59B6)),
            ]),
          ),
        ),

        // ── Start Trip button ─────────────────────────────────────
        Padding(
          padding: const EdgeInsets.all(16),
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => OurTripScreen(
                modeTitle: route.label,
                icons:     _legEmojis(route.legs),
                price:     'PKR ${route.totalFare}',
                time:      route.timeString,
                language:  widget.language,
              ),
            )),
            child: Container(
              width: double.infinity, height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  route.accentColor,
                  route.accentColor.withOpacity(0.75),
                ]),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(
                    color: route.accentColor.withOpacity(0.35),
                    blurRadius: 12, offset: const Offset(0, 4))],
              ),
              alignment: Alignment.center,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.navigation_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(_t('startTrip'), style: const TextStyle(
                    color: Colors.white, fontSize: 14,
                    fontWeight: FontWeight.w800, letterSpacing: 0.5)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  // ── Mode icons row ────────────────────────────────────────────────
  Widget _buildModeIcons(List<RouteLeg> legs) {
    final uniqueModes = legs.map((l) => l.mode).toSet().toList();
    return Wrap(spacing: 4, children: uniqueModes.map((mode) {
      return Icon(_modeIcon(mode), color: _modeColor(mode), size: 18);
    }).toList());
  }

  // ── Single leg row ────────────────────────────────────────────────
  Widget _buildLegRow(RouteLeg leg, int index, int total) {
    final isLast = index == total - 1;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Timeline dot + line
        SizedBox(width: 44, child: Column(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
                color: leg.color.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: leg.color.withOpacity(0.4))),
            child: Icon(leg.icon, color: leg.color, size: 18),
          ),
          if (!isLast) Expanded(child: Container(
              width: 1.5,
              margin: const EdgeInsets.symmetric(vertical: 4),
              color: _border)),
        ])),
        const SizedBox(width: 12),
        // Leg info
        Expanded(child: Padding(
          padding: EdgeInsets.only(bottom: isLast ? 8 : 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(leg.mode, style: TextStyle(
                  color: leg.color, fontSize: 13,
                  fontWeight: FontWeight.w700)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: (leg.fareRs == 0
                        ? const Color(0xFF27AE60) : leg.color).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(
                  leg.fareRs == 0 ? _t('free') : 'PKR ${leg.fareRs}',
                  style: TextStyle(
                      color: leg.fareRs == 0
                          ? const Color(0xFF27AE60) : leg.color,
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ]),
            const SizedBox(height: 5),
            // From → To
            Text('${leg.fromName}  →  ${leg.toName}',
                style: const TextStyle(color: Colors.white, fontSize: 13)),
            const SizedBox(height: 4),
            // Time
            Row(children: [
              const Icon(Icons.access_time, color: _grey, size: 12),
              const SizedBox(width: 4),
              Text('${leg.timeMinutes} min',
                  style: const TextStyle(color: _grey, fontSize: 11)),
              if (leg.intermediateStops.isNotEmpty) ...[
                const SizedBox(width: 10),
                const Icon(Icons.stop_circle_outlined, color: _grey, size: 12),
                const SizedBox(width: 4),
                Text('${leg.intermediateStops.length} ${_t('stops')}',
                    style: const TextStyle(color: _grey, fontSize: 11)),
              ],
            ]),
            // Intermediate stops (collapsible hint)
            if (leg.intermediateStops.isNotEmpty && leg.intermediateStops.length <= 4) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 4, runSpacing: 4,
                children: leg.intermediateStops.map((s) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                      color: leg.color.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: leg.color.withOpacity(0.2))),
                  child: Text(s, style: TextStyle(
                      color: leg.color.withOpacity(0.8), fontSize: 10)),
                )).toList(),
              ),
            ],
          ]),
        )),
      ]),
    );
  }

  Widget _summaryCell(IconData icon, String val, String label, Color color) =>
      Expanded(child: Column(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(height: 4),
        Text(val, style: TextStyle(
            color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: _grey, fontSize: 9)),
      ]));

  Widget _dividerV() => Container(
      width: 1, height: 30, color: _border,
      margin: const EdgeInsets.symmetric(horizontal: 16));

  IconData _modeIcon(String mode) {
    switch (mode) {
      case 'Metro Bus':    return Icons.directions_bus_rounded;
      case 'Orange Line':  return Icons.train_rounded;
      case 'Speedo Bus':   return Icons.directions_bus_filled;
      case 'Qingqi':       return Icons.electric_rickshaw;
      default:             return Icons.directions_walk_rounded;
    }
  }

  Color _modeColor(String mode) {
    switch (mode) {
      case 'Metro Bus':    return const Color(0xFF27AE60);
      case 'Orange Line':  return const Color(0xFFE67E22);
      case 'Speedo Bus':   return const Color(0xFF8E44AD);
      case 'Qingqi':       return const Color(0xFFF39C12);
      default:             return Colors.grey;
    }
  }

  String _legEmojis(List<RouteLeg> legs) => legs.map((l) {
    switch (l.mode) {
      case 'Metro Bus':    return '🚌';
      case 'Orange Line':  return '🚆';
      case 'Speedo Bus':   return '🚍';
      case 'Qingqi':       return '🛺';
      default:             return '🚶';
    }
  }).join(' + ');
}