// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — hybrid_transport_routes_screen.dart
//  Hybrid filter → 3 hybrid routes (public + private mix)
//  SQLite based — NO Firebase dependency
//  lib/screens/hybrid_transport_routes_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../services/database_helper.dart';
import 'our_trip_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  MODELS
// ══════════════════════════════════════════════════════════════════════

class _HStep {
  final IconData icon;
  final Color    color;
  final String   mode;
  final String   from;
  final String   to;
  final int      fareRs;
  final int      timeMin;
  final bool     isPrivate; // true = private transport leg

  const _HStep({
    required this.icon,  required this.color,
    required this.mode,  required this.from,
    required this.to,    required this.fareRs,
    required this.timeMin, this.isPrivate = false,
  });
}

class _HCard {
  final String       badge;
  final Color        badgeColor;
  final IconData     badgeIcon;
  final String       title;
  final String       subtitle;
  final List<_HStep> steps;
  final int          totalFare;
  final int          totalMin;
  final bool         rainFriendly;

  const _HCard({
    required this.badge,      required this.badgeColor,
    required this.badgeIcon,  required this.title,
    required this.subtitle,   required this.steps,
    required this.totalFare,  required this.totalMin,
    this.rainFriendly = false,
  });

  String get timeStr => totalMin < 60
      ? '$totalMin min'
      : '${totalMin ~/ 60}h ${totalMin % 60}m';
}

// ══════════════════════════════════════════════════════════════════════
//  HYBRID TRANSPORT ROUTES SCREEN
// ══════════════════════════════════════════════════════════════════════

class HybridTransportRoutesScreen extends StatefulWidget {
  final String language;
  final String source;
  final String destination;

  const HybridTransportRoutesScreen({
    super.key,
    this.language    = 'English',
    this.source      = '',
    this.destination = '',
  });

  @override
  State<HybridTransportRoutesScreen> createState() =>
      _HybridTransportRoutesScreenState();
}

class _HybridTransportRoutesScreenState
    extends State<HybridTransportRoutesScreen>
    with SingleTickerProviderStateMixin {

  late AnimationController _anim;
  bool         _loading = true;
  List<_HCard> _cards   = [];

  static const _bg     = Color(0xFF0D0D0D);
  static const _card   = Color(0xFF161616);
  static const _border = Color(0xFF2A2A2A);
  static const _teal   = Color(0xFF16A085);
  static const _grey   = Color(0xFF888888);

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _buildRoutes();
  }

  @override
  void dispose() { _anim.dispose(); super.dispose(); }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD 3 HYBRID ROUTES from SQLite
  // ══════════════════════════════════════════════════════════════════
  Future<void> _buildRoutes() async {
    setState(() => _loading = true);

    final src = widget.source.trim().isNotEmpty
        ? widget.source.trim() : 'Your Location';
    final dst = widget.destination.trim().isNotEmpty
        ? widget.destination.trim() : 'Destination';
    final sN  = _n(src);
    final dN  = _n(dst);

    final db       = DatabaseHelper.instance;
    final allStops = await db.getAllStops();
    final qiqList  = await db.getAllQingqi();

    final mbStops = allStops
        .where((s) => s['transport_mode'] == 'Metro Bus')
        .toList()
      ..sort((a,b) => (a['route_order'] as int)
          .compareTo(b['route_order'] as int));
    final olStops = allStops
        .where((s) => s['transport_mode'] == 'Orange Line')
        .toList()
      ..sort((a,b) => (a['route_order'] as int)
          .compareTo(b['route_order'] as int));

    final srcMB = _nearest(mbStops, sN, 'stop_name');
    final dstMB = _nearest(mbStops, dN, 'stop_name');
    final srcOL = _nearest(olStops, sN, 'stop_name');
    final dstOL = _nearest(olStops, dN, 'stop_name');
    final srcQQ = _nearestQQ(qiqList, sN);
    final dstQQ = _nearestQQ(qiqList, dN);

    final srcMBName = srcMB?['stop_name'] ?? 'Nearest Metro Stop';
    final dstMBName = dstMB?['stop_name'] ?? 'Nearest Metro Stop';
    final srcOLName = srcOL?['stop_name'] ?? 'Nearest OL Station';
    final dstOLName = dstOL?['stop_name'] ?? 'Nearest OL Station';

    final srcQQFare = srcQQ != null
        ? (srcQQ['approx_fare'] as num).toInt() : 25;
    final dstQQFare = dstQQ != null
        ? (dstQQ['approx_fare'] as num).toInt() : 20;

    final List<_HCard> cards = [];

    // ══════════════════════════════════════════════════════════════
    //  CARD 1 — HYBRID CHEAPEST
    //  Qingqi → Metro Bus → Qingqi
    // ══════════════════════════════════════════════════════════════
        {
      final steps = <_HStep>[
        _HStep(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: _t('Qingqi / Van','چنگچی/وین','Qingqi'),
          from: src, to: srcMBName,
          fareRs: srcQQFare, timeMin: 10,
        ),
        _HStep(
          icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
          mode: _t('Metro Bus','میٹرو بس','Metro Bus'),
          from: srcMBName, to: dstMBName,
          fareRs: 30, timeMin: 28,
        ),
        _HStep(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: _t('Qingqi / Van','چنگچی/وین','Qingqi'),
          from: dstMBName, to: dst,
          fareRs: dstQQFare, timeMin: 8,
        ),
      ];
      final total = srcQQFare + 30 + dstQQFare;
      cards.add(_HCard(
        badge: _t('CHEAPEST','سستا','Cheapest'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.savings_outlined,
        title: _t('Qingqi + Metro Bus','چنگچی + میٹرو بس','Qingqi + Metro'),
        subtitle: _t('Cheapest hybrid option','سب سے سستا','Sab se sasta'),
        steps: steps, totalFare: total, totalMin: 46,
      ));
    }

    // ══════════════════════════════════════════════════════════════
    //  CARD 2 — HYBRID FASTEST
    //  Bike → Orange Line → Qingqi
    // ══════════════════════════════════════════════════════════════
        {
      final steps = <_HStep>[
        _HStep(
          icon: Icons.motorcycle, color: const Color(0xFFE74C3C),
          mode: _t('Bike (Private)','بائیک (پرائیویٹ)','Bike'),
          from: src, to: srcOLName,
          fareRs: 80, timeMin: 12, isPrivate: true,
        ),
        _HStep(
          icon: Icons.train_rounded, color: const Color(0xFFE67E22),
          mode: _t('Orange Line','اورنج لائن','Orange Line'),
          from: srcOLName, to: dstOLName,
          fareRs: 35, timeMin: 18,
        ),
        _HStep(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: _t('Qingqi / Van','چنگچی/وین','Qingqi'),
          from: dstOLName, to: dst,
          fareRs: dstQQFare, timeMin: 8,
        ),
      ];
      cards.add(_HCard(
        badge: _t('FASTEST','تیز ترین','Fastest'),
        badgeColor: const Color(0xFFE74C3C),
        badgeIcon: Icons.bolt,
        title: _t('Bike + Orange Line','بائیک + اورنج لائن','Bike + OL'),
        subtitle: _t('Fastest hybrid option','سب سے تیز','Sab se tez'),
        steps: steps, totalFare: 80 + 35 + dstQQFare, totalMin: 38,
        rainFriendly: true,
      ));
    }

    // ══════════════════════════════════════════════════════════════
    //  CARD 3 — HYBRID LEAST WALK
    //  Rickshaw → Metro Bus → Orange Line (interchange) → Qingqi
    // ══════════════════════════════════════════════════════════════
        {
      // Use MAO College → Anarkali interchange (IX-01)
      const maoStop       = 'MAO College';
      const anarkaliStop  = 'Anarkali';

      final steps = <_HStep>[
        _HStep(
          icon: Icons.electric_rickshaw, color: const Color(0xFFE74C3C),
          mode: _t('Rickshaw (Private)','رکشہ (پرائیویٹ)','Rickshaw'),
          from: src, to: srcMBName,
          fareRs: 70, timeMin: 10, isPrivate: true,
        ),
        _HStep(
          icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
          mode: _t('Metro Bus','میٹرو بس','Metro Bus'),
          from: srcMBName, to: maoStop,
          fareRs: 30, timeMin: 20,
        ),
        _HStep(
          icon: Icons.directions_walk, color: Colors.grey,
          mode: _t('Walk (Interchange)','پیدل (انٹرچینج)','Walk'),
          from: maoStop, to: anarkaliStop,
          fareRs: 0, timeMin: 6,
        ),
        _HStep(
          icon: Icons.train_rounded, color: const Color(0xFFE67E22),
          mode: _t('Orange Line','اورنج لائن','Orange Line'),
          from: anarkaliStop, to: dstOLName,
          fareRs: 25, timeMin: 15,
        ),
        _HStep(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: _t('Qingqi / Van','چنگچی/وین','Qingqi'),
          from: dstOLName, to: dst,
          fareRs: dstQQFare, timeMin: 7,
        ),
      ];
      cards.add(_HCard(
        badge: _t('LEAST WALK','کم پیدل','Least Walk'),
        badgeColor: const Color(0xFF8E44AD),
        badgeIcon: Icons.directions_walk_outlined,
        title: _t('Rickshaw + MB + OL','رکشہ + میٹرو + اورنج','MB → OL Interchange'),
        subtitle: _t('MAO College ↔ Anarkali interchange',
            'ایم اے او ↔ انارکلی انٹرچینج','MAO → Anarkali interchange'),
        steps: steps,
        totalFare: 70 + 30 + 25 + dstQQFare,
        totalMin: 58,
        rainFriendly: true,
      ));
    }

    if (mounted) {
      setState(() { _cards = cards; _loading = false; });
      _anim.forward();
    }
  }

  // ══════════════════════════════════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════════════════════════════════

  static String _n(String s) =>
      s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

  Map<String,dynamic>? _nearest(
      List<Map<String,dynamic>> stops, String query, String field) {
    for (final s in stops) {
      final name = _n(s[field] ?? '');
      if (name.contains(query) || query.contains(name)) return s;
    }
    return null;
  }

  Map<String,dynamic>? _nearestQQ(
      List<Map<String,dynamic>> list, String query) {
    for (final q in list) {
      final from = _n(q['from_stop'] ?? '');
      final mb   = _n(q['nearest_metro_bus_stn'] ?? '');
      final ol   = _n(q['nearest_ol_stn']        ?? '');
      if (from.contains(query) || query.contains(from) ||
          mb.contains(query)   || ol.contains(query)) return q;
    }
    return null;
  }

  String _t(String en, String ur, String ro) {
    if (widget.language == 'Urdu')       return ur;
    if (widget.language == 'Roman Urdu') return ro;
    return en;
  }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD UI
  // ══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(children: [
        Positioned.fill(child: Opacity(opacity: 0.06,
            child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover))),
        SafeArea(child: Column(children: [
          _buildHeader(),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator(
                color: _teal, strokeWidth: 2.5)))
          else
            Expanded(child: ListView(
              padding: const EdgeInsets.fromLTRB(16,16,16,24),
              physics: const BouncingScrollPhysics(),
              children: [
                _infoBanner(),
                const SizedBox(height: 14),
                ..._cards.asMap().entries.map((e) {
                  final delay = e.key * 0.18;
                  return AnimatedBuilder(
                    animation: _anim,
                    builder: (_, child) {
                      final p = ((_anim.value - delay).clamp(0.0,1.0) /
                          (1.0 - delay)).clamp(0.0,1.0);
                      return Transform.translate(
                        offset: Offset(0, 35*(1-p)),
                        child: Opacity(opacity: p, child: child),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _hybridCard(e.value),
                    ),
                  );
                }),
              ],
            )),
        ])),
      ]),
    );
  }

  // ── Header ────────────────────────────────────────────────────────
  Widget _buildHeader() => Container(
    padding: const EdgeInsets.fromLTRB(16,14,16,14),
    decoration: const BoxDecoration(color: _card,
        border: Border(bottom: BorderSide(color: _border))),
    child: Row(children: [
      GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(width:40, height:40,
            decoration: BoxDecoration(color: const Color(0xFF252525),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF333333))),
            child: const Icon(Icons.arrow_back_ios_new,
                color: Colors.white, size: 16)),
      ),
      const SizedBox(width:14),
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_t('Hybrid Routes','ہائبرڈ روٹس','Hybrid Routes'),
            style: const TextStyle(color: Colors.white,
                fontSize: 18, fontWeight: FontWeight.w800)),
        if (widget.source.isNotEmpty)
          Text('${widget.source} → ${widget.destination}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _grey, fontSize: 11)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal:10, vertical:5),
        decoration: BoxDecoration(
            color: _teal.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _teal.withOpacity(0.4))),
        child: Text(_t('Public + Private','عوامی + پرائیویٹ','Mix'),
            style: const TextStyle(color: _teal,
                fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    ]),
  );

  // ── Info banner ───────────────────────────────────────────────────
  Widget _infoBanner() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: const Color(0xFF1A2A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _teal.withOpacity(0.3))),
    child: Row(children: [
      const Icon(Icons.shuffle_rounded, color: _teal, size: 18),
      const SizedBox(width: 10),
      Expanded(child: Text(
        _t('Hybrid mixes public transport with private vehicles for best results',
            'ہائبرڈ میں عوامی اور پرائیویٹ ٹرانسپورٹ مکس ہوتی ہے',
            'Hybrid mein public aur private transport mix hoti hai'),
        style: const TextStyle(color: _teal, fontSize: 12),
      )),
    ]),
  );

  // ── Hybrid card ───────────────────────────────────────────────────
  Widget _hybridCard(_HCard r) => Container(
    decoration: BoxDecoration(color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [BoxShadow(color: r.badgeColor.withOpacity(0.08),
            blurRadius: 20, offset: const Offset(0,6))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Header
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: r.badgeColor.withOpacity(0.07),
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20)),
            border: const Border(bottom: BorderSide(color: _border))),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal:10, vertical:5),
            decoration: BoxDecoration(color: r.badgeColor,
                borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(r.badgeIcon, color: Colors.white, size: 12),
              const SizedBox(width:4),
              Text(r.badge, style: const TextStyle(color: Colors.white,
                  fontSize: 10, fontWeight: FontWeight.w900)),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, style: const TextStyle(color: Colors.white,
                fontSize: 15, fontWeight: FontWeight.w800)),
            Text(r.subtitle, style: const TextStyle(
                color: _grey, fontSize: 11)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('PKR ${r.totalFare}', style: TextStyle(
                color: r.badgeColor, fontSize: 20,
                fontWeight: FontWeight.w900)),
            Text(r.timeStr, style: const TextStyle(
                color: _grey, fontSize: 11)),
          ]),
        ]),
      ),

      // Mode pills
      Padding(
        padding: const EdgeInsets.fromLTRB(16,12,16,0),
        child: Wrap(spacing: 6, runSpacing: 6, children: r.steps.map((s) {
          final isPriv = s.isPrivate;
          final color  = isPriv ? const Color(0xFFE74C3C) : s.color;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal:8, vertical:3),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withOpacity(0.3))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(s.icon, color: color, size: 11),
              const SizedBox(width:4),
              Text(s.mode, style: TextStyle(color: color,
                  fontSize: 10, fontWeight: FontWeight.w700)),
              if (isPriv) ...[
                const SizedBox(width:3),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal:4, vertical:1),
                  decoration: BoxDecoration(
                      color: const Color(0xFFE74C3C).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4)),
                  child: Text(_t('PRIVATE','پرائیویٹ','Private'),
                      style: const TextStyle(
                          color: Color(0xFFE74C3C),
                          fontSize: 8, fontWeight: FontWeight.w900)),
                ),
              ],
            ]),
          );
        }).toList()),
      ),

      // Steps
      Padding(
        padding: const EdgeInsets.fromLTRB(16,14,16,0),
        child: Column(
          children: r.steps.asMap().entries.map((e) =>
              _stepRow(e.value, isLast: e.key == r.steps.length-1)
          ).toList(),
        ),
      ),

      // Rain badge
      if (r.rainFriendly)
        Padding(
          padding: const EdgeInsets.fromLTRB(16,10,16,0),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal:12, vertical:8),
            decoration: BoxDecoration(
                color: const Color(0xFF0D1F2D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: Colors.lightBlueAccent.withOpacity(0.3))),
            child: Row(children: [
              const Icon(Icons.umbrella,
                  color: Colors.lightBlueAccent, size: 16),
              const SizedBox(width:8),
              Text(_t('Rain friendly route ☔',
                  'بارش میں بہترین ☔','Barish mein behtar ☔'),
                  style: const TextStyle(
                      color: Colors.lightBlueAccent, fontSize: 12)),
            ]),
          ),
        ),

      // Summary
      Padding(
        padding: const EdgeInsets.fromLTRB(16,12,16,0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal:14, vertical:10),
          decoration: BoxDecoration(
              color: const Color(0xFF0D0D0D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF252525))),
          child: Row(children: [
            _sumCell(Icons.receipt_long_outlined,
                'PKR ${r.totalFare}',
                _t('Fare','کرایہ','Kiraya'), r.badgeColor),
            _vDiv(),
            _sumCell(Icons.access_time_outlined, r.timeStr,
                _t('Time','وقت','Waqt'), const Color(0xFF3498DB)),
            _vDiv(),
            _sumCell(Icons.swap_horiz,
                '${r.steps.length} ${_t('steps','مراحل','steps')}',
                _t('Journey','سفر','Journey'),
                const Color(0xFF9B59B6)),
          ]),
        ),
      ),

      // Button
      Padding(
        padding: const EdgeInsets.all(16),
        child: GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => OurTripScreen(
              modeTitle: r.title,
              icons:     _stepEmojis(r.steps),
              price:     'PKR ${r.totalFare}',
              time:      r.timeStr,
              language:  widget.language,
            ),
          )),
          child: Container(
            width: double.infinity, height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                r.badgeColor, r.badgeColor.withOpacity(0.7)]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(
                  color: r.badgeColor.withOpacity(0.35),
                  blurRadius: 12, offset: const Offset(0,4))],
            ),
            alignment: Alignment.center,
            child: Row(mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.navigation_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width:8),
                  Text(_t('START TRIP','سفر شروع کریں','Safar Shuru'),
                      style: const TextStyle(color: Colors.white,
                          fontSize: 14, fontWeight: FontWeight.w800,
                          letterSpacing: 0.8)),
                ]),
          ),
        ),
      ),
    ]),
  );

  // ── Step row ──────────────────────────────────────────────────────
  Widget _stepRow(_HStep s, {required bool isLast}) {
    final isFree = s.fareRs == 0;
    final isPriv = s.isPrivate;
    final showColor = isPriv ? const Color(0xFFE74C3C) : s.color;

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width:44, child: Column(children: [
          Container(width:38, height:38,
              decoration: BoxDecoration(
                  color: showColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: showColor.withOpacity(0.4))),
              child: Icon(s.icon, color: showColor, size: 18)),
          if (!isLast) Expanded(child: Container(width:1.5,
              margin: const EdgeInsets.symmetric(vertical:3),
              color: _border)),
        ])),
        const SizedBox(width:12),
        Expanded(child: Padding(
          padding: EdgeInsets.only(bottom: isLast ? 8 : 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Row(children: [
                    Text(s.mode, style: TextStyle(
                        color: showColor, fontSize: 13,
                        fontWeight: FontWeight.w700)),
                    if (isPriv) ...[
                      const SizedBox(width:6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal:5, vertical:1),
                        decoration: BoxDecoration(
                            color: const Color(0xFFE74C3C).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color: const Color(0xFFE74C3C)
                                    .withOpacity(0.3))),
                        child: Text(_t('PRIVATE','پرائیویٹ','Private'),
                            style: const TextStyle(
                                color: Color(0xFFE74C3C),
                                fontSize: 8,
                                fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ])),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal:8, vertical:2),
                    decoration: BoxDecoration(
                        color: (isFree
                            ? const Color(0xFF27AE60) : showColor)
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(isFree ? _t('FREE','مفت','Free')
                        : 'PKR ${s.fareRs}',
                        style: TextStyle(
                            color: isFree
                                ? const Color(0xFF27AE60) : showColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
                const SizedBox(height:4),
                Text('${s.from}  →  ${s.to}',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13)),
                const SizedBox(height:3),
                Row(children: [
                  const Icon(Icons.access_time,
                      color: _grey, size: 12),
                  const SizedBox(width:4),
                  Text('${s.timeMin} min',
                      style: const TextStyle(
                          color: _grey, fontSize: 11)),
                ]),
              ]),
        )),
      ]),
    );
  }

  Widget _sumCell(IconData icon, String val, String lbl, Color c) =>
      Expanded(child: Column(children: [
        Icon(icon, color: c, size: 15),
        const SizedBox(height:3),
        Text(val, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c, fontSize:11,
                fontWeight: FontWeight.bold)),
        Text(lbl, style: const TextStyle(color: _grey, fontSize:9)),
      ]));

  Widget _vDiv() => Container(width:1, height:28, color: _border,
      margin: const EdgeInsets.symmetric(horizontal:12));

  String _stepEmojis(List<_HStep> steps) => steps.map((s) {
    if (s.icon == Icons.electric_rickshaw)     return '🛺';
    if (s.icon == Icons.directions_bus_rounded)return '🚌';
    if (s.icon == Icons.train_rounded)         return '🚆';
    if (s.icon == Icons.motorcycle)            return '🏍️';
    if (s.icon == Icons.directions_walk)       return '🚶';
    return '🚌';
  }).join(' + ');
}