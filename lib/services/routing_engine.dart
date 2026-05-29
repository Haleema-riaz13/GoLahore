// ════════════════════════════════════════════════════════════════════════
//  GoLahore — routing_engine.dart
//  Strong Offline Lahore Multimodal Routing Engine
//  Place in: lib/services/routing_engine.dart
//
//  Updated May 2026:
//    • PMA-aligned fares: Metro Bus Rs.30, Speedo/Feeder single journey Rs.20
//    • Orange Line distance-based fare up to Rs.45
//    • Lahore-wide offline coverage using nearest public stop + last-mile connector
//    • Metro Bus + Orange Line + Speedo + Qingqi/Van + Electric Bus + Feeder Bus
//    • Better fuzzy matching, aliases, interchanges, same-route Electric Bus support
//    • Always returns useful route options instead of a fake/static route
// ════════════════════════════════════════════════════════════════════════

import 'dart:math';
import 'package:flutter/material.dart';
import 'database_helper.dart';

enum OptimizeFor { cheapest, fastest, leastWalking, weather }

// ─────────────────────────────────────────────────────────────────────
//  DATA MODELS
// ─────────────────────────────────────────────────────────────────────

class TransitNode {
  final String id;
  final String name;
  final String mode;
  final int order;
  final double lat;
  final double lon;
  final int baseFare;
  final double distFromPrev;
  final int headwayMin;
  final bool hasInterchange;
  final String connectedModes;
  final String aliases;

  const TransitNode({
    required this.id,
    required this.name,
    required this.mode,
    required this.order,
    required this.lat,
    required this.lon,
    required this.baseFare,
    required this.distFromPrev,
    required this.headwayMin,
    required this.hasInterchange,
    required this.connectedModes,
    this.aliases = '',
  });

  factory TransitNode.fromMap(Map<String, dynamic> m) => TransitNode(
    id: m['stop_id']?.toString() ?? '',
    name: m['stop_name']?.toString() ?? '',
    mode: m['transport_mode']?.toString() ?? '',
    order: _asInt(m['route_order']),
    lat: _asDouble(m['lat']),
    lon: _asDouble(m['lon']),
    baseFare: _asInt(m['base_fare'] ?? m['base_fare_pkr']),
    distFromPrev: _asDouble(m['dist_from_prev_km']),
    headwayMin: _asInt(m['headway_min'], fallback: 8),
    hasInterchange: _asBool(m['interchange_available']),
    connectedModes: m['connected_modes']?.toString() ?? '',
    aliases: m['notes_aliases']?.toString() ?? '',
  );
}

class InterchangeNode {
  final String id;
  final String stopName;
  final String primaryMode;
  final String secondaryModes;
  final double lat;
  final double lon;
  final String walkTimeMin;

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
    id: m['interchange_id']?.toString() ?? '',
    stopName: m['stop_name']?.toString() ?? '',
    primaryMode: m['primary_mode']?.toString() ?? '',
    secondaryModes: m['secondary_modes']?.toString() ?? '',
    lat: _asDouble(m['lat']),
    lon: _asDouble(m['lon']),
    walkTimeMin: m['walk_time_min']?.toString() ?? '5',
  );

  int get minWalkMinutes {
    final onlyNumber = RegExp(r'\d+').firstMatch(walkTimeMin)?.group(0);
    return int.tryParse(onlyNumber ?? '') ?? 5;
  }
}

class QingqiRoute {
  final String routeId;
  final String fromStop;
  final String toStop;
  final String viaLandmarks;
  final int approxFare;
  final double distanceKm;
  final String nearestMetroBus;
  final String nearestOL;
  final bool isCovered;

  const QingqiRoute({
    required this.routeId,
    required this.fromStop,
    required this.toStop,
    required this.viaLandmarks,
    required this.approxFare,
    required this.distanceKm,
    required this.nearestMetroBus,
    required this.nearestOL,
    required this.isCovered,
  });

  factory QingqiRoute.fromMap(Map<String, dynamic> m) => QingqiRoute(
    routeId: m['route_id']?.toString() ?? '',
    fromStop: m['from_stop']?.toString() ?? '',
    toStop: m['to_stop']?.toString() ?? '',
    viaLandmarks: m['via_landmarks']?.toString() ?? '',
    approxFare: _asInt(m['approx_fare'], fallback: 30),
    distanceKm: _asDouble(m['distance_km'], fallback: 2.0),
    nearestMetroBus: (m['nearest_metro_bus_stn'] ?? m['nearest_metro_bus_station'])?.toString() ?? '',
    nearestOL: (m['nearest_ol_stn'] ?? m['nearest_orange_line_station'])?.toString() ?? '',
    isCovered: _asBool(m['is_covered']),
  );
}

class ElectricBusStop {
  final String id;
  final String name;
  final String routeId;
  final String routeName;
  final int order;
  final double lat;
  final double lon;
  final int baseFare;
  final double distFromPrev;
  final int headwayMin;
  final bool hasInterchange;
  final String connectedModes;
  final String aliases;

  const ElectricBusStop({
    required this.id,
    required this.name,
    required this.routeId,
    required this.routeName,
    required this.order,
    required this.lat,
    required this.lon,
    required this.baseFare,
    required this.distFromPrev,
    required this.headwayMin,
    required this.hasInterchange,
    required this.connectedModes,
    this.aliases = '',
  });

  factory ElectricBusStop.fromMap(Map<String, dynamic> m) => ElectricBusStop(
    id: m['stop_id']?.toString() ?? '',
    name: m['stop_name']?.toString() ?? '',
    routeId: m['route_id']?.toString() ?? '',
    routeName: m['route_name']?.toString() ?? '',
    order: _asInt(m['route_order']),
    lat: _asDouble(m['lat']),
    lon: _asDouble(m['lon']),
    baseFare: _asInt(m['base_fare'] ?? m['base_fare_pkr'], fallback: 50),
    distFromPrev: _asDouble(m['dist_from_prev_km']),
    headwayMin: _asInt(m['headway_min'], fallback: 20),
    hasInterchange: _asBool(m['interchange_available']),
    connectedModes: m['connected_modes']?.toString() ?? '',
    aliases: m['notes_aliases']?.toString() ?? '',
  );
}

class SpeedoRoute {
  final String routeId;
  final String routeName;
  final String fromTerminal;
  final String toTerminal;
  final String viaKeyStops;
  final double approxLengthKm;
  final int baseFare;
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
    routeId: m['route_id']?.toString() ?? '',
    routeName: m['route_name']?.toString() ?? '',
    fromTerminal: m['from_terminal']?.toString() ?? '',
    toTerminal: m['to_terminal']?.toString() ?? '',
    viaKeyStops: m['via_key_stops']?.toString() ?? '',
    approxLengthKm: _asDouble(m['approx_length_km']),
    baseFare: _asInt(m['base_fare'] ?? m['base_fare_pkr'], fallback: 20),
    connectsMetroBus: m['connects_metro_bus']?.toString() ?? 'No',
    connectsOrangeLine: m['connects_orange_line']?.toString() ?? 'No',
  );
}

class FeederRoute {
  final String id;
  final String routeName;
  final String fromTerminal;
  final String toTerminal;
  final String viaKeyStops;
  final double lengthKm;
  final int baseFare;
  final int headwayMin;
  final String connectsMetroBus;
  final String connectsOrangeLine;
  final String connectsElectricBus;

  const FeederRoute({
    required this.id,
    required this.routeName,
    required this.fromTerminal,
    required this.toTerminal,
    required this.viaKeyStops,
    required this.lengthKm,
    required this.baseFare,
    required this.headwayMin,
    required this.connectsMetroBus,
    required this.connectsOrangeLine,
    required this.connectsElectricBus,
  });

  factory FeederRoute.fromMap(Map<String, dynamic> m) => FeederRoute(
    id: m['route_id']?.toString() ?? '',
    routeName: m['route_name']?.toString() ?? '',
    fromTerminal: m['from_terminal']?.toString() ?? '',
    toTerminal: m['to_terminal']?.toString() ?? '',
    viaKeyStops: m['via_key_stops']?.toString() ?? '',
    lengthKm: _asDouble(m['approx_length_km']),
    baseFare: _asInt(m['base_fare'] ?? m['base_fare_pkr'], fallback: 20),
    headwayMin: _asInt(m['headway_min'], fallback: 20),
    connectsMetroBus: m['connects_metro_bus']?.toString() ?? 'No',
    connectsOrangeLine: m['connects_orange_line']?.toString() ?? 'No',
    connectsElectricBus: m['connects_electric_bus']?.toString() ?? 'No',
  );
}

class RouteLeg {
  final String mode;
  final String fromName;
  final String toName;
  final int fareRs;
  final int timeMinutes;
  final double walkKm;
  final IconData icon;
  final Color color;
  final List<String> intermediateStops;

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

class RouteResult {
  final String label;
  final List<RouteLeg> legs;
  final int totalFare;
  final int totalMinutes;
  final double totalWalkKm;
  final Color accentColor;
  final IconData accentIcon;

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

// ─────────────────────────────────────────────────────────────────────
//  ROUTING ENGINE
// ─────────────────────────────────────────────────────────────────────

class RoutingEngine {
  static const double _metroBusKmh = 30.0;
  static const double _orangeLineKmh = 40.0;
  static const double _electricBusKmh = 25.0;
  static const double _speedoKmh = 25.0;
  static const double _feederKmh = 23.0;
  static const double _qingqiKmh = 22.0;
  static const double _rickshawKmh = 24.0;
  static const double _walkKmh = 4.0;

  static const int _metroFare = 30;
  static const int _speedoFare = 20;
  static const int _feederFare = 20;
  static const int _electricFareFallback = 50;

  static Future<List<RouteResult>> findRoutes({
    required String sourceName,
    required String destName,
    double? sourceLat,
    double? sourceLon,
    double? destLat,
    double? destLon,
    bool weatherMode = false,
    bool safetyMode = false,
    bool nightMode = false,
  }) async {
    final db = DatabaseHelper.instance;

    final allStops = (await db.getAllStops()).map(TransitNode.fromMap).toList();
    final mbNodes = allStops.where((n) => _same(n.mode, 'Metro Bus')).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final olNodes = allStops.where((n) => _same(n.mode, 'Orange Line')).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    final ebNodes = (await db.getAllElectricBusStops()).map(ElectricBusStop.fromMap).toList()
      ..sort((a, b) {
        final r = a.routeId.compareTo(b.routeId);
        if (r != 0) return r;
        return a.order.compareTo(b.order);
      });

    final qingqiList = (weatherMode ? await db.getCoveredQingqi() : await db.getAllQingqi())
        .map(QingqiRoute.fromMap)
        .toList();
    final speedoList = (await db.getAllSpeedoRoutes()).map(SpeedoRoute.fromMap).toList();
    final feederList = (await db.getAllFeederRoutes()).map(FeederRoute.fromMap).toList();
    final ixList = (await db.getAllInterchanges()).map(InterchangeNode.fromMap).toList();

    final ctx = _Ctx(
      sourceName: sourceName,
      destName: destName,
      sourceLat: sourceLat,
      sourceLon: sourceLon,
      destLat: destLat,
      destLon: destLon,
      mbNodes: mbNodes,
      olNodes: olNodes,
      ebNodes: ebNodes,
      qingqiList: qingqiList,
      speedoList: speedoList,
      feederList: feederList,
      ixList: ixList,
    );

    final options = <RouteResult?>[
      _directQingqi(ctx, 'Local Direct'),
      _directSpeedo(ctx, 'Speedo Direct'),
      _directFeeder(ctx, 'Feeder Direct'),
      _directPublic(ctx, 'Direct Public'),
      _metroOrangeInterchange(ctx, 'Best Public'),
      _electricToTrunk(ctx, 'Electric + Public'),
      _lahoreWidePublic(ctx, 'Cheapest'),
      _lahoreWidePublic(ctx, 'Fastest', fastest: true),
      _lahoreWidePublic(ctx, 'Least Walking', leastWalking: true),
      if (weatherMode) _weatherSafeRoute(ctx),
    ].whereType<RouteResult>().toList();

    var cleaned = _dedupe(options);

    if (safetyMode) {
      cleaned = await _applySafetyModeFilter(
        cleaned,
        night: nightMode || _isAutoNightMode(),
      );
    }

    cleaned.sort((a, b) {
      final scoreA = a.totalFare * 3 + a.totalMinutes + (a.totalWalkKm * 20).round();
      final scoreB = b.totalFare * 3 + b.totalMinutes + (b.totalWalkKm * 20).round();
      return scoreA.compareTo(scoreB);
    });

    if (cleaned.isEmpty) {
      return [_smartLastMileFallback(ctx, 'Suggested')];
    }

    // Real app screens usually expect 3 cards. Keep the best 3, and if only
    // one/two matched, fill with safe Lahore-wide connector options.
    while (cleaned.length < 3) {
      final filler = _smartLastMileFallback(
        ctx,
        cleaned.length == 1 ? 'Fastest' : 'Least Walking',
        preferPrivate: cleaned.length == 2,
      );
      if (_isDuplicate(cleaned, filler)) break;
      cleaned.add(filler);
    }

    return cleaned.take(3).toList();
  }

  // ───────────────────────────────────────────────────────────────────
  //  ROUTE BUILDERS
  // ───────────────────────────────────────────────────────────────────

  static RouteResult? _directPublic(_Ctx c, String label) {
    final mbSrc = _resolveTransit(c.mbNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 12);
    final mbDst = _resolveTransit(c.mbNodes, c.destName, c.destLat, c.destLon, maxKm: 12);
    final olSrc = _resolveTransit(c.olNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 12);
    final olDst = _resolveTransit(c.olNodes, c.destName, c.destLat, c.destLon, maxKm: 12);
    final ebSrc = _resolveEb(c.ebNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 12);
    final ebDst = _resolveEb(c.ebNodes, c.destName, c.destLat, c.destLon, maxKm: 12);

    final candidates = <RouteResult>[];

    if (mbSrc != null && mbDst != null && mbSrc.id != mbDst.id) {
      candidates.add(_fromSingleTransitLine(
        label: label,
        sourceName: c.sourceName,
        destName: c.destName,
        sourceLat: c.sourceLat,
        sourceLon: c.sourceLon,
        destLat: c.destLat,
        destLon: c.destLon,
        nodes: c.mbNodes,
        src: mbSrc,
        dst: mbDst,
        mode: 'Metro Bus',
        fare: _metroFare,
        speedKmh: _metroBusKmh,
        icon: Icons.directions_bus_rounded,
        color: const Color(0xFF27AE60),
        accentIcon: Icons.route,
        accentColor: const Color(0xFF27AE60),
      ));
    }

    if (olSrc != null && olDst != null && olSrc.id != olDst.id) {
      final stopGap = (olDst.order - olSrc.order).abs();
      candidates.add(_fromSingleTransitLine(
        label: label,
        sourceName: c.sourceName,
        destName: c.destName,
        sourceLat: c.sourceLat,
        sourceLon: c.sourceLon,
        destLat: c.destLat,
        destLon: c.destLon,
        nodes: c.olNodes,
        src: olSrc,
        dst: olDst,
        mode: 'Orange Line',
        fare: _orangeFareByStops(stopGap),
        speedKmh: _orangeLineKmh,
        icon: Icons.train_rounded,
        color: const Color(0xFFE67E22),
        accentIcon: Icons.train_rounded,
        accentColor: const Color(0xFFE67E22),
      ));
    }

    if (ebSrc != null && ebDst != null && ebSrc.routeId == ebDst.routeId && ebSrc.id != ebDst.id) {
      candidates.add(_fromElectricLine(c, ebSrc, ebDst, label));
    }

    return _best(candidates);
  }

  static RouteResult? _metroOrangeInterchange(_Ctx c, String label) {
    final mbSrc = _resolveTransit(c.mbNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 15);
    final mbDst = _resolveTransit(c.mbNodes, c.destName, c.destLat, c.destLon, maxKm: 15);
    final olSrc = _resolveTransit(c.olNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 15);
    final olDst = _resolveTransit(c.olNodes, c.destName, c.destLat, c.destLon, maxKm: 15);

    final mao = _findTransit(c.mbNodes, 'MAO College') ?? _nearestTransit(c.mbNodes, 31.5772, 74.3235);
    final anarkali = _findTransit(c.olNodes, 'Anarkali') ?? _nearestTransit(c.olNodes, 31.5772, 74.3235);

    final candidates = <RouteResult>[];

    if (mbSrc != null && olDst != null && mao != null && anarkali != null) {
      candidates.add(_combineTransit(
        label: label,
        sourceName: c.sourceName,
        destName: c.destName,
        firstNodes: c.mbNodes,
        secondNodes: c.olNodes,
        firstSrc: mbSrc,
        firstDst: mao,
        secondSrc: anarkali,
        secondDst: olDst,
        firstMode: 'Metro Bus',
        secondMode: 'Orange Line',
        firstFare: _metroFare,
        secondFare: _orangeFareByStops((olDst.order - anarkali.order).abs()),
        firstSpeed: _metroBusKmh,
        secondSpeed: _orangeLineKmh,
        firstIcon: Icons.directions_bus_rounded,
        secondIcon: Icons.train_rounded,
        firstColor: const Color(0xFF27AE60),
        secondColor: const Color(0xFFE67E22),
      ));
    }

    if (olSrc != null && mbDst != null && mao != null && anarkali != null) {
      candidates.add(_combineTransit(
        label: label,
        sourceName: c.sourceName,
        destName: c.destName,
        firstNodes: c.olNodes,
        secondNodes: c.mbNodes,
        firstSrc: olSrc,
        firstDst: anarkali,
        secondSrc: mao,
        secondDst: mbDst,
        firstMode: 'Orange Line',
        secondMode: 'Metro Bus',
        firstFare: _orangeFareByStops((anarkali.order - olSrc.order).abs()),
        secondFare: _metroFare,
        firstSpeed: _orangeLineKmh,
        secondSpeed: _metroBusKmh,
        firstIcon: Icons.train_rounded,
        secondIcon: Icons.directions_bus_rounded,
        firstColor: const Color(0xFFE67E22),
        secondColor: const Color(0xFF27AE60),
      ));
    }

    return _best(candidates);
  }

  static RouteResult? _electricToTrunk(_Ctx c, String label) {
    final ebSrc = _resolveEb(c.ebNodes, c.sourceName, c.sourceLat, c.sourceLon, maxKm: 14);
    final ebDst = _resolveEb(c.ebNodes, c.destName, c.destLat, c.destLon, maxKm: 14);
    if (ebSrc == null && ebDst == null) return null;

    final candidates = <RouteResult>[];

    if (ebSrc != null) {
      final ebLineStops = c.ebNodes.where((e) => e.routeId == ebSrc.routeId).toList()
        ..sort((a, b) => a.order.compareTo(b.order));
      final ebExit = _bestEbTransfer(ebLineStops, c.mbNodes, c.olNodes) ?? ebLineStops.last;
      final after = _bestTrunkToDestination(c, ebExit.lat, ebExit.lon, label);
      if (after != null && ebSrc.id != ebExit.id) {
        final ebLeg = _electricLeg(ebLineStops, ebSrc, ebExit);
        candidates.add(_mergeResult(label, [ebLeg, ...after.legs], const Color(0xFF2980B9), Icons.electric_bolt));
      }
    }

    if (ebDst != null) {
      final before = _bestTrunkFromSource(c, ebDst.lat, ebDst.lon, label);
      final ebLineStops = c.ebNodes.where((e) => e.routeId == ebDst.routeId).toList()
        ..sort((a, b) => a.order.compareTo(b.order));
      final ebEntry = _bestEbTransfer(ebLineStops, c.mbNodes, c.olNodes) ?? ebLineStops.first;
      if (before != null && ebEntry.id != ebDst.id) {
        final ebLeg = _electricLeg(ebLineStops, ebEntry, ebDst);
        candidates.add(_mergeResult(label, [...before.legs, ebLeg], const Color(0xFF2980B9), Icons.electric_bolt));
      }
    }

    return _best(candidates);
  }

  static RouteResult? _lahoreWidePublic(
      _Ctx c,
      String label, {
        bool fastest = false,
        bool leastWalking = false,
      }) {
    final srcChoice = _bestAccessStop(c, isSource: true, fastest: fastest, leastWalking: leastWalking);
    final dstChoice = _bestAccessStop(c, isSource: false, fastest: fastest, leastWalking: leastWalking);
    if (srcChoice == null || dstChoice == null) return null;

    final direct = _routeBetweenStops(c, srcChoice, dstChoice, label);
    if (direct == null) return null;

    final legs = <RouteLeg>[];
    final first = _connectorLeg(
      fromName: c.sourceName,
      toName: srcChoice.name,
      km: srcChoice.accessKm,
      sourceMode: true,
      preferPrivate: fastest || leastWalking,
    );
    if (first != null) legs.add(first);
    legs.addAll(direct.legs);
    final last = _connectorLeg(
      fromName: dstChoice.name,
      toName: c.destName,
      km: dstChoice.accessKm,
      sourceMode: false,
      preferPrivate: fastest || leastWalking,
    );
    if (last != null) legs.add(last);

    final result = _mergeResult(label, legs, fastest ? Colors.blue : const Color(0xFF27AE60),
        fastest ? Icons.flash_on_rounded : (leastWalking ? Icons.directions_walk : Icons.savings_outlined));

    return result.legs.length >= 2 ? result : null;
  }

  static RouteResult? _directQingqi(_Ctx c, String label) {
    QingqiRoute? best;
    for (final q in c.qingqiList) {
      final hay = '${q.fromStop} ${q.toStop} ${q.viaLandmarks}'.toLowerCase();
      if (_containsAny(hay, c.sourceName) && _containsAny(hay, c.destName)) {
        if (best == null || q.approxFare < best.approxFare) best = q;
      }
    }
    if (best == null) return null;

    final t = max(8, (best.distanceKm / _qingqiKmh * 60).round() + 5);
    return RouteResult(
      label: label,
      legs: [
        RouteLeg(
          mode: 'Qingqi / Van',
          fromName: best.fromStop,
          toName: best.toStop,
          fareRs: best.approxFare,
          timeMinutes: t,
          walkKm: 0.1,
          icon: Icons.electric_rickshaw,
          color: const Color(0xFFF39C12),
          intermediateStops: best.viaLandmarks.isEmpty ? const [] : best.viaLandmarks.split(',').map((e) => e.trim()).toList(),
        ),
      ],
      totalFare: best.approxFare,
      totalMinutes: t,
      totalWalkKm: 0.1,
      accentColor: const Color(0xFFF39C12),
      accentIcon: Icons.electric_rickshaw,
    );
  }

  static RouteResult? _directSpeedo(_Ctx c, String label) {
    SpeedoRoute? best;
    for (final r in c.speedoList) {
      final text = '${r.fromTerminal} ${r.toTerminal} ${r.viaKeyStops} ${r.routeName}'.toLowerCase();
      if (_containsAny(text, c.sourceName) && _containsAny(text, c.destName)) {
        if (best == null || r.approxLengthKm < best.approxLengthKm) best = r;
      }
    }
    if (best == null) return null;
    final t = max(10, (best.approxLengthKm / _speedoKmh * 60).round() + 8);
    return RouteResult(
      label: label,
      legs: [
        RouteLeg(
          mode: 'Speedo Bus',
          fromName: best.fromTerminal,
          toName: best.toTerminal,
          fareRs: best.baseFare <= 0 ? _speedoFare : best.baseFare,
          timeMinutes: t,
          walkKm: 0.2,
          icon: Icons.directions_bus_filled,
          color: const Color(0xFF8E44AD),
          intermediateStops: best.viaKeyStops.isEmpty ? const [] : best.viaKeyStops.split(',').map((e) => e.trim()).toList(),
        ),
      ],
      totalFare: best.baseFare <= 0 ? _speedoFare : best.baseFare,
      totalMinutes: t,
      totalWalkKm: 0.2,
      accentColor: const Color(0xFF8E44AD),
      accentIcon: Icons.directions_bus_filled,
    );
  }

  static RouteResult? _directFeeder(_Ctx c, String label) {
    FeederRoute? best;
    for (final r in c.feederList) {
      final text = '${r.fromTerminal} ${r.toTerminal} ${r.viaKeyStops} ${r.routeName}'.toLowerCase();
      if (_containsAny(text, c.sourceName) && _containsAny(text, c.destName)) {
        if (best == null || r.lengthKm < best.lengthKm) best = r;
      }
    }
    if (best == null) return null;
    final t = max(10, (best.lengthKm / _feederKmh * 60).round() + best.headwayMin);
    return RouteResult(
      label: label,
      legs: [
        RouteLeg(
          mode: 'Feeder Bus',
          fromName: best.fromTerminal,
          toName: best.toTerminal,
          fareRs: best.baseFare <= 0 ? _feederFare : min(best.baseFare, _feederFare),
          timeMinutes: t,
          walkKm: 0.2,
          icon: Icons.airport_shuttle_rounded,
          color: const Color(0xFF16A085),
          intermediateStops: best.viaKeyStops.isEmpty ? const [] : best.viaKeyStops.split(',').map((e) => e.trim()).toList(),
        ),
      ],
      totalFare: best.baseFare <= 0 ? _feederFare : min(best.baseFare, _feederFare),
      totalMinutes: t,
      totalWalkKm: 0.2,
      accentColor: const Color(0xFF16A085),
      accentIcon: Icons.airport_shuttle_rounded,
    );
  }

  static RouteResult? _weatherSafeRoute(_Ctx c) {
    final normal = _lahoreWidePublic(c, 'Weather Safe', fastest: true);
    if (normal == null) return null;
    final legs = normal.legs.map((l) {
      if (l.mode == 'Walk' && l.walkKm > 0.8) {
        final fare = _estimatePrivateFare(l.walkKm, premium: true);
        return RouteLeg(
          mode: 'Covered Rickshaw',
          fromName: l.fromName,
          toName: l.toName,
          fareRs: fare,
          timeMinutes: max(5, (l.walkKm / _rickshawKmh * 60).round() + 4),
          walkKm: 0,
          icon: Icons.local_taxi_rounded,
          color: const Color(0xFFC0392B),
        );
      }
      return l;
    }).toList();
    return _mergeResult('Weather Safe', legs, const Color(0xFF3498DB), Icons.cloud);
  }

  // ───────────────────────────────────────────────────────────────────
  //  TRANSIT HELPERS
  // ───────────────────────────────────────────────────────────────────

  static RouteResult _fromSingleTransitLine({
    required String label,
    required String sourceName,
    required String destName,
    required double? sourceLat,
    required double? sourceLon,
    required double? destLat,
    required double? destLon,
    required List<TransitNode> nodes,
    required TransitNode src,
    required TransitNode dst,
    required String mode,
    required int fare,
    required double speedKmh,
    required IconData icon,
    required Color color,
    required IconData accentIcon,
    required Color accentColor,
  }) {
    final legs = <RouteLeg>[];

    if (sourceLat != null && sourceLon != null) {
      final km = _distance(sourceLat, sourceLon, src.lat, src.lon);
      final leg = _connectorLeg(fromName: sourceName, toName: src.name, km: km, sourceMode: true);
      if (leg != null) legs.add(leg);
    }

    legs.add(_transitLeg(nodes, src, dst, mode, fare, speedKmh, icon, color));

    if (destLat != null && destLon != null) {
      final km = _distance(destLat, destLon, dst.lat, dst.lon);
      final leg = _connectorLeg(fromName: dst.name, toName: destName, km: km, sourceMode: false);
      if (leg != null) legs.add(leg);
    }

    return _mergeResult(label, legs, accentColor, accentIcon);
  }

  static RouteResult _combineTransit({
    required String label,
    required String sourceName,
    required String destName,
    required List<TransitNode> firstNodes,
    required List<TransitNode> secondNodes,
    required TransitNode firstSrc,
    required TransitNode firstDst,
    required TransitNode secondSrc,
    required TransitNode secondDst,
    required String firstMode,
    required String secondMode,
    required int firstFare,
    required int secondFare,
    required double firstSpeed,
    required double secondSpeed,
    required IconData firstIcon,
    required IconData secondIcon,
    required Color firstColor,
    required Color secondColor,
  }) {
    final transferKm = _distance(firstDst.lat, firstDst.lon, secondSrc.lat, secondSrc.lon);
    final legs = <RouteLeg>[
      _transitLeg(firstNodes, firstSrc, firstDst, firstMode, firstFare, firstSpeed, firstIcon, firstColor),
      RouteLeg(
        mode: 'Transfer Walk',
        fromName: firstDst.name,
        toName: secondSrc.name,
        fareRs: 0,
        timeMinutes: max(3, _walkTime(transferKm)),
        walkKm: max(0.05, transferKm),
        icon: Icons.directions_walk,
        color: Colors.grey,
      ),
      _transitLeg(secondNodes, secondSrc, secondDst, secondMode, secondFare, secondSpeed, secondIcon, secondColor),
    ];
    return _mergeResult(label, legs, Colors.blueGrey, Icons.compare_arrows_rounded);
  }

  static RouteLeg _transitLeg(
      List<TransitNode> nodes,
      TransitNode src,
      TransitNode dst,
      String mode,
      int fare,
      double speedKmh,
      IconData icon,
      Color color,
      ) {
    final km = _distanceByOrder(nodes, src.order, dst.order);
    final headway = nodes.isEmpty ? 8 : nodes.first.headwayMin;
    return RouteLeg(
      mode: mode,
      fromName: src.name,
      toName: dst.name,
      fareRs: fare,
      timeMinutes: max(3, (km / speedKmh * 60).round() + headway),
      walkKm: 0,
      icon: icon,
      color: color,
      intermediateStops: _intermediate(nodes, src.order, dst.order),
    );
  }

  static RouteResult _fromElectricLine(_Ctx c, ElectricBusStop src, ElectricBusStop dst, String label) {
    final stops = c.ebNodes.where((e) => e.routeId == src.routeId).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    return _mergeResult(label, [_electricLeg(stops, src, dst)], const Color(0xFF2980B9), Icons.electric_bolt_rounded);
  }

  static RouteLeg _electricLeg(List<ElectricBusStop> stops, ElectricBusStop src, ElectricBusStop dst) {
    final km = _distanceByOrderEb(stops, src.order, dst.order);
    return RouteLeg(
      mode: 'Electric Bus',
      fromName: src.name,
      toName: dst.name,
      fareRs: src.baseFare <= 0 ? _electricFareFallback : src.baseFare,
      timeMinutes: max(5, (km / _electricBusKmh * 60).round() + src.headwayMin),
      walkKm: 0,
      icon: Icons.electric_bolt_rounded,
      color: const Color(0xFF2980B9),
      intermediateStops: _intermediateEb(stops, src.order, dst.order),
    );
  }

  static RouteResult? _routeBetweenStops(_Ctx c, _AccessStop src, _AccessStop dst, String label) {
    if (src.kind == 'MB' && dst.kind == 'MB') {
      return _fromSingleTransitLine(
        label: label,
        sourceName: src.name,
        destName: dst.name,
        sourceLat: null,
        sourceLon: null,
        destLat: null,
        destLon: null,
        nodes: c.mbNodes,
        src: src.transit!,
        dst: dst.transit!,
        mode: 'Metro Bus',
        fare: _metroFare,
        speedKmh: _metroBusKmh,
        icon: Icons.directions_bus_rounded,
        color: const Color(0xFF27AE60),
        accentIcon: Icons.route,
        accentColor: const Color(0xFF27AE60),
      );
    }

    if (src.kind == 'OL' && dst.kind == 'OL') {
      final gap = (dst.transit!.order - src.transit!.order).abs();
      return _fromSingleTransitLine(
        label: label,
        sourceName: src.name,
        destName: dst.name,
        sourceLat: null,
        sourceLon: null,
        destLat: null,
        destLon: null,
        nodes: c.olNodes,
        src: src.transit!,
        dst: dst.transit!,
        mode: 'Orange Line',
        fare: _orangeFareByStops(gap),
        speedKmh: _orangeLineKmh,
        icon: Icons.train_rounded,
        color: const Color(0xFFE67E22),
        accentIcon: Icons.train_rounded,
        accentColor: const Color(0xFFE67E22),
      );
    }

    if (src.kind == 'EB' && dst.kind == 'EB' && src.eb!.routeId == dst.eb!.routeId) {
      return _fromElectricLine(c, src.eb!, dst.eb!, label);
    }

    if ((src.kind == 'MB' && dst.kind == 'OL') || (src.kind == 'OL' && dst.kind == 'MB')) {
      return _metroOrangeInterchange(
        _Ctx.copyWithResolved(c, srcName: src.name, dstName: dst.name),
        label,
      );
    }

    // For any mixed mode with electric bus, bridge through the nearest trunk
    // stop so Lahore areas outside Metro/Orange still get a route.
    final sourceLat = src.lat;
    final sourceLon = src.lon;
    final destLat = dst.lat;
    final destLon = dst.lon;

    final bridgeSrc = _nearestAccessStop(c, sourceLat, sourceLon, avoidKind: src.kind);
    final bridgeDst = _nearestAccessStop(c, destLat, destLon, avoidKind: dst.kind);
    if (bridgeSrc == null || bridgeDst == null) return null;

    final middle = _routeBetweenStops(c, bridgeSrc, bridgeDst, label);
    if (middle == null) return null;

    final legs = <RouteLeg>[];
    final srcBridgeLeg = _connectorLeg(fromName: src.name, toName: bridgeSrc.name, km: _distance(sourceLat, sourceLon, bridgeSrc.lat, bridgeSrc.lon), sourceMode: true);
    if (srcBridgeLeg != null) legs.add(srcBridgeLeg);
    legs.addAll(middle.legs);
    final dstBridgeLeg = _connectorLeg(fromName: bridgeDst.name, toName: dst.name, km: _distance(destLat, destLon, bridgeDst.lat, bridgeDst.lon), sourceMode: false);
    if (dstBridgeLeg != null) legs.add(dstBridgeLeg);

    return _mergeResult(label, legs, Colors.blueGrey, Icons.route);
  }

  static RouteResult? _bestTrunkToDestination(_Ctx c, double lat, double lon, String label) {
    final ctx = _Ctx.copyWithCoords(c, sourceLat: lat, sourceLon: lon);
    return _lahoreWidePublic(ctx, label);
  }

  static RouteResult? _bestTrunkFromSource(_Ctx c, double lat, double lon, String label) {
    final ctx = _Ctx.copyWithCoords(c, destLat: lat, destLon: lon);
    return _lahoreWidePublic(ctx, label);
  }

  // ───────────────────────────────────────────────────────────────────
  //  MATCHING / LOCATION RESOLUTION
  // ───────────────────────────────────────────────────────────────────

  static TransitNode? _resolveTransit(List<TransitNode> nodes, String query, double? lat, double? lon, {double maxKm = 10}) {
    final byName = _findTransit(nodes, query);
    if (byName != null) return byName;
    if (lat != null && lon != null) return _nearestTransit(nodes, lat, lon, maxKm: maxKm);
    return null;
  }

  static ElectricBusStop? _resolveEb(List<ElectricBusStop> stops, String query, double? lat, double? lon, {double maxKm = 10}) {
    final byName = _findEb(stops, query);
    if (byName != null) return byName;
    if (lat != null && lon != null) return _nearestEb(stops, lat, lon, maxKm: maxKm);
    return null;
  }

  static TransitNode? _findTransit(List<TransitNode> nodes, String query) {
    final q = _norm(query);
    if (q.isEmpty) return null;

    for (final n in nodes) {
      if (_norm(n.name) == q || _norm(n.id) == q) return n;
    }
    for (final n in nodes) {
      if (_matches(n.name, query) || _matches(n.aliases, query) || _matches(n.connectedModes, query)) return n;
    }
    return null;
  }

  static ElectricBusStop? _findEb(List<ElectricBusStop> stops, String query) {
    final q = _norm(query);
    if (q.isEmpty) return null;

    for (final e in stops) {
      if (_norm(e.name) == q || _norm(e.id) == q) return e;
    }
    for (final e in stops) {
      if (_matches(e.name, query) || _matches(e.aliases, query) || _matches(e.connectedModes, query) || _matches(e.routeName, query)) return e;
    }
    return null;
  }

  static TransitNode? _nearestTransit(List<TransitNode> nodes, double lat, double lon, {double maxKm = 20}) {
    TransitNode? best;
    var bestD = double.infinity;
    for (final n in nodes) {
      if (n.lat == 0 || n.lon == 0) continue;
      final d = _distance(lat, lon, n.lat, n.lon);
      if (d < bestD) {
        bestD = d;
        best = n;
      }
    }
    return bestD <= maxKm ? best : null;
  }

  static ElectricBusStop? _nearestEb(List<ElectricBusStop> stops, double lat, double lon, {double maxKm = 20}) {
    ElectricBusStop? best;
    var bestD = double.infinity;
    for (final e in stops) {
      if (e.lat == 0 || e.lon == 0) continue;
      final d = _distance(lat, lon, e.lat, e.lon);
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return bestD <= maxKm ? best : null;
  }

  static _AccessStop? _bestAccessStop(_Ctx c, {required bool isSource, bool fastest = false, bool leastWalking = false}) {
    final name = isSource ? c.sourceName : c.destName;
    final lat = isSource ? c.sourceLat : c.destLat;
    final lon = isSource ? c.sourceLon : c.destLon;

    final candidates = <_AccessStop>[];

    final mb = _resolveTransit(c.mbNodes, name, lat, lon, maxKm: 25);
    final ol = _resolveTransit(c.olNodes, name, lat, lon, maxKm: 25);
    final eb = _resolveEb(c.ebNodes, name, lat, lon, maxKm: 25);

    if (mb != null) candidates.add(_AccessStop.fromTransit('MB', mb, _accessKm(lat, lon, mb.lat, mb.lon, name, mb.name)));
    if (ol != null) candidates.add(_AccessStop.fromTransit('OL', ol, _accessKm(lat, lon, ol.lat, ol.lon, name, ol.name)));
    if (eb != null) candidates.add(_AccessStop.fromEb(eb, _accessKm(lat, lon, eb.lat, eb.lon, name, eb.name)));

    // Use Qingqi mapping to discover nearest trunk station even when a user
    // types a local area rather than an exact station.
    for (final q in c.qingqiList) {
      final text = '${q.fromStop} ${q.toStop} ${q.viaLandmarks}'.toLowerCase();
      if (!_containsAny(text, name)) continue;

      final mbNode = _findTransit(c.mbNodes, q.nearestMetroBus);
      if (mbNode != null) candidates.add(_AccessStop.fromTransit('MB', mbNode, max(0.7, q.distanceKm)));

      final olNode = _findTransit(c.olNodes, q.nearestOL);
      if (olNode != null) candidates.add(_AccessStop.fromTransit('OL', olNode, max(0.7, q.distanceKm)));
    }

    if (candidates.isEmpty && lat != null && lon != null) {
      final any = _nearestAccessStop(c, lat, lon);
      if (any != null) candidates.add(any);
    }

    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      double score(_AccessStop s) {
        var v = s.accessKm;
        if (fastest && s.kind == 'OL') v -= 0.8;
        if (leastWalking) v *= 2.0;
        if (s.kind == 'EB') v += 0.3;
        return v;
      }
      return score(a).compareTo(score(b));
    });

    return candidates.first;
  }

  static _AccessStop? _nearestAccessStop(_Ctx c, double lat, double lon, {String? avoidKind}) {
    final candidates = <_AccessStop>[];
    final mb = _nearestTransit(c.mbNodes, lat, lon, maxKm: 25);
    final ol = _nearestTransit(c.olNodes, lat, lon, maxKm: 25);
    final eb = _nearestEb(c.ebNodes, lat, lon, maxKm: 25);

    if (mb != null && avoidKind != 'MB') candidates.add(_AccessStop.fromTransit('MB', mb, _distance(lat, lon, mb.lat, mb.lon)));
    if (ol != null && avoidKind != 'OL') candidates.add(_AccessStop.fromTransit('OL', ol, _distance(lat, lon, ol.lat, ol.lon)));
    if (eb != null && avoidKind != 'EB') candidates.add(_AccessStop.fromEb(eb, _distance(lat, lon, eb.lat, eb.lon)));

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.accessKm.compareTo(b.accessKm));
    return candidates.first;
  }

  static ElectricBusStop? _bestEbTransfer(List<ElectricBusStop> ebStops, List<TransitNode> mb, List<TransitNode> ol) {
    ElectricBusStop? best;
    var bestD = double.infinity;
    for (final e in ebStops) {
      final nearMb = _nearestTransit(mb, e.lat, e.lon, maxKm: 1.2);
      final nearOl = _nearestTransit(ol, e.lat, e.lon, maxKm: 1.2);
      final d = min(
        nearMb == null ? 999.0 : _distance(e.lat, e.lon, nearMb.lat, nearMb.lon),
        nearOl == null ? 999.0 : _distance(e.lat, e.lon, nearOl.lat, nearOl.lon),
      );
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return bestD <= 1.2 ? best : null;
  }

  // ───────────────────────────────────────────────────────────────────
  //  FALLBACK / CONNECTOR
  // ───────────────────────────────────────────────────────────────────

  static RouteResult _smartLastMileFallback(_Ctx c, String label, {bool preferPrivate = false}) {
    double estimatedKm = 6.0;
    if (c.sourceLat != null && c.sourceLon != null && c.destLat != null && c.destLon != null) {
      estimatedKm = _distance(c.sourceLat!, c.sourceLon!, c.destLat!, c.destLon!);
    }

    final mode = estimatedKm <= 4 && !preferPrivate ? 'Qingqi / Van' : 'Rickshaw / Private';
    final kmh = mode.startsWith('Qingqi') ? _qingqiKmh : _rickshawKmh;
    final fare = mode.startsWith('Qingqi') ? _estimateQingqiFare(estimatedKm) : _estimatePrivateFare(estimatedKm);
    final time = max(10, (estimatedKm / kmh * 60).round() + 6);

    return RouteResult(
      label: label,
      legs: [
        RouteLeg(
          mode: mode,
          fromName: c.sourceName,
          toName: c.destName,
          fareRs: fare,
          timeMinutes: time,
          walkKm: 0,
          icon: mode.startsWith('Qingqi') ? Icons.electric_rickshaw : Icons.local_taxi_rounded,
          color: mode.startsWith('Qingqi') ? const Color(0xFFF39C12) : const Color(0xFFC0392B),
        ),
      ],
      totalFare: fare,
      totalMinutes: time,
      totalWalkKm: 0,
      accentColor: Colors.blueGrey,
      accentIcon: Icons.route,
    );
  }

  static RouteLeg? _connectorLeg({
    required String fromName,
    required String toName,
    required double km,
    required bool sourceMode,
    bool preferPrivate = false,
  }) {
    if (km <= 0.08) return null;

    if (km <= 0.8 && !preferPrivate) {
      return RouteLeg(
        mode: 'Walk',
        fromName: fromName,
        toName: toName,
        fareRs: 0,
        timeMinutes: _walkTime(km),
        walkKm: km,
        icon: Icons.directions_walk,
        color: Colors.grey,
      );
    }

    final useQingqi = km <= 6.5 && !preferPrivate;
    return RouteLeg(
      mode: useQingqi ? 'Qingqi / Van' : 'Rickshaw / Private',
      fromName: fromName,
      toName: toName,
      fareRs: useQingqi ? _estimateQingqiFare(km) : _estimatePrivateFare(km),
      timeMinutes: max(5, (km / (useQingqi ? _qingqiKmh : _rickshawKmh) * 60).round() + 5),
      walkKm: 0,
      icon: useQingqi ? Icons.electric_rickshaw : Icons.local_taxi_rounded,
      color: useQingqi ? const Color(0xFFF39C12) : const Color(0xFFC0392B),
    );
  }

  // ───────────────────────────────────────────────────────────────────
  //  MATH / FARES / UTILITIES
  // ───────────────────────────────────────────────────────────────────

  static RouteResult _mergeResult(String label, List<RouteLeg> legs, Color accentColor, IconData accentIcon) {
    final totalFare = legs.fold<int>(0, (s, l) => s + l.fareRs);
    final totalTime = legs.fold<int>(0, (s, l) => s + l.timeMinutes);
    final totalWalk = legs.fold<double>(0, (s, l) => s + l.walkKm);

    return RouteResult(
      label: label,
      legs: legs.where((l) => l.fromName.trim() != l.toName.trim()).toList(),
      totalFare: totalFare,
      totalMinutes: totalTime,
      totalWalkKm: double.parse(totalWalk.toStringAsFixed(2)),
      accentColor: accentColor,
      accentIcon: accentIcon,
    );
  }

  static int _orangeFareByStops(int stopGap) {
    // Current PMA/distance-style slabs approximated by station gap.
    if (stopGap <= 4) return 25;
    if (stopGap <= 8) return 30;
    if (stopGap <= 12) return 35;
    if (stopGap <= 16) return 40;
    return 45;
  }

  static int _estimateQingqiFare(double km) {
    if (km <= 2) return 30;
    if (km <= 4) return 40;
    if (km <= 6) return 50;
    if (km <= 8) return 70;
    return max(80, (km * 12).round());
  }

  static int _estimatePrivateFare(double km, {bool premium = false}) {
    final base = 90 + (km * 45).round();
    return premium ? (base * 1.15).round() : base;
  }

  static int _walkTime(double km) => max(1, (km / _walkKmh * 60).round());

  static double _distanceByOrder(List<TransitNode> nodes, int fromOrder, int toOrder) {
    final lo = min(fromOrder, toOrder);
    final hi = max(fromOrder, toOrder);
    var dist = 0.0;
    for (final n in nodes) {
      if (n.order > lo && n.order <= hi) dist += n.distFromPrev;
    }
    if (dist <= 0) {
      final a = nodes.where((n) => n.order == fromOrder).cast<TransitNode?>().firstWhere((n) => n != null, orElse: () => null);
      final b = nodes.where((n) => n.order == toOrder).cast<TransitNode?>().firstWhere((n) => n != null, orElse: () => null);
      if (a != null && b != null) dist = _distance(a.lat, a.lon, b.lat, b.lon);
    }
    return max(0.3, dist);
  }

  static double _distanceByOrderEb(List<ElectricBusStop> nodes, int fromOrder, int toOrder) {
    final lo = min(fromOrder, toOrder);
    final hi = max(fromOrder, toOrder);
    var dist = 0.0;
    for (final n in nodes) {
      if (n.order > lo && n.order <= hi) dist += n.distFromPrev;
    }
    if (dist <= 0) {
      final a = nodes.where((n) => n.order == fromOrder).cast<ElectricBusStop?>().firstWhere((n) => n != null, orElse: () => null);
      final b = nodes.where((n) => n.order == toOrder).cast<ElectricBusStop?>().firstWhere((n) => n != null, orElse: () => null);
      if (a != null && b != null) dist = _distance(a.lat, a.lon, b.lat, b.lon);
    }
    return max(0.3, dist);
  }

  static List<String> _intermediate(List<TransitNode> nodes, int fromOrder, int toOrder) {
    final lo = min(fromOrder, toOrder);
    final hi = max(fromOrder, toOrder);
    final list = nodes.where((n) => n.order > lo && n.order < hi).map((n) => n.name).toList();
    if (fromOrder > toOrder) return list.reversed.toList();
    return list;
  }

  static List<String> _intermediateEb(List<ElectricBusStop> nodes, int fromOrder, int toOrder) {
    final lo = min(fromOrder, toOrder);
    final hi = max(fromOrder, toOrder);
    final list = nodes.where((n) => n.order > lo && n.order < hi).map((n) => n.name).toList();
    if (fromOrder > toOrder) return list.reversed.toList();
    return list;
  }

  static double _distance(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  static double _rad(double degree) => degree * pi / 180.0;

  static double _accessKm(double? lat1, double? lon1, double lat2, double lon2, String query, String stopName) {
    if (_matches(stopName, query)) return 0.15;
    if (lat1 == null || lon1 == null) return 1.0;
    return _distance(lat1, lon1, lat2, lon2);
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _same(String a, String b) => _norm(a) == _norm(b);

  static bool _matches(String text, String query) {
    final t = _norm(text);
    final q = _norm(query);
    if (t.isEmpty || q.isEmpty) return false;
    if (t == q || t.contains(q) || q.contains(t)) return true;

    final qWords = q.split(' ').where((w) => w.length > 2).toList();
    if (qWords.isEmpty) return false;
    final hit = qWords.where((w) => t.contains(w)).length;
    return hit >= max(1, (qWords.length * 0.65).ceil());
  }

  static bool _containsAny(String lowerText, String query) => _matches(lowerText, query);

  static RouteResult? _best(List<RouteResult> routes) {
    if (routes.isEmpty) return null;
    routes.sort((a, b) {
      final aScore = a.totalFare * 3 + a.totalMinutes + (a.totalWalkKm * 15).round();
      final bScore = b.totalFare * 3 + b.totalMinutes + (b.totalWalkKm * 15).round();
      return aScore.compareTo(bScore);
    });
    return routes.first;
  }


  static bool _isAutoNightMode() {
    final hour = DateTime.now().hour;
    return hour >= 20 || hour <= 5;
  }

  static Future<List<RouteResult>> _applySafetyModeFilter(
      List<RouteResult> routes, {
        required bool night,
      }) async {
    if (routes.isEmpty) return routes;

    final db = DatabaseHelper.instance;
    final scored = <_SafetyScoredRoute>[];

    for (final route in routes) {
      final safety = await db.analyzeSafetyForText(
        _routeSafetyText(route),
        night: night,
      );
      final score = _asDouble(safety['score'], fallback: night ? 2.8 : 3.2);
      scored.add(_SafetyScoredRoute(route, score));
    }

    // Night mode: avoid unsafe corridors. If all routes are low, keep the
    // highest-scored options so the UI still has something to show.
    final filtered = night
        ? scored.where((e) => e.score >= 3.0).toList()
        : scored.where((e) => e.score >= 2.5).toList();

    final selected = filtered.isEmpty ? scored : filtered;
    selected.sort((a, b) {
      final bySafety = b.score.compareTo(a.score);
      if (bySafety != 0) return bySafety;
      final aCost = a.route.totalFare * 2 + a.route.totalMinutes + (a.route.totalWalkKm * 20).round();
      final bCost = b.route.totalFare * 2 + b.route.totalMinutes + (b.route.totalWalkKm * 20).round();
      return aCost.compareTo(bCost);
    });

    return selected.map((e) => e.route).toList();
  }

  static String _routeSafetyText(RouteResult route) {
    final parts = <String>[route.label];
    for (final leg in route.legs) {
      parts.add('${leg.mode} ${leg.fromName} ${leg.toName} ${leg.intermediateStops.join(' ')}');
    }
    return parts.join(' ');
  }

  static List<RouteResult> _dedupe(List<RouteResult> routes) {
    final out = <RouteResult>[];
    for (final r in routes) {
      if (!_isDuplicate(out, r)) out.add(r);
    }
    return out;
  }

  static bool _isDuplicate(List<RouteResult> routes, RouteResult r) {
    final key = r.legs.map((l) => '${l.mode}:${l.fromName}>${l.toName}').join('|');
    for (final x in routes) {
      final xKey = x.legs.map((l) => '${l.mode}:${l.fromName}>${l.toName}').join('|');
      if (xKey == key) return true;
    }
    return false;
  }
}

// ─────────────────────────────────────────────────────────────────────
//  INTERNAL STRUCTURES
// ─────────────────────────────────────────────────────────────────────

class _Ctx {
  final String sourceName;
  final String destName;
  final double? sourceLat;
  final double? sourceLon;
  final double? destLat;
  final double? destLon;

  final List<TransitNode> mbNodes;
  final List<TransitNode> olNodes;
  final List<ElectricBusStop> ebNodes;
  final List<QingqiRoute> qingqiList;
  final List<SpeedoRoute> speedoList;
  final List<FeederRoute> feederList;
  final List<InterchangeNode> ixList;

  const _Ctx({
    required this.sourceName,
    required this.destName,
    required this.sourceLat,
    required this.sourceLon,
    required this.destLat,
    required this.destLon,
    required this.mbNodes,
    required this.olNodes,
    required this.ebNodes,
    required this.qingqiList,
    required this.speedoList,
    required this.feederList,
    required this.ixList,
  });

  factory _Ctx.copyWithResolved(_Ctx c, {String? srcName, String? dstName}) => _Ctx(
    sourceName: srcName ?? c.sourceName,
    destName: dstName ?? c.destName,
    sourceLat: c.sourceLat,
    sourceLon: c.sourceLon,
    destLat: c.destLat,
    destLon: c.destLon,
    mbNodes: c.mbNodes,
    olNodes: c.olNodes,
    ebNodes: c.ebNodes,
    qingqiList: c.qingqiList,
    speedoList: c.speedoList,
    feederList: c.feederList,
    ixList: c.ixList,
  );

  factory _Ctx.copyWithCoords(_Ctx c, {double? sourceLat, double? sourceLon, double? destLat, double? destLon}) => _Ctx(
    sourceName: c.sourceName,
    destName: c.destName,
    sourceLat: sourceLat ?? c.sourceLat,
    sourceLon: sourceLon ?? c.sourceLon,
    destLat: destLat ?? c.destLat,
    destLon: destLon ?? c.destLon,
    mbNodes: c.mbNodes,
    olNodes: c.olNodes,
    ebNodes: c.ebNodes,
    qingqiList: c.qingqiList,
    speedoList: c.speedoList,
    feederList: c.feederList,
    ixList: c.ixList,
  );
}

class _SafetyScoredRoute {
  final RouteResult route;
  final double score;

  const _SafetyScoredRoute(this.route, this.score);
}

class _AccessStop {
  final String kind; // MB, OL, EB
  final String name;
  final double lat;
  final double lon;
  final double accessKm;
  final TransitNode? transit;
  final ElectricBusStop? eb;

  const _AccessStop._({
    required this.kind,
    required this.name,
    required this.lat,
    required this.lon,
    required this.accessKm,
    this.transit,
    this.eb,
  });

  factory _AccessStop.fromTransit(String kind, TransitNode n, double accessKm) => _AccessStop._(
    kind: kind,
    name: n.name,
    lat: n.lat,
    lon: n.lon,
    accessKm: accessKm,
    transit: n,
  );

  factory _AccessStop.fromEb(ElectricBusStop e, double accessKm) => _AccessStop._(
    kind: 'EB',
    name: e.name,
    lat: e.lat,
    lon: e.lon,
    accessKm: accessKm,
    eb: e,
  );
}

// Top-level safe parsing helpers are intentionally outside class so model
// factories can use them.
int _asInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim()) ?? double.tryParse(value.toString().trim())?.toInt() ?? fallback;
}

double _asDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim()) ?? fallback;
}

bool _asBool(dynamic value) {
  if (value == null) return false;
  final v = value.toString().toLowerCase().trim();
  return value == 1 || v == '1' || v == 'yes' || v == 'true' || v == 'active';
}
