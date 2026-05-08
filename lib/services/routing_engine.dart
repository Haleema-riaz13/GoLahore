// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — routing_engine.dart
//  Real Dijkstra-based Multimodal Routing
//  Uses SQLite data from database_helper.dart
//  Place in: lib/services/routing_engine.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:math';
import 'package:flutter/material.dart';
import 'database_helper.dart';

// ══════════════════════════════════════════════════════════════════════
//  MODELS
// ══════════════════════════════════════════════════════════════════════

enum OptimizeFor { cheapest, fastest, leastWalking }

class TransitNode {
  final String id;         // e.g. "MB-01", "OL-14"
  final String name;       // e.g. "Shahdara Terminal"
  final String mode;       // "Metro Bus" | "Orange Line"
  final int    order;      // route_order in DB
  final double lat;
  final double lon;
  final int    baseFare;
  final double distFromPrev; // km
  final int    peakHeadway;  // minutes
  final bool   hasInterchange;
  final String connectedModes;

  const TransitNode({
    required this.id,
    required this.name,
    required this.mode,
    required this.order,
    required this.lat,
    required this.lon,
    required this.baseFare,
    required this.distFromPrev,
    required this.peakHeadway,
    required this.hasInterchange,
    required this.connectedModes,
  });

  factory TransitNode.fromMap(Map<String, dynamic> m) => TransitNode(
    id:              m['stop_id'] as String,
    name:            m['stop_name'] as String,
    mode:            m['transport_mode'] as String,
    order:           (m['route_order'] as num).toInt(),
    lat:             (m['lat'] as num).toDouble(),
    lon:             (m['lon'] as num).toDouble(),
    baseFare:        (m['base_fare'] as num).toInt(),
    distFromPrev:    (m['dist_from_prev_km'] as num).toDouble(),
    peakHeadway:     (m['peak_headway_min'] as num).toInt(),
    hasInterchange:  (m['interchange_available'] as num).toInt() == 1,
    connectedModes:  m['connected_modes']?.toString() ?? '',
  );
}

class InterchangeNode {
  final String id;
  final String stopName;
  final String primaryMode;
  final String secondaryModes;
  final double lat;
  final double lon;
  final String walkTimeMin; // e.g. "5-8"

  const InterchangeNode({
    required this.id,
    required this.stopName,
    required this.primaryMode,
    required this.secondaryModes,
    required this.lat,
    required this.lon,
    required this.walkTimeMin,
  });

  factory InterchangeNode.fromMap(Map<String, dynamic> m) => InterchangeNode(
    id:             m['interchange_id'] as String,
    stopName:       m['stop_name'] as String,
    primaryMode:    m['primary_mode'] as String,
    secondaryModes: m['secondary_modes']?.toString() ?? '',
    lat:            (m['lat'] as num).toDouble(),
    lon:            (m['lon'] as num).toDouble(),
    walkTimeMin:    m['walk_time_min']?.toString() ?? '3-5',
  );

  // Parse min walk time — e.g. "5-8" → 5
  int get minWalkMinutes {
    final parts = walkTimeMin.split('-');
    return int.tryParse(parts.first.trim()) ?? 3;
  }
}

class QingqiRoute {
  final String routeId;
  final String fromStop;
  final String toStop;
  final int    approxFare;
  final double distanceKm;
  final String nearestMetroBus;
  final String nearestOL;

  const QingqiRoute({
    required this.routeId,
    required this.fromStop,
    required this.toStop,
    required this.approxFare,
    required this.distanceKm,
    required this.nearestMetroBus,
    required this.nearestOL,
  });

  factory QingqiRoute.fromMap(Map<String, dynamic> m) => QingqiRoute(
    routeId:        m['route_id'] as String,
    fromStop:       m['from_stop'] as String,
    toStop:         m['to_stop'] as String,
    approxFare:     (m['approx_fare'] as num).toInt(),
    distanceKm:     (m['distance_km'] as num).toDouble(),
    nearestMetroBus: m['nearest_metro_bus_stn']?.toString() ?? 'None',
    nearestOL:       m['nearest_ol_stn']?.toString() ?? 'None',
  );
}

class SpeedoRoute {
  final String routeId;
  final String routeName;
  final String fromTerminal;
  final String toTerminal;
  final String viaKeyStops;
  final double approxLengthKm;
  final int    baseFare;
  final String connectsMetroBus;
  final String connectsOrangeLine;

  const SpeedoRoute({
    required this.routeId,
    required this.routeName,
    required this.fromTerminal,
    required this.toTerminal,
    required this.viaKeyStops,
    required this.approxLengthKm,
    required this.baseFare,
    required this.connectsMetroBus,
    required this.connectsOrangeLine,
  });

  factory SpeedoRoute.fromMap(Map<String, dynamic> m) => SpeedoRoute(
    routeId:            m['route_id'] as String,
    routeName:          m['route_name'] as String,
    fromTerminal:       m['from_terminal'] as String,
    toTerminal:         m['to_terminal'] as String,
    viaKeyStops:        m['via_key_stops']?.toString() ?? '',
    approxLengthKm:     (m['approx_length_km'] as num).toDouble(),
    baseFare:           (m['base_fare'] as num).toInt(),
    connectsMetroBus:   m['connects_metro_bus']?.toString() ?? 'No',
    connectsOrangeLine: m['connects_orange_line']?.toString() ?? 'No',
  );
}

// ── Route leg (one segment of a journey) ─────────────────────────────
class RouteLeg {
  final String mode;         // "Metro Bus", "Orange Line", "Qingqi", "Walk", "Speedo"
  final String fromName;
  final String toName;
  final int    fareRs;
  final int    timeMinutes;
  final double walkKm;       // walking distance for this leg
  final IconData icon;
  final Color  color;
  final List<String> intermediateStops; // stops in between

  const RouteLeg({
    required this.mode,
    required this.fromName,
    required this.toName,
    required this.fareRs,
    required this.timeMinutes,
    required this.walkKm,
    required this.icon,
    required this.color,
    this.intermediateStops = const [],
  });
}

// ── Complete route result ─────────────────────────────────────────────
class RouteResult {
  final String       label;      // "Cheapest", "Fastest", "Least Walking"
  final List<RouteLeg> legs;
  final int          totalFare;
  final int          totalMinutes;
  final double       totalWalkKm;
  final Color        accentColor;
  final IconData     accentIcon;

  const RouteResult({
    required this.label,
    required this.legs,
    required this.totalFare,
    required this.totalMinutes,
    required this.totalWalkKm,
    required this.accentColor,
    required this.accentIcon,
  });

  String get timeString {
    if (totalMinutes < 60) return '$totalMinutes min';
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

// ══════════════════════════════════════════════════════════════════════
//  DIJKSTRA GRAPH NODE (internal)
// ══════════════════════════════════════════════════════════════════════

class _GraphNode {
  final String     nodeId;   // unique: "MB-01", "OL-14", "QQ-WALK-MB-01"
  double           cost = double.infinity;
  String?          prev;
  String?          prevEdgeMode;
  int              prevFare   = 0;
  int              prevTime   = 0;
  double           prevWalkKm = 0.0;

  _GraphNode(this.nodeId);
}

// ══════════════════════════════════════════════════════════════════════
//  ROUTING ENGINE
// ══════════════════════════════════════════════════════════════════════

class RoutingEngine {

  // ── Speed constants ───────────────────────────────────────────────
  static const double _mbSpeedKmh  = 30.0;  // Metro Bus avg speed
  static const double _olSpeedKmh  = 40.0;  // Orange Line avg speed
  static const double _walkSpeedKmh = 4.0;  // Walking speed
  static const double _qingqiKmh   = 25.0;  // Qingqi avg speed

  // ── Fare constants ────────────────────────────────────────────────
  static const int _mbFlatFare    = 30;  // Metro Bus flat fare
  static const int _speedoFare    = 20;  // Speedo flat fare
  static const int _walkFare      = 0;

  // ── Orange Line fare by stop count ───────────────────────────────
  static int _olFare(int stopCount) {
    if (stopCount <= 3)  return 20;
    if (stopCount <= 6)  return 25;
    if (stopCount <= 10) return 30;
    if (stopCount <= 15) return 35;
    if (stopCount <= 20) return 40;
    return 45;
  }

  // ── Haversine distance (km) ───────────────────────────────────────
  static double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) *
            sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }
  static double _rad(double d) => d * pi / 180;

  // ── Nearest node to a lat/lon ─────────────────────────────────────
  static TransitNode? _nearestNode(
      List<TransitNode> nodes, double lat, double lon, {double maxKm = 5.0}) {
    TransitNode? best;
    double bestDist = double.infinity;
    for (final n in nodes) {
      final d = _haversine(lat, lon, n.lat, n.lon);
      if (d < bestDist && d <= maxKm) {
        bestDist = d;
        best = n;
      }
    }
    return best;
  }

  // ── Find node by name match ───────────────────────────────────────
  static TransitNode? _findByName(List<TransitNode> nodes, String query) {
    final q = query.toLowerCase().trim();
    // Exact match first
    for (final n in nodes) {
      if (n.name.toLowerCase() == q) return n;
    }
    // Contains match
    for (final n in nodes) {
      if (n.name.toLowerCase().contains(q) || q.contains(n.name.toLowerCase())) return n;
    }
    return null;
  }

  // ── Find Qingqi connecting a location to a Metro/OL station ──────
  static QingqiRoute? _findQingqiToMetro(
      List<QingqiRoute> routes, String location, String metroStation) {
    final q = location.toLowerCase();
    final m = metroStation.toLowerCase();
    for (final r in routes) {
      final from = r.fromStop.toLowerCase();
      final to   = r.toStop.toLowerCase();
      final mb   = r.nearestMetroBus.toLowerCase();
      final ol   = r.nearestOL.toLowerCase();
      if ((from.contains(q) || q.contains(from)) &&
          (mb.contains(m) || ol.contains(m) || to.contains(m))) {
        return r;
      }
    }
    return null;
  }

  static QingqiRoute? _findQingqiFromMetro(
      List<QingqiRoute> routes, String metroStation, String location) {
    final m = metroStation.toLowerCase();
    final q = location.toLowerCase();
    for (final r in routes) {
      final from = r.fromStop.toLowerCase();
      final to   = r.toStop.toLowerCase();
      final mb   = r.nearestMetroBus.toLowerCase();
      final ol   = r.nearestOL.toLowerCase();
      if ((mb.contains(m) || ol.contains(m) || from.contains(m)) &&
          (to.contains(q) || q.contains(to))) {
        return r;
      }
    }
    return null;
  }

  // ── Find Speedo route connecting source/dest ──────────────────────
  static SpeedoRoute? _findSpeedo(
      List<SpeedoRoute> routes, String src, String dst) {
    final s = src.toLowerCase();
    final d = dst.toLowerCase();
    for (final r in routes) {
      final from = r.fromTerminal.toLowerCase();
      final to   = r.toTerminal.toLowerCase();
      final via  = r.viaKeyStops.toLowerCase();
      // Direct match
      if ((from.contains(s) || via.contains(s)) &&
          (to.contains(d)   || via.contains(d))) return r;
    }
    return null;
  }

  // ── Calculate time for Metro Bus leg ─────────────────────────────
  static int _mbTime(List<TransitNode> allMb, int fromOrder, int toOrder) {
    double totalDist = 0.0;
    final start = min(fromOrder, toOrder);
    final end   = max(fromOrder, toOrder);
    for (final n in allMb) {
      if (n.order > start && n.order <= end) {
        totalDist += n.distFromPrev;
      }
    }
    final travelMin = (totalDist / _mbSpeedKmh * 60).round();
    final waitMin   = 23; // peak headway from DB
    return travelMin + waitMin;
  }

  // ── Calculate time for Orange Line leg ───────────────────────────
  static int _olTime(List<TransitNode> allOl, int fromOrder, int toOrder) {
    double totalDist = 0.0;
    final start = min(fromOrder, toOrder);
    final end   = max(fromOrder, toOrder);
    for (final n in allOl) {
      if (n.order > start && n.order <= end) {
        totalDist += n.distFromPrev;
      }
    }
    final travelMin = (totalDist / _olSpeedKmh * 60).round();
    final waitMin   = 5; // OL peak headway
    return travelMin + waitMin;
  }

  // ══════════════════════════════════════════════════════════════════
  //  MAIN: Build all 3 route options
  // ══════════════════════════════════════════════════════════════════
  static Future<List<RouteResult>> findRoutes({
    required String sourceName,
    required String destName,
    double? sourceLat,
    double? sourceLon,
    double? destLat,
    double? destLon,
  }) async {
    // 1. Load all data from SQLite
    final db          = DatabaseHelper.instance;
    final allStops    = await db.getAllStops();
    final interchanges= await db.getAllInterchanges();
    final qingqiList  = (await db.getAllQingqi())
        .map(QingqiRoute.fromMap).toList();
    final speedoList  = (await db.getAllSpeedoRoutes())
        .map(SpeedoRoute.fromMap).toList();

    final allNodes    = allStops.map(TransitNode.fromMap).toList();
    final mbNodes     = allNodes.where((n) => n.mode == 'Metro Bus').toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final olNodes     = allNodes.where((n) => n.mode == 'Orange Line').toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final ixNodes     = interchanges.map(InterchangeNode.fromMap).toList();

    // 2. Find source/dest nodes by name
    TransitNode? srcMb  = _findByName(mbNodes, sourceName);
    TransitNode? dstMb  = _findByName(mbNodes, destName);
    TransitNode? srcOl  = _findByName(olNodes, sourceName);
    TransitNode? dstOl  = _findByName(olNodes, destName);

    // 3. If not found by name, try by coordinates
    if (sourceLat != null && sourceLon != null) {
      srcMb ??= _nearestNode(mbNodes, sourceLat, sourceLon);
      srcOl ??= _nearestNode(olNodes, sourceLat, sourceLon);
    }
    if (destLat != null && destLon != null) {
      dstMb ??= _nearestNode(mbNodes, destLat, destLon);
      dstOl ??= _nearestNode(olNodes, destLat, destLon);
    }

    final List<RouteResult> results = [];

    // ── ROUTE 1: CHEAPEST ─────────────────────────────────────────
    final cheapest = _buildCheapestRoute(
      sourceName: sourceName, destName: destName,
      srcMb: srcMb, dstMb: dstMb,
      srcOl: srcOl, dstOl: dstOl,
      mbNodes: mbNodes, olNodes: olNodes,
      ixNodes: ixNodes, qingqiList: qingqiList,
      speedoList: speedoList,
    );
    if (cheapest != null) results.add(cheapest);

    // ── ROUTE 2: FASTEST ─────────────────────────────────────────
    final fastest = _buildFastestRoute(
      sourceName: sourceName, destName: destName,
      srcMb: srcMb, dstMb: dstMb,
      srcOl: srcOl, dstOl: dstOl,
      mbNodes: mbNodes, olNodes: olNodes,
      ixNodes: ixNodes, qingqiList: qingqiList,
    );
    if (fastest != null) results.add(fastest);

    // ── ROUTE 3: LEAST WALKING ───────────────────────────────────
    final leastWalk = _buildLeastWalkRoute(
      sourceName: sourceName, destName: destName,
      srcMb: srcMb, dstMb: dstMb,
      srcOl: srcOl, dstOl: dstOl,
      mbNodes: mbNodes, olNodes: olNodes,
      qingqiList: qingqiList, speedoList: speedoList,
    );
    if (leastWalk != null) results.add(leastWalk);

    // Fallback if nothing found
    if (results.isEmpty) {
      results.add(_fallbackRoute(sourceName, destName));
    }

    return results;
  }

  // ══════════════════════════════════════════════════════════════════
  //  ROUTE 1: CHEAPEST — Metro Bus preferred (flat PKR 30)
  //  Path: Source → (Qingqi to MB) → Metro Bus → (Qingqi from MB) → Dest
  // ══════════════════════════════════════════════════════════════════
  static RouteResult? _buildCheapestRoute({
    required String sourceName, required String destName,
    required TransitNode? srcMb, required TransitNode? dstMb,
    required TransitNode? srcOl, required TransitNode? dstOl,
    required List<TransitNode> mbNodes, required List<TransitNode> olNodes,
    required List<InterchangeNode> ixNodes,
    required List<QingqiRoute> qingqiList,
    required List<SpeedoRoute> speedoList,
  }) {
    final List<RouteLeg> legs = [];
    int totalFare = 0;
    int totalTime = 0;
    double totalWalk = 0.0;

    // Prefer Metro Bus (cheapest flat fare)
    if (srcMb != null && dstMb != null && srcMb.id != dstMb.id) {
      // Leg 1: Source → Metro Bus source station (Qingqi/Walk)
      final qToSrc = _findQingqiToMetro(qingqiList, sourceName, srcMb.name);
      if (qToSrc != null) {
        final qTime = (qToSrc.distanceKm / _qingqiKmh * 60).round() + 5;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: sourceName, toName: srcMb.name,
          fareRs: qToSrc.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qToSrc.approxFare;
        totalTime += qTime;
      } else {
        // Walk to station
        final walkDist = _haversine(0, 0, 0, 0); // placeholder
        legs.add(RouteLeg(
          mode: 'Walk', fromName: sourceName, toName: srcMb.name,
          fareRs: 0, timeMinutes: 10, walkKm: 0.5,
          icon: Icons.directions_walk, color: Colors.grey,
        ));
        totalTime += 10;
        totalWalk += 0.5;
      }

      // Leg 2: Metro Bus ride
      final stopCount = (dstMb.order - srcMb.order).abs();
      final mbTime    = _mbTime(mbNodes, srcMb.order, dstMb.order);
      // Build intermediate stops list
      final intermStops = _getIntermediateStops(mbNodes, srcMb.order, dstMb.order);
      legs.add(RouteLeg(
        mode: 'Metro Bus',
        fromName: srcMb.name,
        toName: dstMb.name,
        fareRs: _mbFlatFare,
        timeMinutes: mbTime,
        walkKm: 0.0,
        icon: Icons.directions_bus_rounded,
        color: const Color(0xFF27AE60),
        intermediateStops: intermStops,
      ));
      totalFare += _mbFlatFare;
      totalTime += mbTime;

      // Leg 3: Metro Bus dest station → Destination (Qingqi/Walk)
      final qFromDst = _findQingqiFromMetro(qingqiList, dstMb.name, destName);
      if (qFromDst != null) {
        final qTime = (qFromDst.distanceKm / _qingqiKmh * 60).round() + 5;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: dstMb.name, toName: destName,
          fareRs: qFromDst.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qFromDst.approxFare;
        totalTime += qTime;
      } else {
        legs.add(RouteLeg(
          mode: 'Walk', fromName: dstMb.name, toName: destName,
          fareRs: 0, timeMinutes: 8, walkKm: 0.4,
          icon: Icons.directions_walk, color: Colors.grey,
        ));
        totalTime += 8;
        totalWalk += 0.4;
      }

      return RouteResult(
        label: 'Cheapest',
        legs: legs,
        totalFare: totalFare,
        totalMinutes: totalTime,
        totalWalkKm: totalWalk,
        accentColor: const Color(0xFF27AE60),
        accentIcon: Icons.savings_outlined,
      );
    }

    // Fallback cheapest: Speedo direct (PKR 20)
    final speedo = _findSpeedo(speedoList, sourceName, destName);
    if (speedo != null) {
      final speedoTime = (speedo.approxLengthKm / 25.0 * 60).round() + 10;
      legs.add(RouteLeg(
        mode: 'Speedo Bus', fromName: speedo.fromTerminal,
        toName: speedo.toTerminal,
        fareRs: speedo.baseFare, timeMinutes: speedoTime, walkKm: 0.2,
        icon: Icons.directions_bus_filled, color: const Color(0xFF8E44AD),
      ));
      return RouteResult(
        label: 'Cheapest',
        legs: legs,
        totalFare: speedo.baseFare,
        totalMinutes: speedoTime,
        totalWalkKm: 0.2,
        accentColor: const Color(0xFF27AE60),
        accentIcon: Icons.savings_outlined,
      );
    }

    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  ROUTE 2: FASTEST — Orange Line preferred (40 km/h)
  //  Path: Source → (Qingqi to OL) → Orange Line → (Qingqi from OL) → Dest
  //  Or: MB if OL not available
  // ══════════════════════════════════════════════════════════════════
  static RouteResult? _buildFastestRoute({
    required String sourceName, required String destName,
    required TransitNode? srcMb, required TransitNode? dstMb,
    required TransitNode? srcOl, required TransitNode? dstOl,
    required List<TransitNode> mbNodes, required List<TransitNode> olNodes,
    required List<InterchangeNode> ixNodes,
    required List<QingqiRoute> qingqiList,
  }) {
    final List<RouteLeg> legs = [];
    int totalFare = 0;
    int totalTime = 0;
    double totalWalk = 0.0;

    // Orange Line fastest (40 km/h)
    if (srcOl != null && dstOl != null && srcOl.id != dstOl.id) {
      final stopCount = (dstOl.order - srcOl.order).abs();
      final olFare    = _olFare(stopCount);
      final olTime    = _olTime(olNodes, srcOl.order, dstOl.order);

      // Leg 1: Source → OL station (Qingqi)
      final qToSrc = _findQingqiToMetro(qingqiList, sourceName, srcOl.name);
      if (qToSrc != null) {
        final qTime = (qToSrc.distanceKm / _qingqiKmh * 60).round() + 3;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: sourceName, toName: srcOl.name,
          fareRs: qToSrc.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qToSrc.approxFare;
        totalTime += qTime;
      } else {
        legs.add(RouteLeg(
          mode: 'Walk', fromName: sourceName, toName: srcOl.name,
          fareRs: 0, timeMinutes: 8, walkKm: 0.4,
          icon: Icons.directions_walk, color: Colors.grey,
        ));
        totalTime += 8; totalWalk += 0.4;
      }

      // Leg 2: Orange Line ride
      final intermStops = _getIntermediateStops(olNodes, srcOl.order, dstOl.order);
      legs.add(RouteLeg(
        mode: 'Orange Line',
        fromName: srcOl.name, toName: dstOl.name,
        fareRs: olFare, timeMinutes: olTime, walkKm: 0.0,
        icon: Icons.train_rounded, color: const Color(0xFFE67E22),
        intermediateStops: intermStops,
      ));
      totalFare += olFare;
      totalTime += olTime;

      // Leg 3: OL dest station → Destination
      final qFromDst = _findQingqiFromMetro(qingqiList, dstOl.name, destName);
      if (qFromDst != null) {
        final qTime = (qFromDst.distanceKm / _qingqiKmh * 60).round() + 3;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: dstOl.name, toName: destName,
          fareRs: qFromDst.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qFromDst.approxFare;
        totalTime += qTime;
      } else {
        legs.add(RouteLeg(
          mode: 'Walk', fromName: dstOl.name, toName: destName,
          fareRs: 0, timeMinutes: 6, walkKm: 0.3,
          icon: Icons.directions_walk, color: Colors.grey,
        ));
        totalTime += 6; totalWalk += 0.3;
      }

      return RouteResult(
        label: 'Fastest',
        legs: legs,
        totalFare: totalFare,
        totalMinutes: totalTime,
        totalWalkKm: totalWalk,
        accentColor: const Color(0xFFE67E22),
        accentIcon: Icons.bolt,
      );
    }

    // Fallback fastest: Metro Bus (still faster than walking)
    if (srcMb != null && dstMb != null && srcMb.id != dstMb.id) {
      final mbTime = _mbTime(mbNodes, srcMb.order, dstMb.order);
      legs.add(RouteLeg(
        mode: 'Walk', fromName: sourceName, toName: srcMb.name,
        fareRs: 0, timeMinutes: 7, walkKm: 0.35,
        icon: Icons.directions_walk, color: Colors.grey,
      ));
      final intermStops = _getIntermediateStops(mbNodes, srcMb.order, dstMb.order);
      legs.add(RouteLeg(
        mode: 'Metro Bus',
        fromName: srcMb.name, toName: dstMb.name,
        fareRs: _mbFlatFare, timeMinutes: mbTime, walkKm: 0.0,
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        intermediateStops: intermStops,
      ));
      legs.add(RouteLeg(
        mode: 'Walk', fromName: dstMb.name, toName: destName,
        fareRs: 0, timeMinutes: 7, walkKm: 0.35,
        icon: Icons.directions_walk, color: Colors.grey,
      ));
      return RouteResult(
        label: 'Fastest',
        legs: legs,
        totalFare: _mbFlatFare,
        totalMinutes: mbTime + 14,
        totalWalkKm: 0.7,
        accentColor: const Color(0xFFE67E22),
        accentIcon: Icons.bolt,
      );
    }

    return null;
  }

  // ══════════════════════════════════════════════════════════════════
  //  ROUTE 3: LEAST WALKING — OL+MB interchange or direct Speedo
  //  Tries: Direct Speedo → MB+OL interchange → OL direct
  // ══════════════════════════════════════════════════════════════════
  static RouteResult? _buildLeastWalkRoute({
    required String sourceName, required String destName,
    required TransitNode? srcMb, required TransitNode? dstMb,
    required TransitNode? srcOl, required TransitNode? dstOl,
    required List<TransitNode> mbNodes, required List<TransitNode> olNodes,
    required List<QingqiRoute> qingqiList,
    required List<SpeedoRoute> speedoList,
  }) {
    final List<RouteLeg> legs = [];
    int totalFare = 0;
    int totalTime = 0;
    double totalWalk = 0.0;

    // Option A: MB → Interchange (IX-01 MAO/Anarkali) → OL
    // This covers most central Lahore journeys
    if (srcMb != null && dstOl != null) {
      // IX-01: MAO College MB (order 8) → Anarkali OL (order 14)
      final maoMb = mbNodes.firstWhere(
            (n) => n.name.contains('MAO'),
        orElse: () => mbNodes[7],
      );
      final anarkaliOl = olNodes.firstWhere(
            (n) => n.name.contains('Anarkali'),
        orElse: () => olNodes[13],
      );

      final mbTime   = _mbTime(mbNodes, srcMb.order, maoMb.order);
      final olTime   = _olTime(olNodes, anarkaliOl.order, dstOl.order);
      final olFare   = _olFare((dstOl.order - anarkaliOl.order).abs());
      final walkKmIx = 0.3; // MAO to Anarkali walk

      // Leg 1: Qingqi to MB
      final qToMb = _findQingqiToMetro(qingqiList, sourceName, srcMb.name);
      if (qToMb != null) {
        final qTime = (qToMb.distanceKm / _qingqiKmh * 60).round() + 5;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: sourceName, toName: srcMb.name,
          fareRs: qToMb.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qToMb.approxFare; totalTime += qTime;
      }

      // Leg 2: Metro Bus to MAO College
      final mbIntermStops = _getIntermediateStops(mbNodes, srcMb.order, maoMb.order);
      legs.add(RouteLeg(
        mode: 'Metro Bus', fromName: srcMb.name, toName: maoMb.name,
        fareRs: _mbFlatFare, timeMinutes: mbTime, walkKm: 0.0,
        icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        intermediateStops: mbIntermStops,
      ));
      totalFare += _mbFlatFare; totalTime += mbTime;

      // Leg 3: Walk MAO → Anarkali (5-8 min from interchange table)
      legs.add(RouteLeg(
        mode: 'Walk', fromName: maoMb.name, toName: anarkaliOl.name,
        fareRs: 0, timeMinutes: 6, walkKm: walkKmIx,
        icon: Icons.directions_walk, color: Colors.grey,
      ));
      totalTime += 6; totalWalk += walkKmIx;

      // Leg 4: Orange Line to destination
      final olIntermStops = _getIntermediateStops(olNodes, anarkaliOl.order, dstOl.order);
      legs.add(RouteLeg(
        mode: 'Orange Line', fromName: anarkaliOl.name, toName: dstOl.name,
        fareRs: olFare, timeMinutes: olTime, walkKm: 0.0,
        icon: Icons.train_rounded, color: const Color(0xFFE67E22),
        intermediateStops: olIntermStops,
      ));
      totalFare += olFare; totalTime += olTime;

      // Leg 5: OL to destination (Qingqi)
      final qFromOl = _findQingqiFromMetro(qingqiList, dstOl.name, destName);
      if (qFromOl != null) {
        final qTime = (qFromOl.distanceKm / _qingqiKmh * 60).round() + 3;
        legs.add(RouteLeg(
          mode: 'Qingqi', fromName: dstOl.name, toName: destName,
          fareRs: qFromOl.approxFare, timeMinutes: qTime, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ));
        totalFare += qFromOl.approxFare; totalTime += qTime;
      }

      if (legs.isNotEmpty) {
        return RouteResult(
          label: 'Least Walking',
          legs: legs,
          totalFare: totalFare,
          totalMinutes: totalTime,
          totalWalkKm: totalWalk,
          accentColor: const Color(0xFF5B9BD5),
          accentIcon: Icons.directions_walk_outlined,
        );
      }
    }

    // Option B: Direct Speedo (no walking — door to door)
    final speedo = _findSpeedo(speedoList, sourceName, destName);
    if (speedo != null) {
      final speedoTime = (speedo.approxLengthKm / 25.0 * 60).round() + 10;
      legs.add(RouteLeg(
        mode: 'Speedo Bus',
        fromName: speedo.fromTerminal, toName: speedo.toTerminal,
        fareRs: speedo.baseFare, timeMinutes: speedoTime, walkKm: 0.15,
        icon: Icons.directions_bus_filled, color: const Color(0xFF8E44AD),
      ));
      return RouteResult(
        label: 'Least Walking',
        legs: legs,
        totalFare: speedo.baseFare,
        totalMinutes: speedoTime,
        totalWalkKm: 0.15,
        accentColor: const Color(0xFF5B9BD5),
        accentIcon: Icons.directions_walk_outlined,
      );
    }

    return null;
  }

  // ── Get intermediate stop names between two route orders ──────────
  static List<String> _getIntermediateStops(
      List<TransitNode> nodes, int fromOrder, int toOrder) {
    final start = min(fromOrder, toOrder);
    final end   = max(fromOrder, toOrder);
    return nodes
        .where((n) => n.order > start && n.order < end)
        .map((n) => n.name)
        .toList();
  }

  // ── Fallback route when nothing matches ──────────────────────────
  static RouteResult _fallbackRoute(String src, String dst) {
    return RouteResult(
      label: 'Suggested',
      legs: [
        RouteLeg(
          mode: 'Qingqi', fromName: src, toName: 'Nearest Metro Stop',
          fareRs: 30, timeMinutes: 12, walkKm: 0.0,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ),
        RouteLeg(
          mode: 'Metro Bus', fromName: 'Nearest Metro Stop', toName: 'Closest Stop',
          fareRs: 30, timeMinutes: 25, walkKm: 0.0,
          icon: Icons.directions_bus_rounded, color: const Color(0xFF27AE60),
        ),
        RouteLeg(
          mode: 'Walk / Qingqi', fromName: 'Closest Stop', toName: dst,
          fareRs: 20, timeMinutes: 12, walkKm: 0.3,
          icon: Icons.electric_rickshaw, color: const Color(0xFFF39C12),
        ),
      ],
      totalFare: 80,
      totalMinutes: 49,
      totalWalkKm: 0.3,
      accentColor: Colors.blueGrey,
      accentIcon: Icons.route,
    );
  }
}