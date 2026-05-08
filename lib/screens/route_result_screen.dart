// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — route_result_screen.dart
//  No filter search → 3 route cards:
//   1. PUBLIC CHEAPEST  (SQLite offline)
//   2. PRIVATE FASTEST  (UI only — no booking)
//   3. HYBRID LEAST WALK (public + private mix)
//  lib/screens/route_result_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import '../services/database_helper.dart';
import 'our_trip_screen.dart';

// ══════════════════════════════════════════════════════════════════════
//  METRO BUS / ORANGE LINE STOP SEQUENCES (offline topology)
// ══════════════════════════════════════════════════════════════════════

const List<String> _kMetroStops = [
  'Shahdara Terminal','Niazi Chowk','Timber Market','Azadi Chowk',
  'Bhatti Chowk','Katchery','Civil Secretariat','MAO College',
  'Janazgah','Qartaba Chowk','Shama','Ichra','Canal',
  'Qaddafi Stadium','Kalma Chowk','Model Town','Naseerabad',
  'Ittefaq Hospital','Qainchi','Ghazi Chowk','Chungi Amar Sidhu',
  'Kamahan','Atari Saroba','Nishtar Colony','Youhanabad',
  'Dullu Khurd','Gajjumata Terminal',
];

const List<String> _kOrangeStops = [
  'Ali Town','Thokar Niaz Baig','Canal View','Hanjarwal',
  'Wahdat Road','Awan Town','Sabzazar','Khatam-e-Nabuwat',
  'Salahudin Road','Bund Road','Samanabad','Gulshan-e-Ravi',
  'Chauburji','Anarkali','GPO','Lakshmi Chowk',
  'Railway Station','Sultanpura','UET','Baghbanpura',
  'Shalimar Garden','Pakistan Mint','Mahmood Booti',
  'Salamatpura','Islam Park','Dera Gujran',
];

// Area → nearest MB stop
const Map<String, String> _kAreaToMB = {
  'gulberg':        'Kalma Chowk',
  'liberty':        'Qaddafi Stadium',
  'canal':          'Canal',
  'model town':     'Model Town',
  'iqbal town':     'Qainchi',
  'garden town':    'Model Town',
  'faisal town':    'Qainchi',
  'shahdara':       'Shahdara Terminal',
  'thokar':         'Gajjumata Terminal',
  'dha':            'Gajjumata Terminal',
  'defence':        'Gajjumata Terminal',
  'youhanabad':     'Youhanabad',
  'data darbar':    'Janazgah',
  'bhatti':         'Bhatti Chowk',
  'kalma':          'Kalma Chowk',
  'mall road':      'Katchery',
  'ichra':          'Ichra',
  'qainchi':        'Qainchi',
};

// Area → nearest OL stop
const Map<String, String> _kAreaToOL = {
  'ali town':       'Ali Town',
  'thokar':         'Thokar Niaz Baig',
  'johar town':     'Sabzazar',
  'sabzazar':       'Sabzazar',
  'wahdat':         'Wahdat Road',
  'railway':        'Railway Station',
  'chauburji':      'Chauburji',
  'gulshan':        'Gulshan-e-Ravi',
  'samanabad':      'Samanabad',
  'shalimar':       'Shalimar Garden',
  'dera gujran':    'Dera Gujran',
  'gpo':            'GPO',
  'lakshmi':        'Lakshmi Chowk',
  'uet':            'UET',
  'anarkali':       'Anarkali',
};

// ══════════════════════════════════════════════════════════════════════
//  INTERNAL MODELS
// ══════════════════════════════════════════════════════════════════════

class _Step {
  final IconData icon;
  final Color    color;
  final String   mode;
  final String   from;
  final String   to;
  final int      fareRs;
  final int      timeMin;

  const _Step({
    required this.icon,  required this.color, required this.mode,
    required this.from,  required this.to,
    required this.fareRs, required this.timeMin,
  });
}

class _RouteCard {
  final String       badge;
  final Color        badgeColor;
  final IconData     badgeIcon;
  final String       title;
  final String       subtitle;
  final List<_Step>  steps;
  final int          totalFare;
  final int          totalMin;
  final bool         isOnline;       // private = true
  final bool         rainFriendly;

  const _RouteCard({
    required this.badge,      required this.badgeColor,
    required this.badgeIcon,  required this.title,
    required this.subtitle,   required this.steps,
    required this.totalFare,  required this.totalMin,
    this.isOnline    = false,
    this.rainFriendly= false,
  });

  String get timeStr => totalMin < 60
      ? '$totalMin min'
      : '${totalMin ~/ 60}h ${totalMin % 60}m';
}

// ══════════════════════════════════════════════════════════════════════
//  ROUTE RESULT SCREEN
// ══════════════════════════════════════════════════════════════════════

class RouteResultScreen extends StatefulWidget {
  final String  language;
  final String  source;
  final String  destination;
  final double? sourceLat;
  final double? sourceLng;
  final double? destLat;
  final double? destLng;

  const RouteResultScreen({
    super.key,
    this.language    = 'English',
    this.source      = '',
    this.destination = '',
    this.sourceLat, this.sourceLng,
    this.destLat,   this.destLng,
  });

  @override
  State<RouteResultScreen> createState() => _RouteResultScreenState();
}

class _RouteResultScreenState extends State<RouteResultScreen>
    with SingleTickerProviderStateMixin {

  late AnimationController _anim;
  bool   _loading  = true;
  String _fastMode = 'Bike';   // toggle inside private card
  List<_RouteCard> _cards = [];

  // Colors
  static const _bg     = Color(0xFF0D0D0D);
  static const _card   = Color(0xFF161616);
  static const _border = Color(0xFF2A2A2A);
  static const _orange = Color(0xFFE28A2B);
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
  //  CORE: Build 3 route cards from SQLite
  // ══════════════════════════════════════════════════════════════════
  Future<void> _buildRoutes() async {
    setState(() => _loading = true);

    final src = widget.source.trim();
    final dst = widget.destination.trim();
    final sN  = _n(src);
    final dN  = _n(dst);

    // Load SQLite data
    final db         = DatabaseHelper.instance;
    final allStops   = await db.getAllStops();
    final qingqiList = await db.getAllQingqi();
    final speedoList = await db.getAllSpeedoRoutes();

    final mbStops = allStops
        .where((s) => s['transport_mode'] == 'Metro Bus')
        .toList()
      ..sort((a, b) => (a['route_order'] as int)
          .compareTo(b['route_order'] as int));

    final olStops = allStops
        .where((s) => s['transport_mode'] == 'Orange Line')
        .toList()
      ..sort((a, b) => (a['route_order'] as int)
          .compareTo(b['route_order'] as int));

    // ── Resolve nearest stops ──────────────────────────────────────
    final srcMB = _nearestMB(sN, mbStops);
    final dstMB = _nearestMB(dN, mbStops);
    final srcOL = _nearestOL(sN, olStops);
    final dstOL = _nearestOL(dN, olStops);

    final srcMBIdx = srcMB != null ? _kMetroStops
        .indexWhere((s) => _n(s) == _n(srcMB['stop_name'])) : -1;
    final dstMBIdx = dstMB != null ? _kMetroStops
        .indexWhere((s) => _n(s) == _n(dstMB['stop_name'])) : -1;

    final srcOLIdx = srcOL != null ? _kOrangeStops
        .indexWhere((s) => _n(s) == _n(srcOL['stop_name'])) : -1;
    final dstOLIdx = dstOL != null ? _kOrangeStops
        .indexWhere((s) => _n(s) == _n(dstOL['stop_name'])) : -1;

    final onMB = srcMBIdx >= 0 && dstMBIdx >= 0 && srcMBIdx != dstMBIdx;
    final onOL = srcOLIdx >= 0 && dstOLIdx >= 0 && srcOLIdx != dstOLIdx;

    // Qingqi near source/dest
    final srcQQ = _findQingqi(qingqiList, sN);
    final dstQQ = _findQingqi(qingqiList, dN);

    // Direct Speedo?
    final directSpeedo = _findSpeedo(speedoList, sN, dN);

    final List<_RouteCard> cards = [];

    // ══════════════════════════════════════════════════════════════
    //  CARD 1 — PUBLIC CHEAPEST
    // ══════════════════════════════════════════════════════════════
    cards.add(_buildPublicCheapest(
      src: src, dst: dst,
      srcMB: srcMB, dstMB: dstMB,
      srcOL: srcOL, dstOL: dstOL,
      onMB: onMB, onOL: onOL,
      srcMBIdx: srcMBIdx, dstMBIdx: dstMBIdx,
      srcOLIdx: srcOLIdx, dstOLIdx: dstOLIdx,
      srcQQ: srcQQ, dstQQ: dstQQ,
      directSpeedo: directSpeedo,
      mbStops: mbStops, olStops: olStops,
    ));

    // ══════════════════════════════════════════════════════════════
    //  CARD 2 — PRIVATE FASTEST (UI only)
    // ══════════════════════════════════════════════════════════════
    cards.add(_buildPrivateFastest(src, dst));

    // ══════════════════════════════════════════════════════════════
    //  CARD 3 — HYBRID LEAST WALK
    // ══════════════════════════════════════════════════════════════
    cards.add(_buildHybridLeastWalk(
      src: src, dst: dst,
      srcMB: srcMB, dstMB: dstMB,
      srcOL: srcOL, dstOL: dstOL,
      onMB: onMB, onOL: onOL,
      srcMBIdx: srcMBIdx, dstMBIdx: dstMBIdx,
      srcOLIdx: srcOLIdx, dstOLIdx: dstOLIdx,
      srcQQ: srcQQ, dstQQ: dstQQ,
    ));

    if (mounted) {
      setState(() { _cards = cards; _loading = false; });
      _anim.forward();
    }
  }

  // ──────────────────────────────────────────────────────────────────
  //  PUBLIC CHEAPEST builder
  // ──────────────────────────────────────────────────────────────────
  _RouteCard _buildPublicCheapest({
    required String src, required String dst,
    required Map<String,dynamic>? srcMB, required Map<String,dynamic>? dstMB,
    required Map<String,dynamic>? srcOL, required Map<String,dynamic>? dstOL,
    required bool onMB, required bool onOL,
    required int srcMBIdx, required int dstMBIdx,
    required int srcOLIdx, required int dstOLIdx,
    required Map<String,dynamic>? srcQQ, required Map<String,dynamic>? dstQQ,
    required Map<String,dynamic>? directSpeedo,
    required List<Map<String,dynamic>> mbStops,
    required List<Map<String,dynamic>> olStops,
  }) {
    final steps = <_Step>[];
    int fare = 0, time = 0;

    if (onMB) {
      // Qingqi to MB source
      final qqFare = srcQQ != null
          ? (srcQQ['approx_fare'] as num).toInt() : 20;
      if (srcQQ != null) {
        steps.add(_Step(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: 'Qingqi/Van', from: src, to: srcMB!['stop_name'],
          fareRs: qqFare, timeMin: 10,
        ));
        fare += qqFare; time += 10;
      } else {
        steps.add(_Step(
          icon: Icons.directions_walk, color: Colors.grey,
          mode: 'Walk', from: src, to: srcMB!['stop_name'],
          fareRs: 0, timeMin: 8,
        ));
        time += 8;
      }

      // Metro Bus ride
      final stopCount = (dstMBIdx - srcMBIdx).abs();
      final mbFare    = 30;
      final mbTime    = _calcMBTime(mbStops, srcMBIdx, dstMBIdx);
      steps.add(_Step(
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        mode: 'Metro Bus',
        from: srcMB['stop_name'], to: dstMB!['stop_name'],
        fareRs: mbFare, timeMin: mbTime,
      ));
      fare += mbFare; time += mbTime;

      // Qingqi from MB dest
      final qqFare2 = dstQQ != null
          ? (dstQQ['approx_fare'] as num).toInt() : 15;
      if (dstQQ != null) {
        steps.add(_Step(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: 'Qingqi/Van', from: dstMB['stop_name'], to: dst,
          fareRs: qqFare2, timeMin: 8,
        ));
        fare += qqFare2; time += 8;
      } else {
        steps.add(_Step(
          icon: Icons.directions_walk, color: Colors.grey,
          mode: 'Walk', from: dstMB['stop_name'], to: dst,
          fareRs: 0, timeMin: 7,
        ));
        time += 7;
      }

      return _RouteCard(
        badge: _t('CHEAPEST','سستا','Sasta'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.savings_outlined,
        title: _t('Metro Bus Route','میٹرو بس روٹ','Metro Bus Route'),
        subtitle: '${srcMB['stop_name']} → ${dstMB['stop_name']}',
        steps: steps, totalFare: fare, totalMin: time,
      );

    } else if (onOL) {
      final qqFare = srcQQ != null
          ? (srcQQ['approx_fare'] as num).toInt() : 25;
      if (srcQQ != null) {
        steps.add(_Step(
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
          mode: 'Qingqi/Van', from: src, to: srcOL!['stop_name'],
          fareRs: qqFare, timeMin: 10,
        ));
        fare += qqFare; time += 10;
      } else {
        steps.add(_Step(
          icon: Icons.directions_walk, color: Colors.grey,
          mode: 'Walk', from: src, to: srcOL!['stop_name'],
          fareRs: 0, timeMin: 8,
        ));
        time += 8;
      }

      final stopCount = (dstOLIdx - srcOLIdx).abs();
      final olFare    = _olFare(stopCount);
      final olTime    = _calcOLTime(olStops, srcOLIdx, dstOLIdx);
      steps.add(_Step(
        icon: Icons.train_rounded, color: const Color(0xFFE67E22),
        mode: 'Orange Line',
        from: srcOL['stop_name'], to: dstOL!['stop_name'],
        fareRs: olFare, timeMin: olTime,
      ));
      fare += olFare; time += olTime;

      final qqFare2 = dstQQ != null
          ? (dstQQ['approx_fare'] as num).toInt() : 15;
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van', from: dstOL['stop_name'], to: dst,
        fareRs: qqFare2, timeMin: 8,
      ));
      fare += qqFare2; time += 8;

      return _RouteCard(
        badge: _t('CHEAPEST','سستا','Sasta'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.savings_outlined,
        title: _t('Orange Line Route','اورنج لائن روٹ','Orange Line Route'),
        subtitle: '${srcOL['stop_name']} → ${dstOL['stop_name']}',
        steps: steps, totalFare: fare, totalMin: time,
      );

    } else if (directSpeedo != null) {
      final speedoFare = (directSpeedo['base_fare'] as num?)?.toInt() ?? 20;
      final km   = (directSpeedo['approx_length_km'] as num?)?.toDouble() ?? 10;
      final mins = (km / 25 * 60).round() + 8;
      steps.add(_Step(
        icon: Icons.directions_bus_filled, color: const Color(0xFF8E44AD),
        mode: 'Speedo Bus',
        from: directSpeedo['from_terminal'] ?? src,
        to:   directSpeedo['to_terminal']   ?? dst,
        fareRs: speedoFare, timeMin: mins,
      ));
      return _RouteCard(
        badge: _t('CHEAPEST','سستا','Sasta'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.savings_outlined,
        title: _t('Speedo Bus (Direct)','اسپیڈو بس','Speedo Bus Direct'),
        subtitle: _t('No transfer needed','کوئی تبدیلی نہیں','Direct route'),
        steps: steps, totalFare: speedoFare, totalMin: mins,
      );

    } else {
      // Generic fallback
      final qqFare = srcQQ != null
          ? (srcQQ['approx_fare'] as num).toInt() : 25;
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van', from: src, to: 'Nearest Metro Stop',
        fareRs: qqFare, timeMin: 12,
      ));
      steps.add(_Step(
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        mode: 'Metro Bus', from: 'Nearest Metro Stop', to: 'Closest Stop',
        fareRs: 30, timeMin: 25,
      ));
      steps.add(_Step(
        icon: Icons.directions_walk, color: Colors.grey,
        mode: 'Walk', from: 'Closest Stop', to: dst,
        fareRs: 0, timeMin: 8,
      ));
      return _RouteCard(
        badge: _t('CHEAPEST','سستا','Sasta'),
        badgeColor: const Color(0xFF27AE60),
        badgeIcon: Icons.savings_outlined,
        title: _t('Public Transport','عوامی سواری','Public Transport'),
        subtitle: _t('Metro + Qingqi combo','میٹرو + چنگچی','Metro + Qingqi'),
        steps: steps, totalFare: qqFare + 30, totalMin: 45,
      );
    }
  }

  // ──────────────────────────────────────────────────────────────────
  //  PRIVATE FASTEST (UI only — no booking)
  // ──────────────────────────────────────────────────────────────────
  _RouteCard _buildPrivateFastest(String src, String dst) {
    final isBike = _fastMode == 'Bike';
    return _RouteCard(
      badge: _t('FASTEST','تیز ترین','Fastest'),
      badgeColor: const Color(0xFFE74C3C),
      badgeIcon: Icons.bolt,
      title: _t('Private Vehicle','پرائیویٹ گاڑی','Private Vehicle'),
      subtitle: _t('Bike / Car / Rickshaw','بائیک / کار / رکشہ','Bike / Car / Rickshaw'),
      isOnline: true,
      steps: [
        _Step(
          icon:  isBike ? Icons.motorcycle : Icons.directions_car,
          color: const Color(0xFFE74C3C),
          mode:  isBike
              ? _t('Bike','موٹر سائیکل','Bike')
              : _t('Car','کار','Car'),
          from:  src, to: dst,
          fareRs: isBike ? 150 : 400,
          timeMin: isBike ? 22 : 28,
        ),
      ],
      totalFare: isBike ? 150 : 400,
      totalMin:  isBike ? 22  : 28,
    );
  }

  // ──────────────────────────────────────────────────────────────────
  //  HYBRID LEAST WALK builder
  // ──────────────────────────────────────────────────────────────────
  _RouteCard _buildHybridLeastWalk({
    required String src, required String dst,
    required Map<String,dynamic>? srcMB, required Map<String,dynamic>? dstMB,
    required Map<String,dynamic>? srcOL, required Map<String,dynamic>? dstOL,
    required bool onMB, required bool onOL,
    required int srcMBIdx, required int dstMBIdx,
    required int srcOLIdx, required int dstOLIdx,
    required Map<String,dynamic>? srcQQ, required Map<String,dynamic>? dstQQ,
  }) {
    final steps = <_Step>[];
    int fare = 0, time = 0;

    // Rickshaw to nearest MB/OL → ride → Qingqi to dest
    final qqFareSrc = 80; // private rickshaw to station
    final qqFareDst = srcQQ != null
        ? (srcQQ['approx_fare'] as num).toInt() : 20;

    if (onMB) {
      // Rickshaw to MB source (private — no walking)
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFE74C3C),
        mode: _t('Rickshaw (Private)','رکشہ (پرائیویٹ)','Rickshaw'),
        from: src, to: srcMB!['stop_name'],
        fareRs: qqFareSrc, timeMin: 10,
      ));
      fare += qqFareSrc; time += 10;

      final mbTime = _calcMBTime([], srcMBIdx, dstMBIdx);
      steps.add(_Step(
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        mode: 'Metro Bus',
        from: srcMB['stop_name'], to: dstMB!['stop_name'],
        fareRs: 30, timeMin: mbTime,
      ));
      fare += 30; time += mbTime;

      // Qingqi/Walk from MB dest
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van', from: dstMB['stop_name'], to: dst,
        fareRs: qqFareDst, timeMin: 8,
      ));
      fare += qqFareDst; time += 8;

    } else if (onOL) {
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFE74C3C),
        mode: _t('Rickshaw (Private)','رکشہ','Rickshaw'),
        from: src, to: srcOL!['stop_name'],
        fareRs: qqFareSrc, timeMin: 10,
      ));
      fare += qqFareSrc; time += 10;

      final stopCount = (dstOLIdx - srcOLIdx).abs();
      final olFare    = _olFare(stopCount);
      final olTime    = _calcOLTime([], srcOLIdx, dstOLIdx);
      steps.add(_Step(
        icon: Icons.train_rounded, color: const Color(0xFFE67E22),
        mode: 'Orange Line',
        from: srcOL['stop_name'], to: dstOL!['stop_name'],
        fareRs: olFare, timeMin: olTime,
      ));
      fare += olFare; time += olTime;

      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van', from: dstOL['stop_name'], to: dst,
        fareRs: qqFareDst, timeMin: 8,
      ));
      fare += qqFareDst; time += 8;

    } else {
      // Generic hybrid: Rickshaw → Metro → Qingqi
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFE74C3C),
        mode: _t('Rickshaw (Private)','رکشہ','Rickshaw'),
        from: src, to: 'Nearest Metro Stop',
        fareRs: 80, timeMin: 12,
      ));
      steps.add(_Step(
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        mode: 'Metro Bus',
        from: 'Nearest Metro Stop', to: 'Closest Stop',
        fareRs: 30, timeMin: 22,
      ));
      steps.add(_Step(
        icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        mode: 'Qingqi/Van', from: 'Closest Stop', to: dst,
        fareRs: 20, timeMin: 8,
      ));
      fare = 130; time = 42;
    }

    return _RouteCard(
      badge: _t('LEAST WALK','کم پیدل','Kam Walk'),
      badgeColor: const Color(0xFF8E44AD),
      badgeIcon: Icons.directions_walk_outlined,
      title: _t('Hybrid Route','ہائبرڈ روٹ','Hybrid Route'),
      subtitle: _t('Private + Public mix','پرائیویٹ + عوامی مکس','Private + Public'),
      steps: steps, totalFare: fare, totalMin: time,
      rainFriendly: onOL,
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════════════════════════════════

  static String _n(String s) =>
      s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

  static int _olFare(int stops) {
    if (stops <= 3)  return 20;
    if (stops <= 6)  return 25;
    if (stops <= 10) return 30;
    if (stops <= 15) return 35;
    if (stops <= 20) return 40;
    return 45;
  }

  static int _calcMBTime(
      List<Map<String,dynamic>> stops, int from, int to) {
    double dist = 0;
    final s = stops.isEmpty ? _kMetroStops.length : stops.length;
    // approx 0.7 km per stop
    dist = (from - to).abs() * 0.7;
    return (dist / 30 * 60).round() + 23; // +23 wait
  }

  static int _calcOLTime(
      List<Map<String,dynamic>> stops, int from, int to) {
    final dist = (from - to).abs() * 1.1; // approx km per stop
    return (dist / 40 * 60).round() + 5;  // +5 wait
  }

  Map<String,dynamic>? _nearestMB(
      String query, List<Map<String,dynamic>> stops) {
    // Check topology map first
    for (final e in _kAreaToMB.entries) {
      if (query.contains(e.key) || e.key.contains(query)) {
        for (final s in stops) {
          if (_n(s['stop_name']) == _n(e.value)) return s;
        }
      }
    }
    // Direct stop name match
    for (final s in stops) {
      final name = _n(s['stop_name']);
      if (name.contains(query) || query.contains(name)) return s;
    }
    return null;
  }

  Map<String,dynamic>? _nearestOL(
      String query, List<Map<String,dynamic>> stops) {
    for (final e in _kAreaToOL.entries) {
      if (query.contains(e.key) || e.key.contains(query)) {
        for (final s in stops) {
          if (_n(s['stop_name']) == _n(e.value)) return s;
        }
      }
    }
    for (final s in stops) {
      final name = _n(s['stop_name']);
      if (name.contains(query) || query.contains(name)) return s;
    }
    return null;
  }

  Map<String,dynamic>? _findQingqi(
      List<Map<String,dynamic>> list, String query) {
    for (final q in list) {
      final from = _n(q['from_stop'] ?? '');
      final to   = _n(q['to_stop']   ?? '');
      final mb   = _n(q['nearest_metro_bus_stn'] ?? '');
      final ol   = _n(q['nearest_ol_stn']        ?? '');
      if (from.contains(query) || query.contains(from) ||
          mb.contains(query)   || query.contains(mb)   ||
          ol.contains(query)   || query.contains(ol)) {
        return q;
      }
    }
    return null;
  }

  Map<String,dynamic>? _findSpeedo(
      List<Map<String,dynamic>> list, String src, String dst) {
    for (final s in list) {
      final from = _n(s['from_terminal'] ?? '');
      final to   = _n(s['to_terminal']   ?? '');
      final via  = _n(s['via_key_stops'] ?? '');
      if ((from.contains(src) || via.contains(src)) &&
          (to.contains(dst)   || via.contains(dst))) return s;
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
        Positioned.fill(child: Opacity(opacity: 0.07,
            child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover))),
        SafeArea(child: Column(children: [
          _buildHeader(),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator(
                color: _orange, strokeWidth: 2.5)))
          else
            Expanded(child: ListView(
              padding: const EdgeInsets.fromLTRB(16,16,16,24),
              children: [
                _routeBanner(),
                const SizedBox(height: 14),
                ..._cards.asMap().entries.map((e) {
                  final delay = e.key * 0.2;
                  return AnimatedBuilder(
                    animation: _anim,
                    builder: (_, child) {
                      final p = ((_anim.value - delay).clamp(0.0,1.0) /
                          (1.0 - delay)).clamp(0.0,1.0);
                      return Transform.translate(
                        offset: Offset(0, 40*(1-p)),
                        child: Opacity(opacity: p, child: child),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: e.value.isOnline
                          ? _privateCard(e.value)
                          : _routeCard(e.value),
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
        Text(_t('Route Results','روٹ کے نتائج','Route Results'),
            style: const TextStyle(color: Colors.white,
                fontSize: 18, fontWeight: FontWeight.w800)),
        if (widget.source.isNotEmpty)
          Text('${widget.source} → ${widget.destination}',
              maxLines:1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _grey, fontSize: 11)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal:10, vertical:5),
        decoration: BoxDecoration(
            color: _orange.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _orange.withOpacity(0.4))),
        child: Text(_t('3 Routes','3 روٹ','3 Routes'),
            style: const TextStyle(color: _orange,
                fontSize: 12, fontWeight: FontWeight.bold)),
      ),
    ]),
  );

  // ── Route banner ─────────────────────────────────────────────────
  Widget _routeBanner() => Container(
    padding: const EdgeInsets.symmetric(horizontal:16, vertical:12),
    decoration: BoxDecoration(color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border)),
    child: Row(children: [
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.my_location_rounded,
              color: Color(0xFF27AE60), size: 14),
          const SizedBox(width:5),
          Text(_t('From','روانگی','From'),
              style: const TextStyle(color: Color(0xFF27AE60),
                  fontSize: 10, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height:4),
        Text(widget.source.isNotEmpty ? widget.source : '—',
            maxLines:2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white,
                fontSize: 13, fontWeight: FontWeight.w600)),
      ])),
      const Padding(padding: EdgeInsets.symmetric(horizontal:12),
          child: Icon(Icons.arrow_forward_rounded,
              color: _orange, size: 20)),
      Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(_t('To','منزل','To'),
              style: const TextStyle(color: Colors.redAccent,
                  fontSize: 10, fontWeight: FontWeight.w700)),
          const SizedBox(width:5),
          const Icon(Icons.location_on_rounded,
              color: Colors.redAccent, size: 14),
        ]),
        const SizedBox(height:4),
        Text(widget.destination.isNotEmpty ? widget.destination : '—',
            maxLines:2, overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: const TextStyle(color: Colors.white,
                fontSize: 13, fontWeight: FontWeight.w600)),
      ])),
    ]),
  );

  // ── Generic route card ────────────────────────────────────────────
  Widget _routeCard(_RouteCard r) => Container(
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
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
          const SizedBox(width:10),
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
            padding: const EdgeInsets.symmetric(horizontal:12, vertical:8),
            decoration: BoxDecoration(
                color: const Color(0xFF0D1F2D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: Colors.lightBlueAccent.withOpacity(0.3))),
            child: Row(children: [
              const Icon(Icons.umbrella,
                  color: Colors.lightBlueAccent, size: 16),
              const SizedBox(width:8),
              Text(_t('Best for rainy weather ☔',
                  'بارش میں بہترین ☔','Barish mein behtar ☔'),
                  style: const TextStyle(
                      color: Colors.lightBlueAccent, fontSize: 12)),
            ]),
          ),
        ),
      // Summary
      _summaryRow(r),
      // Button
      _startBtn(r.badgeColor,
          _t('START TRIP','سفر شروع کریں','Safar Shuru'), r),
    ]),
  );

  // ── Private card with bike/car toggle ────────────────────────────
  Widget _privateCard(_RouteCard r) {
    final isBike = _fastMode == 'Bike';
    return Container(
      decoration: BoxDecoration(color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
          boxShadow: [BoxShadow(
              color: const Color(0xFFE74C3C).withOpacity(0.08),
              blurRadius: 20, offset: const Offset(0,6))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: const Color(0xFFE74C3C).withOpacity(0.07),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              border: const Border(bottom: BorderSide(color: _border))),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal:10, vertical:5),
              decoration: BoxDecoration(color: const Color(0xFFE74C3C),
                  borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.bolt, color: Colors.white, size: 12),
                const SizedBox(width:4),
                Text(_t('FASTEST','تیز ترین','Fastest'),
                    style: const TextStyle(color: Colors.white,
                        fontSize: 10, fontWeight: FontWeight.w900)),
              ]),
            ),
            const SizedBox(width:10),
            Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_t('Private Vehicle','پرائیویٹ گاڑی','Private Vehicle'),
                  style: const TextStyle(color: Colors.white,
                      fontSize: 15, fontWeight: FontWeight.w800)),
              Text(_t('Bike / Car / Rickshaw','بائیک/کار/رکشہ','Bike/Car'),
                  style: const TextStyle(color: _grey, fontSize: 11)),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(isBike ? 'PKR 150' : 'PKR 400',
                  style: const TextStyle(color: Color(0xFFE74C3C),
                      fontSize: 20, fontWeight: FontWeight.w900)),
              Text(isBike ? '20–25 min' : '25–35 min',
                  style: const TextStyle(color: _grey, fontSize: 11)),
            ]),
          ]),
        ),
        // Toggle
        Padding(
          padding: const EdgeInsets.fromLTRB(16,14,16,0),
          child: Row(children: [
            _toggleBtn('Bike', Icons.motorcycle, isBike),
            const SizedBox(width:10),
            _toggleBtn('Car', Icons.directions_car, !isBike),
          ]),
        ),
        // Step
        Padding(
          padding: const EdgeInsets.fromLTRB(16,14,16,0),
          child: _stepRow(_Step(
            icon:  isBike ? Icons.motorcycle : Icons.directions_car,
            color: const Color(0xFFE74C3C),
            mode:  isBike
                ? _t('Bike / Motorcycle','موٹر سائیکل','Bike')
                : _t('Car / Ride','کار / رائیڈ','Car/Ride'),
            from:  widget.source.isNotEmpty ? widget.source : '—',
            to:    widget.destination.isNotEmpty ? widget.destination : '—',
            fareRs: isBike ? 150 : 400,
            timeMin: isBike ? 22 : 28,
          ), isLast: true),
        ),
        // Online note
        Padding(
          padding: const EdgeInsets.fromLTRB(16,10,16,0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal:12, vertical:8),
            decoration: BoxDecoration(
                color: const Color(0xFF0D0D0D),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF252525))),
            child: Row(children: [
              const Icon(Icons.info_outline,
                  color: Color(0xFF888888), size: 14),
              const SizedBox(width:8),
              Expanded(child: Text(
                _t('Booking coming soon — Uber/InDrive integration',
                    'بکنگ جلد آ رہی ہے — Uber/InDrive',
                    'Booking coming soon — Uber/InDrive'),
                style: const TextStyle(color: _grey, fontSize: 11),
              )),
            ]),
          ),
        ),
        // Rickshaw option
        Padding(
          padding: const EdgeInsets.fromLTRB(16,8,16,0),
          child: _toggleBtn('Rickshaw', Icons.electric_rickshaw,
              _fastMode == 'Rickshaw'),
        ),
        _startBtn(const Color(0xFFE74C3C),
            _t('VIEW OPTIONS','گاڑی منتخب کریں','Options Dekhein'), null),
      ]),
    );
  }

  Widget _toggleBtn(String label, IconData icon, bool selected) =>
      Expanded(child: GestureDetector(
        onTap: () => setState(() => _fastMode = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical:10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : const Color(0xFF252525),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected
                ? Colors.white : const Color(0xFF333333)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: selected ? Colors.black : Colors.white54,
                size: 18),
            const SizedBox(width:6),
            Text(label, style: TextStyle(
                color: selected ? Colors.black : Colors.white54,
                fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
        ),
      ));

  // ── Step row ──────────────────────────────────────────────────────
  Widget _stepRow(_Step s, {required bool isLast}) {
    final isFree = s.fareRs == 0;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width:44, child: Column(children: [
          Container(width:38, height:38,
              decoration: BoxDecoration(
                  color: s.color.withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: s.color.withOpacity(0.4))),
              child: Icon(s.icon, color: s.color, size: 18)),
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
                  Expanded(child: Text(s.mode, style: TextStyle(
                      color: s.color, fontSize: 13,
                      fontWeight: FontWeight.w700))),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal:8, vertical:2),
                    decoration: BoxDecoration(
                        color: (isFree
                            ? const Color(0xFF27AE60) : s.color)
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(isFree ? _t('FREE','مفت','Free')
                        : 'PKR ${s.fareRs}',
                        style: TextStyle(
                            color: isFree
                                ? const Color(0xFF27AE60) : s.color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
                ]),
                const SizedBox(height:4),
                Text('${s.from}  →  ${s.to}',
                    style: const TextStyle(color: Colors.white, fontSize:13)),
                const SizedBox(height:3),
                Row(children: [
                  const Icon(Icons.access_time,
                      color: _grey, size: 12),
                  const SizedBox(width:4),
                  Text('${s.timeMin} min',
                      style: const TextStyle(color: _grey, fontSize:11)),
                ]),
              ]),
        )),
      ]),
    );
  }

  // ── Summary row ───────────────────────────────────────────────────
  Widget _summaryRow(_RouteCard r) => Padding(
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
        _sumCell(Icons.format_list_numbered_outlined,
            '${r.steps.length} ${_t('steps','مراحل','steps')}',
            _t('Journey','سفر','Journey'), const Color(0xFF9B59B6)),
      ]),
    ),
  );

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

  // ── Start trip button ─────────────────────────────────────────────
  Widget _startBtn(Color color, String label, _RouteCard? r) => Padding(
    padding: const EdgeInsets.all(16),
    child: GestureDetector(
      onTap: () {
        if (r == null) return; // private — no booking yet
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => OurTripScreen(
            modeTitle: r.title,
            icons:     _stepEmojis(r.steps),
            price:     'PKR ${r.totalFare}',
            time:      r.timeStr,
            language:  widget.language,
          ),
        ));
      },
      child: Container(
        width: double.infinity, height: 50,
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: [color, color.withOpacity(0.7)]),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: color.withOpacity(0.35),
              blurRadius: 12, offset: const Offset(0,4))],
        ),
        alignment: Alignment.center,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.navigation_rounded, color: Colors.white, size: 18),
          const SizedBox(width:8),
          Text(label, style: const TextStyle(color: Colors.white,
              fontSize: 14, fontWeight: FontWeight.w800,
              letterSpacing: 0.8)),
        ]),
      ),
    ),
  );

  String _stepEmojis(List<_Step> steps) => steps.map((s) {
    if (s.icon == Icons.electric_rickshaw) return '🛺';
    if (s.icon == Icons.directions_bus_rounded) return '🚌';
    if (s.icon == Icons.train_rounded) return '🚆';
    if (s.icon == Icons.directions_bus_filled) return '🚍';
    if (s.icon == Icons.motorcycle) return '🏍️';
    if (s.icon == Icons.directions_car) return '🚗';
    if (s.icon == Icons.directions_walk) return '🚶';
    return '🚌';
  }).join(' + ');
}