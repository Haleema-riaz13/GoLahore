// ════════════════════════════════════════════════════════════════════════
//  GoLahore — database_helper.dart  [AI SHIELD + GENERATED OFFLINE DB]
//  Complete Offline Transport Database
//  Place in: lib/services/database_helper.dart
//
//  Offline coverage included from your uploaded files:
//    • 27 Metro Bus stations
//    • 26 Orange Line stations
//    • 40 Speedo routes
//    • 182 Qingqi/Van routes
//    • 37 Interchange points
//    • 77 Electric Bus stops
//    • 22 Feeder Bus routes
//
//  Important fixes:
//    • Database version bumped to 9 so old v8 DB rebuilds automatically
//    • Electric Bus table now includes dist_from_prev_km
//    • Electric Bus distances are calculated from route-order coordinates
//    • Column names match routing_engine.dart
//    • searchStops() searches Metro/Orange + Electric Bus
//    • Feeder/Speedo public bus single journey fare aligned to PMA Rs.20
// ════════════════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _inst = DatabaseHelper._internal();

  factory DatabaseHelper() => _inst;

  DatabaseHelper._internal();

  static DatabaseHelper get instance => _inst;

  static Database? _db;

  Future<Database> get database async {
    _db ??= await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'golahore_v9.db');

    return openDatabase(
      path,
      version: 9,
      onCreate: _onCreate,
      onUpgrade: (db, oldVersion, newVersion) async {
        await _dropAllTables(db);
        await _onCreate(db, newVersion);
      },
    );
  }

  Future<void> _dropAllTables(Database db) async {
    for (final table in [
      'transport_stops',
      'speedo_routes',
      'qingqi_routes',
      'interchange_points',
      'electric_bus_stops',
      'feeder_bus_routes',
      'corridor_safety_scores',
    ]) {
      await db.execute('DROP TABLE IF EXISTS $table');
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transport_stops (
        stop_id               TEXT PRIMARY KEY,
        stop_name             TEXT NOT NULL,
        transport_mode        TEXT NOT NULL,
        station_type          TEXT DEFAULT 'Surface',
        lat                   REAL NOT NULL,
        lon                   REAL NOT NULL,
        route_order           INTEGER DEFAULT 0,
        base_fare             INTEGER DEFAULT 0,
        student_fare          INTEGER DEFAULT 0,
        card_deposit          INTEGER DEFAULT 0,
        first_service         TEXT DEFAULT '06:00',
        last_service          TEXT DEFAULT '22:00',
        headway_min           INTEGER DEFAULT 10,
        dist_from_prev_km     REAL DEFAULT 0.0,
        interchange_available INTEGER DEFAULT 0,
        connected_modes       TEXT DEFAULT '',
        notes_aliases         TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS speedo_routes (
        route_id              TEXT PRIMARY KEY,
        route_name            TEXT NOT NULL,
        from_terminal         TEXT NOT NULL,
        to_terminal           TEXT NOT NULL,
        via_key_stops         TEXT DEFAULT '',
        approx_length_km      REAL DEFAULT 0.0,
        base_fare             INTEGER DEFAULT 20,
        transfer_fare         INTEGER DEFAULT 5,
        card_deposit          INTEGER DEFAULT 130,
        first_service         TEXT DEFAULT '06:00',
        last_service          TEXT DEFAULT '23:00',
        connects_metro_bus    TEXT DEFAULT 'No',
        connects_orange_line  TEXT DEFAULT 'No',
        is_new_route          INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS qingqi_routes (
        route_id                    TEXT PRIMARY KEY,
        from_stop                   TEXT NOT NULL,
        to_stop                     TEXT NOT NULL,
        via_landmarks               TEXT DEFAULT '',
        approx_fare                 INTEGER DEFAULT 20,
        fare_type                   TEXT DEFAULT 'Negotiated/Zone',
        distance_km                 REAL DEFAULT 2.0,
        nearest_metro_bus_stn       TEXT DEFAULT '',
        nearest_ol_stn              TEXT DEFAULT '',
        operating_hours             TEXT DEFAULT '06:00-22:00',
        is_covered                  INTEGER DEFAULT 0,
        is_new_route                INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS interchange_points (
        interchange_id   TEXT PRIMARY KEY,
        stop_name        TEXT NOT NULL,
        primary_mode     TEXT NOT NULL,
        secondary_modes  TEXT DEFAULT '',
        lat              REAL NOT NULL,
        lon              REAL NOT NULL,
        transfer_type    TEXT DEFAULT 'Surface Transfer',
        walk_time_min    TEXT DEFAULT '3-5',
        notes            TEXT DEFAULT '',
        is_new_point     INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS electric_bus_stops (
        stop_id               TEXT PRIMARY KEY,
        stop_name             TEXT NOT NULL,
        transport_mode        TEXT DEFAULT 'Electric Bus',
        route_id              TEXT DEFAULT '',
        route_name            TEXT DEFAULT '',
        lat                   REAL NOT NULL,
        lon                   REAL NOT NULL,
        route_order           INTEGER DEFAULT 0,
        base_fare             INTEGER DEFAULT 50,
        student_fare          INTEGER DEFAULT 25,
        first_service         TEXT DEFAULT '06:00',
        last_service          TEXT DEFAULT '22:00',
        headway_min           INTEGER DEFAULT 20,
        dist_from_prev_km     REAL DEFAULT 0.0,
        interchange_available INTEGER DEFAULT 0,
        connected_modes       TEXT DEFAULT '',
        notes_aliases         TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS feeder_bus_routes (
        route_id              TEXT PRIMARY KEY,
        route_name            TEXT NOT NULL,
        from_terminal         TEXT NOT NULL,
        to_terminal           TEXT NOT NULL,
        via_key_stops         TEXT DEFAULT '',
        approx_length_km      REAL DEFAULT 0.0,
        base_fare             INTEGER DEFAULT 30,
        first_service         TEXT DEFAULT '06:00',
        last_service          TEXT DEFAULT '22:00',
        headway_min           INTEGER DEFAULT 25,
        connects_metro_bus    TEXT DEFAULT 'No',
        connects_orange_line  TEXT DEFAULT 'No',
        connects_electric_bus TEXT DEFAULT 'No',
        capacity              TEXT DEFAULT '',
        status                TEXT DEFAULT 'Active',
        notes                 TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS corridor_safety_scores (
        corridor_id           TEXT PRIMARY KEY,
        corridor_name         TEXT NOT NULL,
        area_zone             TEXT DEFAULT '',
        safety_score          REAL NOT NULL DEFAULT 3.0,
        night_safety_score    REAL NOT NULL DEFAULT 2.5,
        has_street_lights     INTEGER NOT NULL DEFAULT 0,
        has_cctv              INTEGER NOT NULL DEFAULT 0,
        is_main_road          INTEGER NOT NULL DEFAULT 0,
        is_public_transport   INTEGER NOT NULL DEFAULT 0,
        community_reports     INTEGER NOT NULL DEFAULT 0,
        lat_start             REAL NOT NULL,
        lon_start             REAL NOT NULL,
        lat_end               REAL NOT NULL,
        lon_end               REAL NOT NULL,
        notes_aliases         TEXT DEFAULT '',
        notes                 TEXT DEFAULT ''
      )
    ''');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_stop_name ON transport_stops(stop_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_stop_mode ON transport_stops(transport_mode)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_sp_from ON speedo_routes(from_terminal)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_sp_to ON speedo_routes(to_terminal)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_qq_from ON qingqi_routes(from_stop)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_qq_to ON qingqi_routes(to_stop)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_qq_mb ON qingqi_routes(nearest_metro_bus_stn)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_qq_ol ON qingqi_routes(nearest_ol_stn)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_ix_name ON interchange_points(stop_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_eb_route ON electric_bus_stops(route_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_eb_name ON electric_bus_stops(stop_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_fb_from ON feeder_bus_routes(from_terminal)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_fb_to ON feeder_bus_routes(to_terminal)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_css_name ON corridor_safety_scores(corridor_name)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_css_zone ON corridor_safety_scores(area_zone)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_css_day ON corridor_safety_scores(safety_score)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_css_night ON corridor_safety_scores(night_safety_score)');

    await _seed(db);
  }

  Future<List<Map<String, dynamic>>> getAllStops() async {
    final db = await database;
    return db.query('transport_stops', orderBy: 'transport_mode, route_order');
  }

  Future<List<Map<String, dynamic>>> getMetroBusStops() async {
    final db = await database;
    return db.query('transport_stops', where: 'transport_mode = ?', whereArgs: ['Metro Bus'], orderBy: 'route_order');
  }

  Future<List<Map<String, dynamic>>> getOrangeLineStops() async {
    final db = await database;
    return db.query('transport_stops', where: 'transport_mode = ?', whereArgs: ['Orange Line'], orderBy: 'route_order');
  }

  Future<List<Map<String, dynamic>>> getAllInterchanges() async {
    final db = await database;
    return db.query('interchange_points', orderBy: 'interchange_id');
  }

  Future<List<Map<String, dynamic>>> getAllQingqi() async {
    final db = await database;
    return db.query('qingqi_routes', orderBy: 'route_id');
  }

  Future<List<Map<String, dynamic>>> getCoveredQingqi() async {
    final db = await database;
    return db.query('qingqi_routes', where: 'is_covered = 1', orderBy: 'route_id');
  }

  Future<List<Map<String, dynamic>>> getAllSpeedoRoutes() async {
    final db = await database;
    return db.query('speedo_routes', orderBy: 'route_id');
  }

  Future<List<Map<String, dynamic>>> getAllElectricBusStops() async {
    final db = await database;
    return db.query('electric_bus_stops', orderBy: 'route_id, route_order');
  }

  Future<List<Map<String, dynamic>>> getAllFeederRoutes() async {
    final db = await database;
    return db.query('feeder_bus_routes', orderBy: 'route_id');
  }

  Future<List<Map<String, dynamic>>> searchStops(String query) async {
    final db = await database;
    final q = '%$query%';

    final normalStops = await db.query(
      'transport_stops',
      where: 'stop_name LIKE ? OR notes_aliases LIKE ?',
      whereArgs: [q, q],
      orderBy: 'transport_mode, route_order',
    );

    final electricStops = await db.query(
      'electric_bus_stops',
      where: 'stop_name LIKE ? OR notes_aliases LIKE ?',
      whereArgs: [q, q],
      orderBy: 'route_id, route_order',
    );

    return [...normalStops, ...electricStops];
  }

  Future<List<Map<String, dynamic>>> getNearestStops(double lat, double lon, {double radiusKm = 1.5}) async {
    final normalStops = await getAllStops();
    final electricStops = await getAllElectricBusStops();
    final nearby = <Map<String, dynamic>>[];

    for (final stop in [...normalStops, ...electricStops]) {
      final d = _haversine(
        lat,
        lon,
        (stop['lat'] as num).toDouble(),
        (stop['lon'] as num).toDouble(),
      );

      if (d <= radiusKm) {
        nearby.add({...stop, 'distance_km': d});
      }
    }

    nearby.sort((a, b) => (a['distance_km'] as double).compareTo(b['distance_km'] as double));
    return nearby;
  }

  Future<List<Map<String, dynamic>>> getQingqiNearMetro(String station) async {
    final db = await database;
    return db.query('qingqi_routes', where: 'nearest_metro_bus_stn LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getQingqiNearOL(String station) async {
    final db = await database;
    return db.query('qingqi_routes', where: 'nearest_ol_stn LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getSpeedoToMetro(String station) async {
    final db = await database;
    return db.query('speedo_routes', where: 'connects_metro_bus LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getSpeedoToOL(String station) async {
    final db = await database;
    return db.query('speedo_routes', where: 'connects_orange_line LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getFeederToMetro(String station) async {
    final db = await database;
    return db.query('feeder_bus_routes', where: 'connects_metro_bus LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getFeederToOL(String station) async {
    final db = await database;
    return db.query('feeder_bus_routes', where: 'connects_orange_line LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getFeederToElectricBus(String station) async {
    final db = await database;
    return db.query('feeder_bus_routes', where: 'connects_electric_bus LIKE ?', whereArgs: ['%$station%']);
  }

  Future<List<Map<String, dynamic>>> getElectricBusNearStop(String stopName) async {
    final db = await database;
    final q = '%$stopName%';
    return db.query('electric_bus_stops', where: 'stop_name LIKE ? OR notes_aliases LIKE ?', whereArgs: [q, q], orderBy: 'route_id, route_order');
  }

  Future<Map<String, dynamic>?> getNearestInterchange(double lat, double lon) async {
    final all = await getAllInterchanges();
    if (all.isEmpty) return null;

    Map<String, dynamic>? best;
    double minD = double.maxFinite;

    for (final ix in all) {
      final d = _haversine(lat, lon, (ix['lat'] as num).toDouble(), (ix['lon'] as num).toDouble());
      if (d < minD) {
        minD = d;
        best = {...ix, 'distance_km': d};
      }
    }

    return best;
  }


  Future<List<Map<String, dynamic>>> getAllSafetyCorridors() async {
    final db = await database;
    return db.query(
      'corridor_safety_scores',
      orderBy: 'area_zone, corridor_name',
    );
  }

  Future<Map<String, dynamic>?> findSafetyCorridorByName(String query) async {
    final db = await database;
    final cleaned = _normalizeSafetyText(query);
    if (cleaned.isEmpty) return null;

    final all = await getAllSafetyCorridors();
    Map<String, dynamic>? best;
    int bestScore = -1;

    for (final row in all) {
      final name = _normalizeSafetyText(row['corridor_name']?.toString() ?? '');
      final aliases = _normalizeSafetyText(row['notes_aliases']?.toString() ?? '');
      final zone = _normalizeSafetyText(row['area_zone']?.toString() ?? '');
      final haystack = '$name $aliases $zone';

      int score = 0;
      if (name == cleaned) score += 100;
      if (name.contains(cleaned) || cleaned.contains(name)) score += 60;
      for (final token in cleaned.split(' ')) {
        if (token.length >= 3 && haystack.contains(token)) score += 12;
      }
      if (score > bestScore) {
        bestScore = score;
        best = row;
      }
    }

    if (bestScore < 12) return null;
    return best;
  }

  Future<double> getSafetyScore(String corridorOrArea, {bool night = false}) async {
    final row = await findSafetyCorridorByName(corridorOrArea);
    if (row == null) return night ? 2.8 : 3.2;
    return ((night ? row['night_safety_score'] : row['safety_score']) as num).toDouble();
  }

  Future<Map<String, dynamic>?> getNearestSafetyCorridor(
      double lat,
      double lon, {
        double maxDistanceKm = 1.25,
        bool night = false,
      }) async {
    final all = await getAllSafetyCorridors();
    Map<String, dynamic>? best;
    double bestDistance = double.maxFinite;

    for (final row in all) {
      final d = _distanceToCorridorSegmentKm(
        lat,
        lon,
        (row['lat_start'] as num).toDouble(),
        (row['lon_start'] as num).toDouble(),
        (row['lat_end'] as num).toDouble(),
        (row['lon_end'] as num).toDouble(),
      );
      if (d < bestDistance) {
        bestDistance = d;
        best = row;
      }
    }

    if (best == null || bestDistance > maxDistanceKm) return null;
    return {
      ...best,
      'distance_km': bestDistance,
      'active_safety_score': ((night ? best['night_safety_score'] : best['safety_score']) as num).toDouble(),
    };
  }

  Future<Map<String, dynamic>> analyzeSafetyForText(
      String routeText, {
        bool night = false,
      }) async {
    final all = await getAllSafetyCorridors();
    final cleaned = _normalizeSafetyText(routeText);
    final matched = <Map<String, dynamic>>[];

    for (final row in all) {
      final name = _normalizeSafetyText(row['corridor_name']?.toString() ?? '');
      final aliases = _normalizeSafetyText(row['notes_aliases']?.toString() ?? '');
      final zone = _normalizeSafetyText(row['area_zone']?.toString() ?? '');
      final haystack = '$name $aliases $zone';

      var hit = cleaned.contains(name) && name.length >= 4;
      if (!hit) {
        for (final token in haystack.split(' ')) {
          if (token.length >= 4 && cleaned.contains(token)) {
            hit = true;
            break;
          }
        }
      }

      if (hit) matched.add(row);
    }

    if (matched.isEmpty) {
      return {
        'score': night ? 2.8 : 3.2,
        'level': night ? 'Moderate' : 'Normal',
        'matched_corridors': <String>[],
        'warning': night ? 'No verified safe corridor found for this route at night.' : '',
      };
    }

    final scores = matched
        .map((r) => ((night ? r['night_safety_score'] : r['safety_score']) as num).toDouble())
        .toList();
    final minScore = scores.reduce(min);
    final avgScore = scores.reduce((a, b) => a + b) / scores.length;
    final finalScore = (minScore * 0.65) + (avgScore * 0.35);

    String level;
    if (finalScore >= 4.2) {
      level = 'Safe';
    } else if (finalScore >= 3.2) {
      level = 'Moderate';
    } else {
      level = 'Unsafe';
    }

    return {
      'score': double.parse(finalScore.toStringAsFixed(2)),
      'level': level,
      'matched_corridors': matched.map((r) => r['corridor_name'].toString()).toSet().toList(),
      'warning': level == 'Unsafe' ? 'Route contains low-safety corridor(s), especially at night.' : '',
    };
  }

  String _normalizeSafetyText(String value) {
    return value
        .toLowerCase()
        .replaceAll('&', ' and ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  double _distanceToCorridorSegmentKm(
      double lat,
      double lon,
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    final midLat = (lat1 + lat2) / 2.0;
    final kmPerLat = 111.0;
    final kmPerLon = 111.0 * cos(_rad(midLat)).abs().clamp(0.15, 1.0).toDouble();

    final px = (lon - lon1) * kmPerLon;
    final py = (lat - lat1) * kmPerLat;
    final vx = (lon2 - lon1) * kmPerLon;
    final vy = (lat2 - lat1) * kmPerLat;
    final len2 = vx * vx + vy * vy;

    if (len2 <= 0.000001) return _haversine(lat, lon, lat1, lon1);

    var t = ((px * vx) + (py * vy)) / len2;
    t = t.clamp(0.0, 1.0).toDouble();

    final projLon = lon1 + ((lon2 - lon1) * t);
    final projLat = lat1 + ((lat2 - lat1) * t);
    return _haversine(lat, lon, projLat, projLon);
  }

  Future<Map<String, int>> getStats() async {
    final db = await database;

    final mb = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM transport_stops WHERE transport_mode='Metro Bus'")) ?? 0;
    final ol = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM transport_stops WHERE transport_mode='Orange Line'")) ?? 0;
    final sp = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM speedo_routes')) ?? 0;
    final qq = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM qingqi_routes')) ?? 0;
    final ix = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM interchange_points')) ?? 0;
    final eb = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM electric_bus_stops')) ?? 0;
    final fb = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM feeder_bus_routes')) ?? 0;
    final css = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM corridor_safety_scores')) ?? 0;

    return {
      'metro_bus': mb,
      'orange_line': ol,
      'speedo_routes': sp,
      'qingqi_routes': qq,
      'interchange_points': ix,
      'electric_bus_stops': eb,
      'feeder_bus_routes': fb,
      'corridor_safety_scores': css,
      'total': mb + ol + sp + qq + ix + eb + fb + css,
    };
  }

  double _haversine(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusKm = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);

    return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _rad(double degree) => degree * pi / 180.0;

  Future<void> _seed(Database db) async {
    await _seedMetroBus(db);
    await _seedOrangeLine(db);
    await _seedSpeedo(db);
    await _seedQingqi(db);
    await _seedInterchange(db);
    await _seedElectricBus(db);
    await _seedFeederBus(db);
    await _seedSafetyCorridors(db);
  }

  Future<void> _seedMetroBus(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final stop in _metroData) {
      await db.insert('transport_stops', stop, conflictAlgorithm: c);
    }
  }

  Future<void> _seedOrangeLine(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final stop in _orangeLineData) {
      await db.insert('transport_stops', stop, conflictAlgorithm: c);
    }
  }

  Future<void> _seedSpeedo(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final route in _speedoData) {
      await db.insert('speedo_routes', route, conflictAlgorithm: c);
    }
  }

  Future<void> _seedQingqi(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final route in _qingqiData) {
      await db.insert('qingqi_routes', route, conflictAlgorithm: c);
    }
  }

  Future<void> _seedInterchange(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final point in _interchangeData) {
      await db.insert('interchange_points', point, conflictAlgorithm: c);
    }
  }

  Future<void> _seedElectricBus(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final stop in _electricBusData) {
      await db.insert('electric_bus_stops', stop, conflictAlgorithm: c);
    }
  }

  Future<void> _seedFeederBus(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final route in _feederBusData) {
      await db.insert('feeder_bus_routes', route, conflictAlgorithm: c);
    }
  }



  Future<void> _seedSafetyCorridors(Database db) async {
    const c = ConflictAlgorithm.replace;
    for (final corridor in _corridorSafetyData) {
      await db.insert('corridor_safety_scores', corridor, conflictAlgorithm: c);
    }
  }

  static const List<Map<String, dynamic>> _corridorSafetyData = [
    {'corridor_id': 'CR-001', 'corridor_name': 'Ferozepur Road Main', 'area_zone': 'Metro / Ferozepur Corridor', 'safety_score': 5.0, 'night_safety_score': 4.5, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 0, 'lat_start': 31.457800, 'lon_start': 74.353000, 'lat_end': 31.566500, 'lon_end': 74.325800, 'notes_aliases': 'gajjumata qainchi model town kalma ichra ferozepur metro brt', 'notes': 'Main Metro Bus corridor, high traffic and better visibility'},
    {'corridor_id': 'CR-002', 'corridor_name': 'Shahdara to Azadi Chowk', 'area_zone': 'North Lahore', 'safety_score': 4.4, 'night_safety_score': 3.6, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.618000, 'lon_start': 74.314200, 'lat_end': 31.599800, 'lon_end': 74.318800, 'notes_aliases': 'shahdara niazi timber azadi minar ravi road', 'notes': 'Busy public corridor, safer than inner lanes'},
    {'corridor_id': 'CR-003', 'corridor_name': 'Bhatti Gate to MAO College', 'area_zone': 'Old City / Lower Mall', 'safety_score': 4.2, 'night_safety_score': 3.4, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.593500, 'lon_start': 74.320500, 'lat_end': 31.577200, 'lon_end': 74.323500, 'notes_aliases': 'bhatti katchery civil secretariat mao lower mall', 'notes': 'Busy government and transit corridor'},
    {'corridor_id': 'CR-004', 'corridor_name': 'Ichhra Main Ferozepur Road', 'area_zone': 'Ichhra', 'safety_score': 4.2, 'night_safety_score': 3.1, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.554500, 'lon_start': 74.327200, 'lat_end': 31.543000, 'lon_end': 74.330000, 'notes_aliases': 'ichra shama qaddafi ferozepur', 'notes': 'Main road acceptable, inner streets lower score'},
    {'corridor_id': 'CR-005', 'corridor_name': 'Kalma Chowk to Liberty Main Boulevard', 'area_zone': 'Gulberg', 'safety_score': 4.9, 'night_safety_score': 4.2, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 0, 'lat_start': 31.537000, 'lon_start': 74.333000, 'lat_end': 31.510000, 'lon_end': 74.344000, 'notes_aliases': 'kalma liberty gulberg main boulevard mm alam', 'notes': 'Commercial area, lights and traffic'},
    {'corridor_id': 'CR-006', 'corridor_name': 'Canal Road Lahore', 'area_zone': 'Canal', 'safety_score': 4.8, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.590000, 'lon_start': 74.300000, 'lat_end': 31.420000, 'lon_end': 74.250000, 'notes_aliases': 'canal canal bank campus bridge muslim town jail road thokar', 'notes': 'Major arterial route with constant traffic'},
    {'corridor_id': 'CR-007', 'corridor_name': 'Orange Line Ali Town to Thokar', 'area_zone': 'Orange Line South', 'safety_score': 4.6, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 0, 'lat_start': 31.445500, 'lon_start': 74.273500, 'lat_end': 31.455800, 'lon_end': 74.283200, 'notes_aliases': 'ali town thokar niaz baig orange line', 'notes': 'Station corridor with lights/security'},
    {'corridor_id': 'CR-008', 'corridor_name': 'Orange Line Thokar to Chauburji', 'area_zone': 'Orange Line Central', 'safety_score': 4.5, 'night_safety_score': 3.8, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.455800, 'lon_start': 74.283200, 'lat_end': 31.556000, 'lon_end': 74.310000, 'notes_aliases': 'thokar canal view hanjarwal wahdat awan town sabzazar samanabad chauburji', 'notes': 'Public transport corridor'},
    {'corridor_id': 'CR-009', 'corridor_name': 'Orange Line Anarkali to Dera Gujran', 'area_zone': 'Orange Line North', 'safety_score': 4.4, 'night_safety_score': 3.7, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.570000, 'lon_start': 74.310000, 'lat_end': 31.600000, 'lon_end': 74.410000, 'notes_aliases': 'anarkali gpo lakshmi railway station shalimar baghbanpura dera gujran', 'notes': 'Public stations better than side streets'},
    {'corridor_id': 'CR-010', 'corridor_name': 'Mall Road GPO Area', 'area_zone': 'Mall Road', 'safety_score': 4.7, 'night_safety_score': 3.8, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.565000, 'lon_start': 74.310000, 'lat_end': 31.570000, 'lon_end': 74.335000, 'notes_aliases': 'mall road gpo high court anarkali charring cross', 'notes': 'Busy official area, lower late night activity'},
    {'corridor_id': 'CR-011', 'corridor_name': 'Jail Road', 'area_zone': 'Jail Road', 'safety_score': 4.6, 'night_safety_score': 3.8, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.530000, 'lon_start': 74.340000, 'lat_end': 31.555000, 'lon_end': 74.330000, 'notes_aliases': 'jail road services hospital siddique trade center', 'notes': 'Main road safer than back streets'},
    {'corridor_id': 'CR-012', 'corridor_name': 'Main Boulevard Gulberg', 'area_zone': 'Gulberg', 'safety_score': 4.9, 'night_safety_score': 4.2, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.510000, 'lon_start': 74.344000, 'lat_end': 31.532000, 'lon_end': 74.350000, 'notes_aliases': 'main boulevard gulberg liberty hafeez center mm alam', 'notes': 'Commercial lights, active till late'},
    {'corridor_id': 'CR-013', 'corridor_name': 'MM Alam Road', 'area_zone': 'Gulberg', 'safety_score': 4.9, 'night_safety_score': 4.3, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.510000, 'lon_start': 74.350000, 'lat_end': 31.522000, 'lon_end': 74.355000, 'notes_aliases': 'mm alam mini market gulberg', 'notes': 'Well-lit commercial road'},
    {'corridor_id': 'CR-014', 'corridor_name': 'DHA Main Boulevard', 'area_zone': 'DHA', 'safety_score': 4.8, 'night_safety_score': 4.5, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.470000, 'lon_start': 74.380000, 'lat_end': 31.500000, 'lon_end': 74.420000, 'notes_aliases': 'dha phase 3 4 5 y block h block ghazi', 'notes': 'Gated/semi-controlled area'},
    {'corridor_id': 'CR-015', 'corridor_name': 'Cantt / Airport Road', 'area_zone': 'Cantt Airport', 'safety_score': 4.8, 'night_safety_score': 4.5, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.500000, 'lon_start': 74.380000, 'lat_end': 31.520000, 'lon_end': 74.410000, 'notes_aliases': 'cantt airport cavalry askari fortress', 'notes': 'Secure zone, patrolling'},
    {'corridor_id': 'CR-016', 'corridor_name': 'Multan Road Main', 'area_zone': 'Multan Road', 'safety_score': 4.5, 'night_safety_score': 3.5, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.500000, 'lon_start': 74.280000, 'lat_end': 31.565000, 'lon_end': 74.300000, 'notes_aliases': 'multan road samanabad chauburji scheme mor', 'notes': 'Busy road, moderate night score'},
    {'corridor_id': 'CR-017', 'corridor_name': 'Raiwind Road Outer', 'area_zone': 'Raiwind', 'safety_score': 3.5, 'night_safety_score': 2.0, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.390000, 'lon_start': 74.230000, 'lat_end': 31.455000, 'lon_end': 74.283200, 'notes_aliases': 'raiwind adda plot bahria valencia lake city', 'notes': 'Outer road, isolated at night'},
    {'corridor_id': 'CR-018', 'corridor_name': 'Johar Town Main Roads', 'area_zone': 'Johar Town', 'safety_score': 4.1, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.455000, 'lon_start': 74.270000, 'lat_end': 31.480000, 'lon_end': 74.300000, 'notes_aliases': 'johar town emporium expo shaukat khanum ucp', 'notes': 'Main roads okay, inner streets caution'},
    {'corridor_id': 'CR-019', 'corridor_name': 'Johar Town Inner Streets', 'area_zone': 'Johar Town', 'safety_score': 3.8, 'night_safety_score': 2.5, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.455000, 'lon_start': 74.265000, 'lat_end': 31.475000, 'lon_end': 74.285000, 'notes_aliases': 'johar inner streets blocks residential', 'notes': 'Residential, lower night activity'},
    {'corridor_id': 'CR-020', 'corridor_name': 'Baghbanpura Inner Streets', 'area_zone': 'Baghbanpura', 'safety_score': 2.8, 'night_safety_score': 1.5, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 4, 'lat_start': 31.590000, 'lon_start': 74.380000, 'lat_end': 31.605000, 'lon_end': 74.390000, 'notes_aliases': 'baghbanpura galiyan shalimar inner', 'notes': 'Narrow inner streets, avoid late night'},
    {'corridor_id': 'CR-021', 'corridor_name': 'Shadbagh Krishan Nagar Lanes', 'area_zone': 'Shadbagh', 'safety_score': 3.0, 'night_safety_score': 1.8, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 4, 'lat_start': 31.580000, 'lon_start': 74.300000, 'lat_end': 31.600000, 'lon_end': 74.320000, 'notes_aliases': 'shadbagh krishan nagar lanes galiyan', 'notes': 'Inner lanes lower lighting'},
    {'corridor_id': 'CR-022', 'corridor_name': 'Ichhra Inner Mohalla Roads', 'area_zone': 'Ichhra', 'safety_score': 3.2, 'night_safety_score': 1.9, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 4, 'lat_start': 31.545000, 'lon_start': 74.315000, 'lat_end': 31.555000, 'lon_end': 74.330000, 'notes_aliases': 'ichhra inner bazar galiyan rehmanpura', 'notes': 'Busy by day, avoid isolated night lanes'},
    {'corridor_id': 'CR-023', 'corridor_name': 'Model Town Link Road', 'area_zone': 'Model Town', 'safety_score': 4.5, 'night_safety_score': 3.7, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.480000, 'lon_start': 74.320000, 'lat_end': 31.525000, 'lon_end': 74.340000, 'notes_aliases': 'model town link road faisal town', 'notes': 'Good main corridor'},
    {'corridor_id': 'CR-024', 'corridor_name': 'Township College Road', 'area_zone': 'Township', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.450000, 'lon_start': 74.310000, 'lat_end': 31.485000, 'lon_end': 74.330000, 'notes_aliases': 'township college road akbar chowk', 'notes': 'Moderate safe main road'},
    {'corridor_id': 'CR-025', 'corridor_name': 'Wapda Town Main Boulevard', 'area_zone': 'Wapda Town', 'safety_score': 4.1, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.430000, 'lon_start': 74.260000, 'lat_end': 31.455000, 'lon_end': 74.285000, 'notes_aliases': 'wapda town pia society', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-026', 'corridor_name': 'Valencia Main Boulevard', 'area_zone': 'Valencia', 'safety_score': 4.2, 'night_safety_score': 3.1, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.390000, 'lon_start': 74.240000, 'lat_end': 31.420000, 'lon_end': 74.270000, 'notes_aliases': 'valencia khayaban e amin', 'notes': 'Moderate residential arterial'},
    {'corridor_id': 'CR-027', 'corridor_name': 'Bahria Town Main Boulevard', 'area_zone': 'Bahria Town', 'safety_score': 4.4, 'night_safety_score': 3.7, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.360000, 'lon_start': 74.180000, 'lat_end': 31.390000, 'lon_end': 74.220000, 'notes_aliases': 'bahria town sector c d e', 'notes': 'Gated community main roads'},
    {'corridor_id': 'CR-028', 'corridor_name': 'Shalimar Link Road', 'area_zone': 'Shalimar', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.580000, 'lon_start': 74.370000, 'lat_end': 31.600000, 'lon_end': 74.390000, 'notes_aliases': 'shalimar link road mughalpura baghbanpura', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-029', 'corridor_name': 'Mughalpura Main Road', 'area_zone': 'Mughalpura', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.560000, 'lon_start': 74.370000, 'lat_end': 31.585000, 'lon_end': 74.385000, 'notes_aliases': 'mughalpura railway workshop', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-030', 'corridor_name': 'GT Road Lahore', 'area_zone': 'GT Road', 'safety_score': 4.2, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.590000, 'lon_start': 74.350000, 'lat_end': 31.620000, 'lon_end': 74.410000, 'notes_aliases': 'gt road daroghawala shalimar baghbanpura', 'notes': 'Busy main artery'},
    {'corridor_id': 'CR-031', 'corridor_name': 'Ring Road Lahore', 'area_zone': 'Ring Road', 'safety_score': 4.6, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.450000, 'lon_start': 74.250000, 'lat_end': 31.590000, 'lon_end': 74.430000, 'notes_aliases': 'ring road airport dha eastern bypass', 'notes': 'High speed main route'},
    {'corridor_id': 'CR-032', 'corridor_name': 'Lahore Railway Station Area', 'area_zone': 'Railway Station', 'safety_score': 4.1, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.580000, 'lon_start': 74.335000, 'lat_end': 31.590000, 'lon_end': 74.345000, 'notes_aliases': 'railway station lakshmi chowk australia chowk', 'notes': 'Busy but caution at night'},
    {'corridor_id': 'CR-033', 'corridor_name': 'Lakshmi Chowk Food Street Area', 'area_zone': 'Lakshmi', 'safety_score': 4.2, 'night_safety_score': 3.4, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.570000, 'lon_start': 74.325000, 'lat_end': 31.580000, 'lon_end': 74.335000, 'notes_aliases': 'lakshmi chowk food street nisbat road', 'notes': 'Activity till late'},
    {'corridor_id': 'CR-034', 'corridor_name': 'Anarkali Bazaar Main', 'area_zone': 'Anarkali', 'safety_score': 4.0, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.565000, 'lon_start': 74.305000, 'lat_end': 31.575000, 'lon_end': 74.320000, 'notes_aliases': 'anarkali bazar urdu bazar old campus', 'notes': 'Busy day, caution after closure'},
    {'corridor_id': 'CR-035', 'corridor_name': 'Data Darbar Area', 'area_zone': 'Old City', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.580000, 'lon_start': 74.300000, 'lat_end': 31.590000, 'lon_end': 74.315000, 'notes_aliases': 'data darbar bhatti chowk', 'notes': 'Busy religious/commercial area'},
    {'corridor_id': 'CR-036', 'corridor_name': 'Badami Bagh Bus Stand', 'area_zone': 'Badami Bagh', 'safety_score': 3.8, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.600000, 'lon_start': 74.300000, 'lat_end': 31.615000, 'lon_end': 74.325000, 'notes_aliases': 'badami bagh lari adda bus stand', 'notes': 'Crowded; keep caution at night'},
    {'corridor_id': 'CR-037', 'corridor_name': 'Shah Alam Market Area', 'area_zone': 'Shah Alam', 'safety_score': 3.8, 'night_safety_score': 2.5, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.575000, 'lon_start': 74.305000, 'lat_end': 31.590000, 'lon_end': 74.320000, 'notes_aliases': 'shah alam market rang mahal', 'notes': 'Busy day, market lanes close at night'},
    {'corridor_id': 'CR-038', 'corridor_name': 'Garhi Shahu Main Road', 'area_zone': 'Garhi Shahu', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.555000, 'lon_start': 74.340000, 'lat_end': 31.570000, 'lon_end': 74.355000, 'notes_aliases': 'garhi shahu allama iqbal road', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-039', 'corridor_name': 'Allama Iqbal Road', 'area_zone': 'Allama Iqbal Road', 'safety_score': 4.1, 'night_safety_score': 3.1, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.550000, 'lon_start': 74.340000, 'lat_end': 31.580000, 'lon_end': 74.360000, 'notes_aliases': 'allama iqbal road garhi shahu railway', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-040', 'corridor_name': 'Muslim Town Main Boulevard', 'area_zone': 'Muslim Town', 'safety_score': 4.3, 'night_safety_score': 3.4, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.505000, 'lon_start': 74.310000, 'lat_end': 31.535000, 'lon_end': 74.330000, 'notes_aliases': 'muslim town wahdat road campus bridge', 'notes': 'Main road with traffic'},
    {'corridor_id': 'CR-041', 'corridor_name': 'Wahdat Road Main', 'area_zone': 'Wahdat Road', 'safety_score': 4.2, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.490000, 'lon_start': 74.290000, 'lat_end': 31.525000, 'lon_end': 74.320000, 'notes_aliases': 'wahdat road icchra new muslim town', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-042', 'corridor_name': 'Samanabad Main Boulevard', 'area_zone': 'Samanabad', 'safety_score': 4.1, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.530000, 'lon_start': 74.290000, 'lat_end': 31.555000, 'lon_end': 74.310000, 'notes_aliases': 'samanabad main boulevard first roundabout', 'notes': 'Moderate main route'},
    {'corridor_id': 'CR-043', 'corridor_name': 'Sabzazar Main Road', 'area_zone': 'Sabzazar', 'safety_score': 4.0, 'night_safety_score': 2.9, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.500000, 'lon_start': 74.270000, 'lat_end': 31.530000, 'lon_end': 74.295000, 'notes_aliases': 'sabzazar liaqat chowk', 'notes': 'Moderate'},
    {'corridor_id': 'CR-044', 'corridor_name': 'Iqbal Town Main Boulevard', 'area_zone': 'Iqbal Town', 'safety_score': 4.2, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.500000, 'lon_start': 74.280000, 'lat_end': 31.530000, 'lon_end': 74.310000, 'notes_aliases': 'iqbal town moon market kareem block', 'notes': 'Commercial/residential main road'},
    {'corridor_id': 'CR-045', 'corridor_name': 'Kareem Block Market', 'area_zone': 'Iqbal Town', 'safety_score': 4.2, 'night_safety_score': 3.1, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.505000, 'lon_start': 74.285000, 'lat_end': 31.515000, 'lon_end': 74.300000, 'notes_aliases': 'kareem block market iqbal town', 'notes': 'Commercial area'},
    {'corridor_id': 'CR-046', 'corridor_name': 'Gulshan Ravi Main Boulevard', 'area_zone': 'Gulshan Ravi', 'safety_score': 4.0, 'night_safety_score': 2.9, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.540000, 'lon_start': 74.280000, 'lat_end': 31.565000, 'lon_end': 74.300000, 'notes_aliases': 'gulshan ravi main boulevard', 'notes': 'Moderate'},
    {'corridor_id': 'CR-047', 'corridor_name': 'Sanda Main Road', 'area_zone': 'Sanda', 'safety_score': 3.6, 'night_safety_score': 2.4, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.560000, 'lon_start': 74.290000, 'lat_end': 31.580000, 'lon_end': 74.305000, 'notes_aliases': 'sanda islamia park', 'notes': 'Older area, caution at night'},
    {'corridor_id': 'CR-048', 'corridor_name': 'Islampura Main Road', 'area_zone': 'Islampura', 'safety_score': 3.8, 'night_safety_score': 2.6, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.560000, 'lon_start': 74.300000, 'lat_end': 31.580000, 'lon_end': 74.315000, 'notes_aliases': 'islampura sant nagar', 'notes': 'Busy by day, caution night'},
    {'corridor_id': 'CR-049', 'corridor_name': 'Ravi Road Main', 'area_zone': 'Ravi Road', 'safety_score': 3.8, 'night_safety_score': 2.7, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.590000, 'lon_start': 74.295000, 'lat_end': 31.620000, 'lon_end': 74.315000, 'notes_aliases': 'ravi road shahdara timber market', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-050', 'corridor_name': 'Bund Road', 'area_zone': 'Bund Road', 'safety_score': 3.6, 'night_safety_score': 2.4, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.520000, 'lon_start': 74.260000, 'lat_end': 31.610000, 'lon_end': 74.300000, 'notes_aliases': 'bund road truck adda', 'notes': 'Heavy traffic, lower comfort at night'},
    {'corridor_id': 'CR-051', 'corridor_name': 'Gulberg Mini Market', 'area_zone': 'Gulberg', 'safety_score': 4.7, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.515000, 'lon_start': 74.345000, 'lat_end': 31.525000, 'lon_end': 74.355000, 'notes_aliases': 'mini market gulberg', 'notes': 'Active commercial zone'},
    {'corridor_id': 'CR-052', 'corridor_name': 'Hafeez Center / Main Market', 'area_zone': 'Gulberg', 'safety_score': 4.6, 'night_safety_score': 3.9, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.515000, 'lon_start': 74.340000, 'lat_end': 31.530000, 'lon_end': 74.350000, 'notes_aliases': 'hafeez center main market gulberg', 'notes': 'Commercial and busy'},
    {'corridor_id': 'CR-053', 'corridor_name': 'Fortress Stadium / Saddar', 'area_zone': 'Cantt', 'safety_score': 4.6, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.525000, 'lon_start': 74.360000, 'lat_end': 31.540000, 'lon_end': 74.380000, 'notes_aliases': 'fortress stadium saddar cantt', 'notes': 'Secure commercial area'},
    {'corridor_id': 'CR-054', 'corridor_name': 'Cavalry Ground Main', 'area_zone': 'Cavalry', 'safety_score': 4.5, 'night_safety_score': 3.8, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.495000, 'lon_start': 74.355000, 'lat_end': 31.515000, 'lon_end': 74.370000, 'notes_aliases': 'cavalry ground walton', 'notes': 'Good main road'},
    {'corridor_id': 'CR-055', 'corridor_name': 'Walton Road', 'area_zone': 'Walton', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.470000, 'lon_start': 74.350000, 'lat_end': 31.505000, 'lon_end': 74.370000, 'notes_aliases': 'walton road cavalry defence mor', 'notes': 'Moderate'},
    {'corridor_id': 'CR-056', 'corridor_name': 'Peco Road', 'area_zone': 'Peco Road', 'safety_score': 3.9, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.450000, 'lon_start': 74.310000, 'lat_end': 31.490000, 'lon_end': 74.335000, 'notes_aliases': 'peco road township kot lakhpat', 'notes': 'Industrial/commercial, moderate'},
    {'corridor_id': 'CR-057', 'corridor_name': 'Kot Lakhpat Industrial Area', 'area_zone': 'Kot Lakhpat', 'safety_score': 3.6, 'night_safety_score': 2.4, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.450000, 'lon_start': 74.330000, 'lat_end': 31.480000, 'lon_end': 74.355000, 'notes_aliases': 'kot lakhpat industrial estate', 'notes': 'Industrial area, low night safety'},
    {'corridor_id': 'CR-058', 'corridor_name': 'Green Town Main Road', 'area_zone': 'Green Town', 'safety_score': 3.7, 'night_safety_score': 2.6, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.420000, 'lon_start': 74.300000, 'lat_end': 31.455000, 'lon_end': 74.325000, 'notes_aliases': 'green town bagrian', 'notes': 'Moderate by day'},
    {'corridor_id': 'CR-059', 'corridor_name': 'Bagrian Road', 'area_zone': 'Bagrian', 'safety_score': 3.4, 'night_safety_score': 2.2, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.410000, 'lon_start': 74.295000, 'lat_end': 31.440000, 'lon_end': 74.315000, 'notes_aliases': 'bagrian township', 'notes': 'Lower night safety'},
    {'corridor_id': 'CR-060', 'corridor_name': 'College Road Faisal Town', 'area_zone': 'Faisal Town', 'safety_score': 4.1, 'night_safety_score': 3.1, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.480000, 'lon_start': 74.300000, 'lat_end': 31.510000, 'lon_end': 74.330000, 'notes_aliases': 'faisal town college road ucp', 'notes': 'Moderate safe'},
    {'corridor_id': 'CR-061', 'corridor_name': 'UCP / Khayaban-e-Jinnah', 'area_zone': 'UCP Johar', 'safety_score': 4.2, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.445000, 'lon_start': 74.260000, 'lat_end': 31.480000, 'lon_end': 74.300000, 'notes_aliases': 'ucp khayaban e jinnah johar town', 'notes': 'Student/commercial corridor'},
    {'corridor_id': 'CR-062', 'corridor_name': 'Expo Center / Emporium Area', 'area_zone': 'Johar Town', 'safety_score': 4.3, 'night_safety_score': 3.3, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.460000, 'lon_start': 74.260000, 'lat_end': 31.480000, 'lon_end': 74.280000, 'notes_aliases': 'expo center emporium mall abdul haq road', 'notes': 'Commercial and main roads'},
    {'corridor_id': 'CR-063', 'corridor_name': 'Shaukat Khanum Road', 'area_zone': 'Johar Town', 'safety_score': 4.2, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 1, 'lat_start': 31.450000, 'lon_start': 74.250000, 'lat_end': 31.470000, 'lon_end': 74.275000, 'notes_aliases': 'shaukat khanum hospital johar', 'notes': 'Hospital/commercial main road'},
    {'corridor_id': 'CR-064', 'corridor_name': 'PIA Road', 'area_zone': 'PIA Society', 'safety_score': 3.9, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.435000, 'lon_start': 74.260000, 'lat_end': 31.460000, 'lon_end': 74.285000, 'notes_aliases': 'pia road wapda town johar', 'notes': 'Moderate'},
    {'corridor_id': 'CR-065', 'corridor_name': 'Raiwind Road UOL / UMT Side', 'area_zone': 'Raiwind Road', 'safety_score': 3.8, 'night_safety_score': 2.5, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.400000, 'lon_start': 74.220000, 'lat_end': 31.455000, 'lon_end': 74.280000, 'notes_aliases': 'uol umt raiwind road thokar', 'notes': 'Mixed safety, caution at night'},
    {'corridor_id': 'CR-066', 'corridor_name': 'Adda Plot Road', 'area_zone': 'Adda Plot', 'safety_score': 3.4, 'night_safety_score': 2.0, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.360000, 'lon_start': 74.200000, 'lat_end': 31.410000, 'lon_end': 74.240000, 'notes_aliases': 'adda plot raiwind bahria', 'notes': 'Outer isolated at night'},
    {'corridor_id': 'CR-067', 'corridor_name': 'Bedian Road', 'area_zone': 'Bedian', 'safety_score': 3.7, 'night_safety_score': 2.5, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.450000, 'lon_start': 74.420000, 'lat_end': 31.540000, 'lon_end': 74.500000, 'notes_aliases': 'bedian road airport dha phase 6', 'notes': 'Long road, isolated patches'},
    {'corridor_id': 'CR-068', 'corridor_name': 'Barki Road', 'area_zone': 'Barki', 'safety_score': 3.5, 'night_safety_score': 2.2, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.500000, 'lon_start': 74.430000, 'lat_end': 31.600000, 'lon_end': 74.520000, 'notes_aliases': 'barki road paro tangi', 'notes': 'Outer road caution'},
    {'corridor_id': 'CR-069', 'corridor_name': 'DHA Phase 6 Main', 'area_zone': 'DHA Phase 6', 'safety_score': 4.5, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.450000, 'lon_start': 74.420000, 'lat_end': 31.500000, 'lon_end': 74.470000, 'notes_aliases': 'dha phase 6 raya airport', 'notes': 'Good planned area'},
    {'corridor_id': 'CR-070', 'corridor_name': 'Askari XI / Airport Approach', 'area_zone': 'Airport', 'safety_score': 4.6, 'night_safety_score': 4.1, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.500000, 'lon_start': 74.400000, 'lat_end': 31.530000, 'lon_end': 74.440000, 'notes_aliases': 'askari xi airport approach', 'notes': 'Security and main roads'},
    {'corridor_id': 'CR-071', 'corridor_name': 'Harbanspura Canal Side', 'area_zone': 'Harbanspura', 'safety_score': 3.8, 'night_safety_score': 2.7, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.560000, 'lon_start': 74.400000, 'lat_end': 31.590000, 'lon_end': 74.430000, 'notes_aliases': 'harbanspura canal', 'notes': 'Moderate, isolated patches'},
    {'corridor_id': 'CR-072', 'corridor_name': 'Daroghawala / GT Road', 'area_zone': 'Daroghawala', 'safety_score': 3.8, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.590000, 'lon_start': 74.390000, 'lat_end': 31.620000, 'lon_end': 74.420000, 'notes_aliases': 'daroghawala gt road', 'notes': 'Busy traffic, caution night'},
    {'corridor_id': 'CR-073', 'corridor_name': 'Lari Adda to Minar Pakistan', 'area_zone': 'Badami Bagh', 'safety_score': 3.9, 'night_safety_score': 2.9, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.595000, 'lon_start': 74.300000, 'lat_end': 31.610000, 'lon_end': 74.325000, 'notes_aliases': 'lari adda minar pakistan badami bagh', 'notes': 'Crowded transit area'},
    {'corridor_id': 'CR-074', 'corridor_name': 'Shalimar Garden Main', 'area_zone': 'Shalimar', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.585000, 'lon_start': 74.375000, 'lat_end': 31.600000, 'lon_end': 74.395000, 'notes_aliases': 'shalimar garden baghbanpura', 'notes': 'Tourist/main area'},
    {'corridor_id': 'CR-075', 'corridor_name': 'China Scheme Main Road', 'area_zone': 'China Scheme', 'safety_score': 3.7, 'night_safety_score': 2.5, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.590000, 'lon_start': 74.350000, 'lat_end': 31.615000, 'lon_end': 74.370000, 'notes_aliases': 'china scheme gujjarpura', 'notes': 'Moderate'},
    {'corridor_id': 'CR-076', 'corridor_name': 'Gujjarpura Main', 'area_zone': 'Gujjarpura', 'safety_score': 3.5, 'night_safety_score': 2.3, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.590000, 'lon_start': 74.340000, 'lat_end': 31.615000, 'lon_end': 74.365000, 'notes_aliases': 'gujjarpura', 'notes': 'Lower night score'},
    {'corridor_id': 'CR-077', 'corridor_name': 'Bata Pur / Jallo Road', 'area_zone': 'Jallo', 'safety_score': 3.6, 'night_safety_score': 2.4, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 3, 'lat_start': 31.570000, 'lon_start': 74.450000, 'lat_end': 31.600000, 'lon_end': 74.500000, 'notes_aliases': 'jallo bata pur canal', 'notes': 'Outer patches'},
    {'corridor_id': 'CR-078', 'corridor_name': 'Wagah Road', 'area_zone': 'Wagah', 'safety_score': 3.7, 'night_safety_score': 2.5, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.580000, 'lon_start': 74.460000, 'lat_end': 31.600000, 'lon_end': 74.570000, 'notes_aliases': 'wagah border road', 'notes': 'Outer, fewer late-night options'},
    {'corridor_id': 'CR-079', 'corridor_name': 'Sabzazar to Thokar Link', 'area_zone': 'Sabzazar Thokar', 'safety_score': 4.0, 'night_safety_score': 2.9, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.500000, 'lon_start': 74.270000, 'lat_end': 31.455000, 'lon_end': 74.283200, 'notes_aliases': 'sabzazar thokar link', 'notes': 'Moderate'},
    {'corridor_id': 'CR-080', 'corridor_name': 'Scheme Mor / Multan Road', 'area_zone': 'Scheme Mor', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.520000, 'lon_start': 74.285000, 'lat_end': 31.545000, 'lon_end': 74.300000, 'notes_aliases': 'scheme mor multan road', 'notes': 'Busy main junction'},
    {'corridor_id': 'CR-081', 'corridor_name': 'Thokar Bus Terminal Area', 'area_zone': 'Thokar', 'safety_score': 4.1, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.450000, 'lon_start': 74.275000, 'lat_end': 31.460000, 'lon_end': 74.290000, 'notes_aliases': 'thokar niaz baig bus terminal', 'notes': 'Busy terminal area'},
    {'corridor_id': 'CR-082', 'corridor_name': 'LDA Avenue Main', 'area_zone': 'LDA Avenue', 'safety_score': 3.8, 'night_safety_score': 2.6, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.380000, 'lon_start': 74.240000, 'lat_end': 31.430000, 'lon_end': 74.280000, 'notes_aliases': 'lda avenue raiwind road', 'notes': 'Developing area caution'},
    {'corridor_id': 'CR-083', 'corridor_name': 'Eden / Khayaban-e-Amin', 'area_zone': 'Khayaban-e-Amin', 'safety_score': 3.8, 'night_safety_score': 2.7, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 2, 'lat_start': 31.380000, 'lon_start': 74.260000, 'lat_end': 31.420000, 'lon_end': 74.300000, 'notes_aliases': 'khayaban e amin eden', 'notes': 'Residential main moderate'},
    {'corridor_id': 'CR-084', 'corridor_name': 'Lahore Cantt Station Road', 'area_zone': 'Cantt', 'safety_score': 4.5, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.520000, 'lon_start': 74.360000, 'lat_end': 31.540000, 'lon_end': 74.380000, 'notes_aliases': 'cantt station tufail road', 'notes': 'Secure zone'},
    {'corridor_id': 'CR-085', 'corridor_name': 'Tufail Road', 'area_zone': 'Cantt', 'safety_score': 4.5, 'night_safety_score': 4.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 0, 'community_reports': 0, 'lat_start': 31.520000, 'lon_start': 74.365000, 'lat_end': 31.540000, 'lon_end': 74.390000, 'notes_aliases': 'tufail road cantt', 'notes': 'Secure zone'},
    {'corridor_id': 'CR-086', 'corridor_name': 'Queens Road', 'area_zone': 'Queens Road', 'safety_score': 4.3, 'night_safety_score': 3.4, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.555000, 'lon_start': 74.320000, 'lat_end': 31.570000, 'lon_end': 74.335000, 'notes_aliases': 'queens road mozang chuburji', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-087', 'corridor_name': 'Mozang Main Road', 'area_zone': 'Mozang', 'safety_score': 3.9, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.550000, 'lon_start': 74.315000, 'lat_end': 31.565000, 'lon_end': 74.330000, 'notes_aliases': 'mozang chungi', 'notes': 'Older area caution at night'},
    {'corridor_id': 'CR-088', 'corridor_name': 'Temple Road', 'area_zone': 'Temple Road', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.555000, 'lon_start': 74.320000, 'lat_end': 31.570000, 'lon_end': 74.330000, 'notes_aliases': 'temple road', 'notes': 'Moderate'},
    {'corridor_id': 'CR-089', 'corridor_name': 'Lawrence Road', 'area_zone': 'Lawrence Road', 'safety_score': 4.2, 'night_safety_score': 3.3, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.555000, 'lon_start': 74.330000, 'lat_end': 31.570000, 'lon_end': 74.345000, 'notes_aliases': 'lawrence road bagh e jinnah', 'notes': 'Main road'},
    {'corridor_id': 'CR-090', 'corridor_name': 'Davis Road', 'area_zone': 'Davis Road', 'safety_score': 4.1, 'night_safety_score': 3.2, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.560000, 'lon_start': 74.335000, 'lat_end': 31.575000, 'lon_end': 74.345000, 'notes_aliases': 'davis road shimla pahari', 'notes': 'Main road moderate'},
    {'corridor_id': 'CR-091', 'corridor_name': 'Egerton Road', 'area_zone': 'Egerton Road', 'safety_score': 4.2, 'night_safety_score': 3.3, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 1, 'lat_start': 31.560000, 'lon_start': 74.325000, 'lat_end': 31.570000, 'lon_end': 74.340000, 'notes_aliases': 'egerton road aiwan e iqbal', 'notes': 'Main road'},
    {'corridor_id': 'CR-092', 'corridor_name': 'Shimla Pahari Area', 'area_zone': 'Shimla Pahari', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 1, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.560000, 'lon_start': 74.335000, 'lat_end': 31.575000, 'lon_end': 74.350000, 'notes_aliases': 'shimla pahari press club', 'notes': 'Moderate'},
    {'corridor_id': 'CR-093', 'corridor_name': 'Empress Road', 'area_zone': 'Empress Road', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.565000, 'lon_start': 74.330000, 'lat_end': 31.580000, 'lon_end': 74.350000, 'notes_aliases': 'empress road railway headquarters', 'notes': 'Moderate'},
    {'corridor_id': 'CR-094', 'corridor_name': 'Cooper Road', 'area_zone': 'Cooper Road', 'safety_score': 4.0, 'night_safety_score': 3.0, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 2, 'lat_start': 31.560000, 'lon_start': 74.325000, 'lat_end': 31.570000, 'lon_end': 74.335000, 'notes_aliases': 'cooper road', 'notes': 'Moderate'},
    {'corridor_id': 'CR-095', 'corridor_name': 'Mcleod Road', 'area_zone': 'Mcleod Road', 'safety_score': 3.9, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.570000, 'lon_start': 74.320000, 'lat_end': 31.585000, 'lon_end': 74.335000, 'notes_aliases': 'mcleod road lakshmi', 'notes': 'Busy day, caution night'},
    {'corridor_id': 'CR-096', 'corridor_name': 'Nisbat Road', 'area_zone': 'Nisbat Road', 'safety_score': 3.9, 'night_safety_score': 2.8, 'has_street_lights': 1, 'has_cctv': 0, 'is_main_road': 1, 'is_public_transport': 1, 'community_reports': 3, 'lat_start': 31.570000, 'lon_start': 74.325000, 'lat_end': 31.585000, 'lon_end': 74.335000, 'notes_aliases': 'nisbat road lakshmi', 'notes': 'Busy day, caution night'},
    {'corridor_id': 'CR-097', 'corridor_name': 'Circular Road Old City', 'area_zone': 'Old City', 'safety_score': 3.6, 'night_safety_score': 2.4, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 4, 'lat_start': 31.575000, 'lon_start': 74.300000, 'lat_end': 31.600000, 'lon_end': 74.330000, 'notes_aliases': 'circular road delhi gate lohari gate', 'notes': 'Old city, low night comfort'},
    {'corridor_id': 'CR-098', 'corridor_name': 'Lohari Gate / Mochi Gate Lanes', 'area_zone': 'Old City', 'safety_score': 3.2, 'night_safety_score': 1.9, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 4, 'lat_start': 31.575000, 'lon_start': 74.305000, 'lat_end': 31.590000, 'lon_end': 74.320000, 'notes_aliases': 'lohari gate mochi gate inner lanes', 'notes': 'Avoid at night'},
    {'corridor_id': 'CR-099', 'corridor_name': 'Delhi Gate / Walled City Lanes', 'area_zone': 'Walled City', 'safety_score': 3.3, 'night_safety_score': 2.0, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 4, 'lat_start': 31.580000, 'lon_start': 74.300000, 'lat_end': 31.595000, 'lon_end': 74.315000, 'notes_aliases': 'delhi gate walled city lanes', 'notes': 'Narrow lanes, low lighting'},
    {'corridor_id': 'CR-100', 'corridor_name': 'Akbari Mandi / Rang Mahal', 'area_zone': 'Walled City', 'safety_score': 3.3, 'night_safety_score': 2.0, 'has_street_lights': 0, 'has_cctv': 0, 'is_main_road': 0, 'is_public_transport': 1, 'community_reports': 4, 'lat_start': 31.575000, 'lon_start': 74.305000, 'lat_end': 31.590000, 'lon_end': 74.320000, 'notes_aliases': 'akbari mandi rang mahal', 'notes': 'Market closes late but lanes narrow'},
  ];

  static const List<Map<String, dynamic>> _metroData = [
    {'stop_id': 'MB-01', 'stop_name': 'Shahdara Terminal', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.618, 'lon': 74.3142, 'route_order': 1, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Qingqi,Wagon,Rickshaw', 'notes_aliases': 'Shahdara Bus Terminal'},
    {'stop_id': 'MB-02', 'stop_name': 'Niazi Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.612, 'lon': 74.316, 'route_order': 2, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0.689, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-03', 'stop_name': 'Timber Market', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.6065, 'lon': 74.317, 'route_order': 3, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0.612, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-04', 'stop_name': 'Azadi Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5998, 'lon': 74.3188, 'route_order': 4, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0.937, 'interchange_available': 0, 'connected_modes': 'Qingqi,Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-05', 'stop_name': 'Bhatti Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5935, 'lon': 74.3205, 'route_order': 5, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.563, 'interchange_available': 1, 'connected_modes': 'Speedo S16,Qingqi QQ-15/16', 'notes_aliases': 'Bhatti Gate area'},
    {'stop_id': 'MB-06', 'stop_name': 'Katchery', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.588, 'lon': 74.3215, 'route_order': 6, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.111, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': 'District Courts'},
    {'stop_id': 'MB-07', 'stop_name': 'Civil Secretariat', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5828, 'lon': 74.3225, 'route_order': 7, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.112, 'interchange_available': 1, 'connected_modes': 'Speedo S6,Qingqi', 'notes_aliases': ''},
    {'stop_id': 'MB-08', 'stop_name': 'MAO College', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5772, 'lon': 74.3235, 'route_order': 8, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.334, 'interchange_available': 1, 'connected_modes': 'Orange Line-Anarkali,Speedo', 'notes_aliases': 'KEY interchange with OL'},
    {'stop_id': 'MB-09', 'stop_name': 'Janazgah', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5718, 'lon': 74.3248, 'route_order': 9, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0.695, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-10', 'stop_name': 'Qartaba Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5665, 'lon': 74.3258, 'route_order': 10, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 0.856, 'interchange_available': 1, 'connected_modes': 'Speedo S9/S10,Qingqi', 'notes_aliases': ''},
    {'stop_id': 'MB-11', 'stop_name': 'Shama', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5605, 'lon': 74.3265, 'route_order': 11, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.068, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-12', 'stop_name': 'Ichra', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5545, 'lon': 74.3272, 'route_order': 12, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.098, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-13/14', 'notes_aliases': 'Ichra Bazaar feeder'},
    {'stop_id': 'MB-13', 'stop_name': 'Canal', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.549, 'lon': 74.328, 'route_order': 13, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.125, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-11/12,Speedo S10', 'notes_aliases': 'DHA feeder point'},
    {'stop_id': 'MB-14', 'stop_name': 'Qaddafi Stadium', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.543, 'lon': 74.33, 'route_order': 14, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.016, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-15', 'stop_name': 'Kalma Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.537, 'lon': 74.333, 'route_order': 15, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.002, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-07/08,Speedo S7/S30', 'notes_aliases': 'Gulberg feeder'},
    {'stop_id': 'MB-16', 'stop_name': 'Model Town', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.53, 'lon': 74.3355, 'route_order': 16, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.779, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-05/06,Speedo S7/S25', 'notes_aliases': 'Johar Town feeder'},
    {'stop_id': 'MB-17', 'stop_name': 'Naseerabad', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5235, 'lon': 74.3375, 'route_order': 17, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.223, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'MB-18', 'stop_name': 'Ittefaq Hospital', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5172, 'lon': 74.3392, 'route_order': 18, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.229, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-47', 'notes_aliases': 'Ittefaq Colony feeder'},
    {'stop_id': 'MB-19', 'stop_name': 'Qainchi', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5108, 'lon': 74.3408, 'route_order': 19, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.487, 'interchange_available': 1, 'connected_modes': 'Speedo S32,Qingqi QQ-35', 'notes_aliases': 'Township feeder'},
    {'stop_id': 'MB-20', 'stop_name': 'Ghazi Chowk', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.5042, 'lon': 74.3425, 'route_order': 20, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.892, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-09/10,Speedo S8/S22', 'notes_aliases': 'Faisal Town feeder'},
    {'stop_id': 'MB-21', 'stop_name': 'Chungi Amar Sidhu', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.4975, 'lon': 74.344, 'route_order': 21, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.916, 'interchange_available': 1, 'connected_modes': 'Speedo S8,Qingqi QQ-33', 'notes_aliases': 'DHA Ph4 feeder'},
    {'stop_id': 'MB-22', 'stop_name': 'Kamahan', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.491, 'lon': 74.3455, 'route_order': 22, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.306, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-48', 'notes_aliases': 'Kamahan village'},
    {'stop_id': 'MB-23', 'stop_name': 'Atari Saroba', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.4845, 'lon': 74.347, 'route_order': 23, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.264, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-24', 'stop_name': 'Nishtar Colony', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.4778, 'lon': 74.3485, 'route_order': 24, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.304, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-34', 'notes_aliases': ''},
    {'stop_id': 'MB-25', 'stop_name': 'Youhanabad', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.471, 'lon': 74.35, 'route_order': 25, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.217, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-31/32', 'notes_aliases': 'Youhanabad Colony,Township'},
    {'stop_id': 'MB-26', 'stop_name': 'Dullu Khurd', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.4645, 'lon': 74.3515, 'route_order': 26, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.109, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'MB-27', 'stop_name': 'Gajjumata Terminal', 'transport_mode': 'Metro Bus', 'station_type': 'Surface', 'lat': 31.4578, 'lon': 74.353, 'route_order': 27, 'base_fare': 30, 'student_fare': 15, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 23, 'dist_from_prev_km': 1.113, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-03/04,Wagon', 'notes_aliases': 'Southern Terminus'},
  ];

  static const List<Map<String, dynamic>> _orangeLineData = [
    {'stop_id': 'OL-01', 'stop_name': 'Ali Town Terminal', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.4455, 'lon': 74.2735, 'route_order': 1, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Qingqi,Speedo,Wagon', 'notes_aliases': 'Southern Terminus'},
    {'stop_id': 'OL-02', 'stop_name': 'Thokar Niaz Baig', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.4558, 'lon': 74.2832, 'route_order': 2, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 2.165, 'interchange_available': 1, 'connected_modes': 'Speedo S19/20/21,Qingqi QQ-19/20', 'notes_aliases': ''},
    {'stop_id': 'OL-03', 'stop_name': 'Canal View', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.4655, 'lon': 74.2932, 'route_order': 3, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.641, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-04', 'stop_name': 'Hanjarwal', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.475, 'lon': 74.301, 'route_order': 4, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.103, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-05', 'stop_name': 'Wahdat Road', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.4845, 'lon': 74.3092, 'route_order': 5, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.348, 'interchange_available': 1, 'connected_modes': 'Speedo S22,Qingqi QQ-28', 'notes_aliases': ''},
    {'stop_id': 'OL-06', 'stop_name': 'Awan Town', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.494, 'lon': 74.3175, 'route_order': 6, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.062, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-30', 'notes_aliases': ''},
    {'stop_id': 'OL-07', 'stop_name': 'Sabzazar', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5038, 'lon': 74.3258, 'route_order': 7, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.264, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-29/46', 'notes_aliases': 'Sabzazar Colony'},
    {'stop_id': 'OL-08', 'stop_name': 'Khatam-e-Nabuwat', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.508, 'lon': 74.3295, 'route_order': 8, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.067, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-46', 'notes_aliases': ''},
    {'stop_id': 'OL-09', 'stop_name': 'Salahudin Road', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5132, 'lon': 74.3338, 'route_order': 9, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.016, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-45', 'notes_aliases': 'Kot Lakhpat feeder'},
    {'stop_id': 'OL-10', 'stop_name': 'Bund Road', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5228, 'lon': 74.3418, 'route_order': 10, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.939, 'interchange_available': 1, 'connected_modes': 'Speedo S15,Qingqi QQ-44', 'notes_aliases': ''},
    {'stop_id': 'OL-11', 'stop_name': 'Samanabad', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5325, 'lon': 74.3498, 'route_order': 11, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.96, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-25/26,Speedo', 'notes_aliases': 'Samanabad Colony'},
    {'stop_id': 'OL-12', 'stop_name': 'Gulshan-e-Ravi', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.542, 'lon': 74.3578, 'route_order': 12, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.015, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-27', 'notes_aliases': ''},
    {'stop_id': 'OL-13', 'stop_name': 'Chauburji', 'transport_mode': 'Orange Line', 'station_type': 'Underground', 'lat': 31.5495, 'lon': 74.3635, 'route_order': 13, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.028, 'interchange_available': 1, 'connected_modes': 'Speedo S9,Qingqi QQ-39/40', 'notes_aliases': 'Mozang area'},
    {'stop_id': 'OL-14', 'stop_name': 'Anarkali', 'transport_mode': 'Orange Line', 'station_type': 'Underground', 'lat': 31.5682, 'lon': 74.3582, 'route_order': 14, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.412, 'interchange_available': 1, 'connected_modes': 'Metro Bus MAO College,Speedo S6', 'notes_aliases': 'KEY interchange'},
    {'stop_id': 'OL-15', 'stop_name': 'GPO', 'transport_mode': 'Orange Line', 'station_type': 'Underground', 'lat': 31.5622, 'lon': 74.374, 'route_order': 15, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.713, 'interchange_available': 1, 'connected_modes': 'Speedo S6,Qingqi QQ-38', 'notes_aliases': 'Mall Road feeder'},
    {'stop_id': 'OL-16', 'stop_name': 'Lakshmi', 'transport_mode': 'Orange Line', 'station_type': 'Underground', 'lat': 31.5678, 'lon': 74.3778, 'route_order': 16, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.053, 'interchange_available': 0, 'connected_modes': 'Rickshaw', 'notes_aliases': ''},
    {'stop_id': 'OL-17', 'stop_name': 'Railway Station', 'transport_mode': 'Orange Line', 'station_type': 'Underground', 'lat': 31.5728, 'lon': 74.3818, 'route_order': 17, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.844, 'interchange_available': 1, 'connected_modes': 'Speedo S9/S23/S31,Wagon,Train', 'notes_aliases': 'Lahore Junction'},
    {'stop_id': 'OL-18', 'stop_name': 'Sultanpura', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5782, 'lon': 74.3862, 'route_order': 18, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.075, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-19', 'stop_name': 'UET', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5835, 'lon': 74.3908, 'route_order': 19, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.118, 'interchange_available': 1, 'connected_modes': 'Speedo S2,Qingqi QQ-23/24', 'notes_aliases': ''},
    {'stop_id': 'OL-20', 'stop_name': 'Baghbanpura', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5888, 'lon': 74.3958, 'route_order': 20, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.208, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-41', 'notes_aliases': ''},
    {'stop_id': 'OL-21', 'stop_name': 'Shalamar Garden', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.594, 'lon': 74.401, 'route_order': 21, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.146, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-41', 'notes_aliases': ''},
    {'stop_id': 'OL-22', 'stop_name': 'Pakistan Mint', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.5992, 'lon': 74.4058, 'route_order': 22, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.027, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-23', 'stop_name': 'Mahmood Booti', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.6042, 'lon': 74.4108, 'route_order': 23, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.932, 'interchange_available': 0, 'connected_modes': 'Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-24', 'stop_name': 'Salamatpura', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.6142, 'lon': 74.4208, 'route_order': 24, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.048, 'interchange_available': 1, 'connected_modes': 'Speedo S11,Qingqi', 'notes_aliases': ''},
    {'stop_id': 'OL-25', 'stop_name': 'Islam Park', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.6092, 'lon': 74.4158, 'route_order': 25, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 0.971, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-42', 'notes_aliases': ''},
    {'stop_id': 'OL-26', 'stop_name': 'Dera Gujran Terminal', 'transport_mode': 'Orange Line', 'station_type': 'Elevated', 'lat': 31.6192, 'lon': 74.4258, 'route_order': 26, 'base_fare': 20, 'student_fare': 10, 'card_deposit': 200, 'first_service': '05:30', 'last_service': '23:30', 'headway_min': 5, 'dist_from_prev_km': 1.066, 'interchange_available': 1, 'connected_modes': 'Qingqi QQ-42/43,Wagon', 'notes_aliases': 'Northern Terminus'},
  ];

  static const List<Map<String, dynamic>> _speedoData = [
    {'route_id': 'SP-01', 'route_name': 'Daroghawala - Airport', 'from_terminal': 'Daroghawala', 'to_terminal': 'Allama Iqbal Airport', 'via_key_stops': 'GT Road, Shalimar Link Road', 'approx_length_km': 14.5, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-02', 'route_name': 'Daroghawala - Lari Adda (via UET)', 'from_terminal': 'Daroghawala', 'to_terminal': 'Lari Adda', 'via_key_stops': 'Chamra Mandi, Cooper Store, UET, Shalimar Chowk', 'approx_length_km': 12, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-UET', 'is_new_route': 0},
    {'route_id': 'SP-03', 'route_name': 'Shimla Pahari - Mughalpura', 'from_terminal': 'Shimla Pahari', 'to_terminal': 'Mughalpura', 'via_key_stops': 'Shimla Pahari Bazaar', 'approx_length_km': 6, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-04', 'route_name': 'Cooper Store - Mughalpura', 'from_terminal': 'Cooper Store', 'to_terminal': 'Mughalpura', 'via_key_stops': 'GT Road', 'approx_length_km': 7, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-05', 'route_name': 'Singhpura - Mughalpura', 'from_terminal': 'Singhpura', 'to_terminal': 'Mughalpura', 'via_key_stops': 'Shadbagh', 'approx_length_km': 5, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-06', 'route_name': 'RA Bazar - Civil Secretariat', 'from_terminal': 'RA Bazar', 'to_terminal': 'Civil Secretariat', 'via_key_stops': 'Cantonment, McLeod Road', 'approx_length_km': 9, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Civil Sec', 'connects_orange_line': 'Yes-GPO/Anarkali', 'is_new_route': 0},
    {'route_id': 'SP-07', 'route_name': 'Bagrian - Kalma Chowk', 'from_terminal': 'Bagrian', 'to_terminal': 'Kalma Chowk', 'via_key_stops': 'Johar Town, Model Town', 'approx_length_km': 18, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Kalma/Model/Ghazi', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-08', 'route_name': 'Fauji Foundation - Chungi Amar Sidhu', 'from_terminal': 'Fauji Foundation', 'to_terminal': 'Chungi Amar Sidhu', 'via_key_stops': 'DHA Ph1, Ghazi Chowk', 'approx_length_km': 15, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Ghazi/Chungi', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-09', 'route_name': 'Railway Station - Sham Nagar', 'from_terminal': 'Railway Station', 'to_terminal': 'Sham Nagar', 'via_key_stops': 'Mozang, Chauburji, Qartaba', 'approx_length_km': 8, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Qartaba', 'connects_orange_line': 'Yes-Railway/Chauburji', 'is_new_route': 0},
    {'route_id': 'SP-10', 'route_name': 'Multan Chungi - Qartaba Chowk', 'from_terminal': 'Multan Chungi', 'to_terminal': 'Qartaba Chowk', 'via_key_stops': 'Gajjumata, Youhanabad, Qartaba', 'approx_length_km': 12, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Qartaba/Canal/Ichra', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-11', 'route_name': 'Niazi Interchange - Salamatpura', 'from_terminal': 'Niazi Interchange', 'to_terminal': 'Salamatpura', 'via_key_stops': 'Ring Road North', 'approx_length_km': 10, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Salamatpura', 'is_new_route': 0},
    {'route_id': 'SP-12', 'route_name': 'RA Bazar - Daroghawala', 'from_terminal': 'RA Bazar', 'to_terminal': 'Daroghawala', 'via_key_stops': 'Cantt, GT Road', 'approx_length_km': 14, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-13', 'route_name': 'Bata Pur - Daroghawala', 'from_terminal': 'Bata Pur', 'to_terminal': 'Daroghawala', 'via_key_stops': 'Shahdara, GT Road', 'approx_length_km': 12, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-14', 'route_name': 'Quaid-e-Azam Interchange - Airport', 'from_terminal': 'Quaid-e-Azam Interchange', 'to_terminal': 'Allama Iqbal Airport', 'via_key_stops': 'Walton Road', 'approx_length_km': 8, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-15', 'route_name': 'Ravi Road - Band Road', 'from_terminal': 'Ravi Road', 'to_terminal': 'Band Road', 'via_key_stops': 'Shahdara Bridge, Bund Road OL', 'approx_length_km': 9, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Shahdara', 'connects_orange_line': 'Yes-Bund Road', 'is_new_route': 0},
    {'route_id': 'SP-16', 'route_name': 'Shahdara - Bhatti Chowk', 'from_terminal': 'Shahdara Terminal', 'to_terminal': 'Bhatti Chowk', 'via_key_stops': 'GT Road, Circular Road', 'approx_length_km': 11, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Both Terminals', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-17', 'route_name': 'Saggian Bridge - Shahdara Terminal', 'from_terminal': 'Saggian Bridge', 'to_terminal': 'Shahdara Terminal', 'via_key_stops': 'Saggian, Ravi Bridge', 'approx_length_km': 7, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Shahdara', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-18', 'route_name': 'Airport - Shahdara Terminal', 'from_terminal': 'Allama Iqbal Airport', 'to_terminal': 'Shahdara Terminal', 'via_key_stops': 'GT Road, Defence Road', 'approx_length_km': 22, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Shahdara', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-19', 'route_name': 'Depot Chowk - Thokar', 'from_terminal': 'Depot Chowk', 'to_terminal': 'Thokar Niaz Baig', 'via_key_stops': 'Bahria Town Entry, Barki Road', 'approx_length_km': 16, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Thokar', 'is_new_route': 0},
    {'route_id': 'SP-20', 'route_name': 'Depot Chowk - Thokar (Alt)', 'from_terminal': 'Depot Chowk', 'to_terminal': 'Thokar Niaz Baig', 'via_key_stops': 'Canal Road, Ring Road', 'approx_length_km': 15, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Thokar', 'is_new_route': 0},
    {'route_id': 'SP-21', 'route_name': 'Valencia Town - Thokar', 'from_terminal': 'Valencia Town', 'to_terminal': 'Thokar Niaz Baig', 'via_key_stops': 'Valencia, Ali Town', 'approx_length_km': 12, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Thokar/AliTown', 'is_new_route': 0},
    {'route_id': 'SP-22', 'route_name': 'Multan Chungi - Ghazi Chowk', 'from_terminal': 'Multan Chungi', 'to_terminal': 'Ghazi Chowk', 'via_key_stops': 'Wahdat Road OL, Ferozepur Road', 'approx_length_km': 10, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Ghazi', 'connects_orange_line': 'Yes-Wahdat', 'is_new_route': 0},
    {'route_id': 'SP-23', 'route_name': 'RA Bazar - Railway Station', 'from_terminal': 'RA Bazar', 'to_terminal': 'Railway Station', 'via_key_stops': 'Cantonment, Railway Road', 'approx_length_km': 6, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Railway', 'is_new_route': 0},
    {'route_id': 'SP-24', 'route_name': 'RA Bazar - Daroghawala (Alt)', 'from_terminal': 'RA Bazar', 'to_terminal': 'Daroghawala', 'via_key_stops': 'Shahdara, GT Road Alt', 'approx_length_km': 15, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-25', 'route_name': 'Model Town Loop', 'from_terminal': 'Model Town', 'to_terminal': 'Model Town (Circular)', 'via_key_stops': 'Model Town Market, LDA Ave', 'approx_length_km': 8, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Model Town', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-26', 'route_name': '7-Up Stop - Faisal Ghuman Chowk', 'from_terminal': '7-Up Stop', 'to_terminal': 'Faisal Ghuman Chowk', 'via_key_stops': 'Raiwind Road', 'approx_length_km': 9, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-27', 'route_name': 'Girja Chowk - Defence Mor', 'from_terminal': 'Girja Chowk', 'to_terminal': 'Defence Mor', 'via_key_stops': 'Cantt, Tufail Road', 'approx_length_km': 7, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-28', 'route_name': 'Doctor Hospital - Expo Center', 'from_terminal': 'Doctor Hospital', 'to_terminal': 'Expo Center', 'via_key_stops': 'Johar Town, Canal Road', 'approx_length_km': 11, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-29', 'route_name': 'Depot Chowk - Rehmat Chowk', 'from_terminal': 'Depot Chowk', 'to_terminal': 'Rehmat Chowk', 'via_key_stops': 'Barki Road, Rehmat Chowk', 'approx_length_km': 10, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-30', 'route_name': 'RA Bazar - Scheme Morr', 'from_terminal': 'RA Bazar', 'to_terminal': 'Scheme Morr', 'via_key_stops': 'Kalma Chowk, Scheme Morr', 'approx_length_km': 10, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Kalma', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-31', 'route_name': 'Lari Adda - Airport', 'from_terminal': 'Lari Adda', 'to_terminal': 'Allama Iqbal Airport', 'via_key_stops': 'Railway Station OL, GT Road', 'approx_length_km': 14, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Railway', 'is_new_route': 0},
    {'route_id': 'SP-32', 'route_name': 'RA Bazar - Depot Chowk', 'from_terminal': 'RA Bazar', 'to_terminal': 'Depot Chowk', 'via_key_stops': 'Qainchi, DHA Lahore', 'approx_length_km': 13, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Qainchi', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-33', 'route_name': 'Saddar Bazar - Sherpao Bridge', 'from_terminal': 'Saddar Bazar', 'to_terminal': 'Sherpao Bridge', 'via_key_stops': 'Cantt, Jail Road', 'approx_length_km': 8, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-34', 'route_name': 'RA Bazar - Dharampura', 'from_terminal': 'RA Bazar', 'to_terminal': 'Dharampura', 'via_key_stops': 'Shadbagh, Dharampura', 'approx_length_km': 9, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 0},
    {'route_id': 'SP-35', 'route_name': 'DHA Ph6 - Chungi Amar Sidhu', 'from_terminal': 'DHA Phase 6 Gate', 'to_terminal': 'Chungi Amar Sidhu MB', 'via_key_stops': 'DHA Ph6, Ph5, Bedian Road', 'approx_length_km': 14, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Chungi', 'connects_orange_line': 'No', 'is_new_route': 1},
    {'route_id': 'SP-36', 'route_name': 'DHA Ph7/8 - Thokar OL', 'from_terminal': 'DHA Phase 8 Roundabout', 'to_terminal': 'Thokar Niaz Baig OL', 'via_key_stops': 'DHA Ph8, Ph7, Bedian Rd, Ring Road', 'approx_length_km': 12, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Thokar', 'is_new_route': 1},
    {'route_id': 'SP-37', 'route_name': 'Androon Shehar Circular', 'from_terminal': 'Bhatti Chowk', 'to_terminal': 'Bhatti Chowk (Loop)', 'via_key_stops': 'Lohari Gate, Delhi Gate, Mochi Gate, Akbari Mandi, Mori Gate', 'approx_length_km': 7, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Bhatti', 'connects_orange_line': 'Yes-GPO/Anarkali', 'is_new_route': 1},
    {'route_id': 'SP-38', 'route_name': 'Johar Town Deep - Kalma', 'from_terminal': 'Johar Town Ph2 Block L', 'to_terminal': 'Kalma Chowk MB', 'via_key_stops': 'Johar Town Ph2, Block R, Expo Center', 'approx_length_km': 9, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'Yes-Kalma', 'connects_orange_line': 'No', 'is_new_route': 1},
    {'route_id': 'SP-39', 'route_name': 'Cantt Internal - RA Bazar', 'from_terminal': 'Sarwar Road Cantt', 'to_terminal': 'RA Bazar', 'via_key_stops': 'Cantt Station, Zarrar Shaheed Road, McLeod', 'approx_length_km': 7, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes-Railway', 'is_new_route': 1},
    {'route_id': 'SP-40', 'route_name': 'Lari Adda - Walled City Deep', 'from_terminal': 'Lari Adda', 'to_terminal': 'Mori Gate', 'via_key_stops': 'Badami Bagh, Lahori Gate, Shah Alami', 'approx_length_km': 5, 'base_fare': 20, 'transfer_fare': 5, 'card_deposit': 130, 'first_service': '06:00', 'last_service': '23:00', 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'is_new_route': 1},
  ];

  static const List<Map<String, dynamic>> _qingqiData = [
    {'route_id': 'QQ-01', 'from_stop': 'Shahdara Terminal', 'to_stop': 'Shahdara Bagh', 'via_landmarks': 'Shahdara Main Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-02', 'from_stop': 'Shahdara Terminal', 'to_stop': 'Shahdara Town', 'via_landmarks': 'Township Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-03', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Multan Chungi', 'via_landmarks': 'Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-04', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Ferozepur Road', 'via_landmarks': 'Multan Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-05', 'from_stop': 'Model Town Metro', 'to_stop': 'Model Town Society', 'via_landmarks': 'Model Town Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Model Town', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-06', 'from_stop': 'Model Town Metro', 'to_stop': 'Johar Town', 'via_landmarks': 'Johar Town Phase 1', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Model Town', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-07', 'from_stop': 'Kalma Chowk', 'to_stop': 'Gulberg III', 'via_landmarks': 'MM Alam Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-08', 'from_stop': 'Kalma Chowk', 'to_stop': 'Garden Town', 'via_landmarks': 'Garden Town Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-09', 'from_stop': 'Ghazi Chowk', 'to_stop': 'Faisal Town', 'via_landmarks': 'Faisal Town Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-10', 'from_stop': 'Ghazi Chowk', 'to_stop': 'Johar Town Phase 2', 'via_landmarks': 'Johar Town Ph2', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-11', 'from_stop': 'Canal MB Station', 'to_stop': 'DHA Phase 2', 'via_landmarks': 'DHA Ph2 Main Blvd', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Canal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-12', 'from_stop': 'Canal MB Station', 'to_stop': 'Gulberg Main', 'via_landmarks': 'Gulberg Main Blvd', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Canal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-13', 'from_stop': 'Ichra Metro', 'to_stop': 'Ichra Bazaar', 'via_landmarks': 'Ichra Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Ichra', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-14', 'from_stop': 'Ichra Metro', 'to_stop': 'Mozang Chungi', 'via_landmarks': 'Mozang Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Ichra', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-15', 'from_stop': 'Bhatti Chowk', 'to_stop': 'Data Darbar', 'via_landmarks': 'Circular Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-16', 'from_stop': 'Bhatti Chowk', 'to_stop': 'Walled City', 'via_landmarks': 'Akbari Mandi, Lohari', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-17', 'from_stop': 'Ali Town Terminal', 'to_stop': 'Raiwind Road Colonies', 'via_landmarks': 'Raiwind Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Ali Town', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-18', 'from_stop': 'Ali Town Terminal', 'to_stop': 'DHA Phase 7', 'via_landmarks': 'DHA Ph7 Gate', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Ali Town', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-19', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'DHA Phase 6', 'via_landmarks': 'DHA Ph6 Main', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Thokar', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-20', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'Bahria Town', 'via_landmarks': 'Bahria Town Entry', 'approx_fare': 45, 'fare_type': 'Negotiated/Zone', 'distance_km': 7, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Thokar', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-21', 'from_stop': 'Anarkali OL Station', 'to_stop': 'Walled City (Bhati Gate)', 'via_landmarks': 'Bhati Gate, Shah Alami', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-22', 'from_stop': 'Anarkali OL Station', 'to_stop': 'PU Old Campus', 'via_landmarks': 'Nila Gumbad, PU', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-23', 'from_stop': 'UET Station', 'to_stop': 'Gulberg III', 'via_landmarks': 'Jail Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'UET', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-24', 'from_stop': 'UET Station', 'to_stop': 'Liberty Market', 'via_landmarks': 'Gulberg Liberty', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'UET', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-25', 'from_stop': 'Samanabad OL', 'to_stop': 'Samanabad Colony', 'via_landmarks': 'Samanabad Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Samanabad', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-26', 'from_stop': 'Samanabad OL', 'to_stop': 'Firdous Market', 'via_landmarks': 'Firdous Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Samanabad', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-27', 'from_stop': 'Gulshan-e-Ravi OL', 'to_stop': 'Gulshan-e-Ravi Colony', 'via_landmarks': 'GER Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Gulshan-e-Ravi', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-28', 'from_stop': 'Wahdat Road OL', 'to_stop': 'Wahdat Colony', 'via_landmarks': 'Wahdat Road Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Wahdat Road', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-29', 'from_stop': 'Sabzazar OL', 'to_stop': 'Sabzazar Colony', 'via_landmarks': 'Sabzazar Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Sabzazar', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-30', 'from_stop': 'Awan Town OL', 'to_stop': 'Awan Town Colony', 'via_landmarks': 'Awan Town Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Awan Town', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-31', 'from_stop': 'Youhanabad MB', 'to_stop': 'Youhanabad Colony', 'via_landmarks': 'Youhanabad Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Youhanabad', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-32', 'from_stop': 'Youhanabad MB', 'to_stop': 'Township', 'via_landmarks': 'Township Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Youhanabad', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-33', 'from_stop': 'Chungi Amar Sidhu', 'to_stop': 'DHA Phase 4', 'via_landmarks': 'DHA Ph4 Commercial', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-34', 'from_stop': 'Nishtar Colony MB', 'to_stop': 'Nishtar Colony', 'via_landmarks': 'Nishtar Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nishtar Colony', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-35', 'from_stop': 'Qainchi MB', 'to_stop': 'Township', 'via_landmarks': 'Township Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-36', 'from_stop': 'Railway Station OL', 'to_stop': 'Mozang', 'via_landmarks': 'Mozang Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'Railway Station', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-37', 'from_stop': 'Railway Station OL', 'to_stop': 'Badami Bagh', 'via_landmarks': 'Badami Bagh Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': 'Railway Station', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-38', 'from_stop': 'GPO Station OL', 'to_stop': 'The Mall Road', 'via_landmarks': 'Mall Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-39', 'from_stop': 'Chauburji OL', 'to_stop': 'Mozang Chungi', 'via_landmarks': 'Mozang Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Qartaba Chowk', 'nearest_ol_stn': 'Chauburji', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-40', 'from_stop': 'Chauburji OL', 'to_stop': 'Sham Nagar', 'via_landmarks': 'Sham Nagar Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Qartaba Chowk', 'nearest_ol_stn': 'Chauburji', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-41', 'from_stop': 'Shalamar OL', 'to_stop': 'Baghbanpura Colony', 'via_landmarks': 'Baghbanpura Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Shalamar Garden', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-42', 'from_stop': 'Dera Gujran', 'to_stop': 'Islam Park Colony', 'via_landmarks': 'Islam Park Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Dera Gujran', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-43', 'from_stop': 'Dera Gujran', 'to_stop': 'Shahdara Town', 'via_landmarks': 'Dera Gujran Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': 'Dera Gujran', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-44', 'from_stop': 'Bund Road OL', 'to_stop': 'Shahpur Kanjran', 'via_landmarks': 'Bund Road Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Bund Road', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-45', 'from_stop': 'Salahudin OL', 'to_stop': 'Kot Lakhpat', 'via_landmarks': 'Salahudin Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Salahudin Road', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-46', 'from_stop': 'Khatam-e-Nabuwat', 'to_stop': 'Sabzazar Ext', 'via_landmarks': 'Extension Area', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Khatam-e-Nabuwat', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-47', 'from_stop': 'Ittefaq Hospital MB', 'to_stop': 'Ittefaq Colony', 'via_landmarks': 'Ittefaq Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Ittefaq Hospital', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-48', 'from_stop': 'Kamahan MB', 'to_stop': 'Kamahan Village', 'via_landmarks': 'Kamahan Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Kamahan', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-49', 'from_stop': 'Civil Secretariat MB', 'to_stop': 'Shadman', 'via_landmarks': 'Shadman Colony', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Civil Secretariat', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-50', 'from_stop': 'MAO College MB', 'to_stop': 'Anarkali Bazaar', 'via_landmarks': 'Anarkali Market', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-51', 'from_stop': 'Chungi Amar Sidhu', 'to_stop': 'DHA Phase 5', 'via_landmarks': 'DHA Ph5 Main Blvd', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-52', 'from_stop': 'Chungi Amar Sidhu', 'to_stop': 'DHA Phase 6 Gate', 'via_landmarks': 'Bedian Road', 'approx_fare': 40, 'fare_type': 'Negotiated/Zone', 'distance_km': 6, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-53', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'DHA Phase 8', 'via_landmarks': 'DHA Ph8 Roundabout', 'approx_fare': 45, 'fare_type': 'Negotiated/Zone', 'distance_km': 7, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Thokar', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-54', 'from_stop': 'Ali Town Terminal', 'to_stop': 'DHA Phase 9 / IVY Green', 'via_landmarks': 'Raiwind Road Ext', 'approx_fare': 60, 'fare_type': 'Negotiated/Zone', 'distance_km': 9, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Ali Town', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-55', 'from_stop': 'GPO Station OL', 'to_stop': 'Androon Shehar - Delhi Gate', 'via_landmarks': 'Delhi Gate, Gumti Bazaar', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-56', 'from_stop': 'Bhatti Chowk', 'to_stop': 'Androon Shehar - Mochi Gate', 'via_landmarks': 'Mochi Gate, Rang Mahal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-57', 'from_stop': 'Bhatti Chowk', 'to_stop': 'Androon Shehar - Mori Gate', 'via_landmarks': 'Akbari Mandi, Mori Gate', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-58', 'from_stop': 'Anarkali OL', 'to_stop': 'Androon Shehar - Lohari Gate', 'via_landmarks': 'Lohari Gate, Kucha Chalan', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'MAO College', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-59', 'from_stop': 'Ghazi Chowk', 'to_stop': 'Johar Town Ph2 Block L', 'via_landmarks': 'Block L, Block P', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-60', 'from_stop': 'Ghazi Chowk', 'to_stop': 'Johar Town Ph2 Block R', 'via_landmarks': 'Block R, Block Q', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-61', 'from_stop': 'Kalma Chowk', 'to_stop': 'Johar Town Ph1 Deep', 'via_landmarks': 'Block E3, E2', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-62', 'from_stop': 'Model Town Metro', 'to_stop': 'Township Deep', 'via_landmarks': 'Township Chowk, Peoples Colony', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Model Town', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-63', 'from_stop': 'Qainchi MB', 'to_stop': 'Township Bazaar', 'via_landmarks': 'Township Market, Peoples Colony', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-64', 'from_stop': 'RA Bazar Cantt', 'to_stop': 'Cantt Internal - Sarwar Road', 'via_landmarks': 'Sarwar Road, Tufail Road', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Railway Station', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-65', 'from_stop': 'RA Bazar Cantt', 'to_stop': 'Cantt Internal - Empress Road', 'via_landmarks': 'Empress Road, Race Course', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Railway Station', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-66', 'from_stop': 'Railway Station OL', 'to_stop': 'Badami Bagh Deep', 'via_landmarks': 'Badami Bagh Colony Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': 'Railway Station', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-67', 'from_stop': 'Samanabad OL', 'to_stop': 'Samnabad Ph2', 'via_landmarks': 'Samanabad Phase 2 Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Samanabad', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-68', 'from_stop': 'Bund Road OL', 'to_stop': 'Bund Road Colony', 'via_landmarks': 'Bund Road Residential', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Bund Road', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-69', 'from_stop': 'Youhanabad MB', 'to_stop': 'Sundar Road', 'via_landmarks': 'Sundar Industrial Area', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Youhanabad', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-70', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Kot Radha Kishan Road', 'via_landmarks': 'KRK Road, Sundar', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 5, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-71', 'from_stop': 'Salahudin OL', 'to_stop': 'Kot Lakhpat Industrial', 'via_landmarks': 'KL Industrial Zone', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Salahudin Road', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-72', 'from_stop': 'UET Station', 'to_stop': 'New Campus Area', 'via_landmarks': 'UET New Campus, Canal Bank', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'UET', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-73', 'from_stop': 'Ichra Metro', 'to_stop': 'Wahdat Road Residential', 'via_landmarks': 'Wahdat Road Colony', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 3, 'nearest_metro_bus_stn': 'Ichra', 'nearest_ol_stn': 'Wahdat Road', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-74', 'from_stop': 'Canal MB Station', 'to_stop': 'DHA Phase 3', 'via_landmarks': 'DHA Ph3, Cavalry Ground', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 4, 'nearest_metro_bus_stn': 'Canal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-075', 'from_stop': 'Bhatti Gate', 'to_stop': 'Mochi Gate', 'via_landmarks': 'Walled City internal,Circular Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-076', 'from_stop': 'Mochi Gate', 'to_stop': 'Badami Bagh', 'via_landmarks': 'Circular Road,Bus Terminal Area', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-077', 'from_stop': 'Data Darbar', 'to_stop': 'Taxali Gate', 'via_landmarks': 'Walled City,Shah Alam Market', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2, 'nearest_metro_bus_stn': 'Janazgah', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-078', 'from_stop': 'Anarkali', 'to_stop': 'Lohari Gate', 'via_landmarks': 'Inside Walled City', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 1.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Anarkali', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-079', 'from_stop': 'Rang Mahal', 'to_stop': 'Mori Gate', 'via_landmarks': 'Walled City circular', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Bhatti Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-080', 'from_stop': 'Shah Alam Market', 'to_stop': 'Gawalmandi', 'via_landmarks': 'Inner city commercial', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Janazgah', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-081', 'from_stop': 'DHA Phase 1', 'to_stop': 'DHA Phase 2', 'via_landmarks': 'Defence internal roads', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': 'Canal View', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-082', 'from_stop': 'DHA Phase 2', 'to_stop': 'DHA Phase 3', 'via_landmarks': 'Defence road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': 'Canal View', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-083', 'from_stop': 'DHA Phase 3', 'to_stop': 'Y-Block Market', 'via_landmarks': 'DHA internal', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': 'Canal View', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-084', 'from_stop': 'Y-Block Market', 'to_stop': 'DHA Phase 5', 'via_landmarks': 'DHA Phase 4 via', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-085', 'from_stop': 'DHA Phase 5', 'to_stop': 'Cavalry Ground', 'via_landmarks': 'Khayaban-e-Iqbal', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Chungi Amar Sidhu', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-086', 'from_stop': 'DHA Phase 6', 'to_stop': 'Bedian Road Chowk', 'via_landmarks': 'Bedian Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-087', 'from_stop': 'Cantt Station', 'to_stop': 'Cavalry Ground', 'via_landmarks': 'Mall Road,Jail Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Qaddafi Stadium', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-088', 'from_stop': 'Cavalry Ground', 'to_stop': 'Johar Town (Emporium)', 'via_landmarks': 'Canal Road,Barkat Market', 'approx_fare': 40, 'fare_type': 'Negotiated', 'distance_km': 6, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-089', 'from_stop': 'Cantt', 'to_stop': 'Saddar', 'via_landmarks': 'Abbot Road,Mall Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Qaddafi Stadium', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-090', 'from_stop': 'Walton', 'to_stop': 'Airport', 'via_landmarks': 'Walton Road,Airport Road', 'approx_fare': 35, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '05:00-23:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-091', 'from_stop': 'Cantt', 'to_stop': 'Gulberg Main Boulevard', 'via_landmarks': 'Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-092', 'from_stop': 'Kahna', 'to_stop': 'Raiwind Road', 'via_landmarks': 'Kahna Nau to Raiwind', 'approx_fare': 80, 'fare_type': 'Negotiated', 'distance_km': 12, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-093', 'from_stop': 'Lake City', 'to_stop': 'Johar Town', 'via_landmarks': 'Canal Road,DHA', 'approx_fare': 50, 'fare_type': 'Negotiated', 'distance_km': 8, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': 'Thokar Niaz Baig', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-094', 'from_stop': 'Green Acres', 'to_stop': 'Bahria Town', 'via_landmarks': 'Raiwind Road internal', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-095', 'from_stop': 'NFC Phase 1', 'to_stop': 'NFC Phase 2', 'via_landmarks': 'NFC internal', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Thokar Niaz Baig', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-096', 'from_stop': 'Valencia Town', 'to_stop': 'Raiwind', 'via_landmarks': 'Raiwind Road', 'approx_fare': 95, 'fare_type': 'Negotiated', 'distance_km': 15, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:30-20:30', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-097', 'from_stop': 'Samanabad Mor', 'to_stop': 'Garhi Shahu', 'via_landmarks': 'Samanabad Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Samanabad', 'nearest_ol_stn': 'Samanabad', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-098', 'from_stop': 'Hall Road', 'to_stop': 'Temple Road', 'via_landmarks': 'Mall Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'GPO', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-099', 'from_stop': 'Jain Mandir', 'to_stop': 'Regal Chowk', 'via_landmarks': 'Mall Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 1.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Lakshmi Chowk', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-100', 'from_stop': 'Circular Road', 'to_stop': 'Lari Adda', 'via_landmarks': 'Badami Bagh area', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': 'Azadi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-101', 'from_stop': 'Township', 'to_stop': 'Kot Lakhpat Adda', 'via_landmarks': 'Township Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-102', 'from_stop': 'Kot Lakhpat', 'to_stop': 'Peco Road', 'via_landmarks': 'Industrial Area', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Wahdat Road', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-103', 'from_stop': 'Bhatta Chowk', 'to_stop': 'Nishter Town', 'via_landmarks': 'Multan Road area', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nishtar Colony', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-104', 'from_stop': 'Johar Town G1 Market', 'to_stop': 'Expo Center', 'via_landmarks': 'Johar Town internal', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-105', 'from_stop': 'Faisal Town', 'to_stop': 'Garden Town', 'via_landmarks': 'Canal Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-106', 'from_stop': 'Iqbal Town', 'to_stop': 'Punjab Society', 'via_landmarks': 'Jail Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-107', 'from_stop': 'Barkat Market', 'to_stop': 'Lahore College', 'via_landmarks': 'Canal Bank', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Canal', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-108', 'from_stop': 'Scheme Mor', 'to_stop': 'Saddar', 'via_landmarks': 'Jail Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-109', 'from_stop': 'Kala Shah Kaku', 'to_stop': 'Ring Road (Northern Loop)', 'via_landmarks': 'GT Road', 'approx_fare': 135, 'fare_type': 'Negotiated', 'distance_km': 18, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '05:30-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-110', 'from_stop': 'Ring Road', 'to_stop': 'Ravi Bridge', 'via_landmarks': 'Ring Road North', 'approx_fare': 45, 'fare_type': 'Negotiated', 'distance_km': 6, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-111', 'from_stop': 'Lari Adda', 'to_stop': 'Shalimar Bagh', 'via_landmarks': 'GT Road east', 'approx_fare': 35, 'fare_type': 'Negotiated', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Shalimar Garden', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-112', 'from_stop': 'Singhpura', 'to_stop': 'Kot Khawaja Saeed', 'via_landmarks': 'East Lahore road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Islam Park', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-113', 'from_stop': 'Dharampura', 'to_stop': 'Shalimar', 'via_landmarks': 'Shalimar Link Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Shalimar Garden', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-114', 'from_stop': 'Airport', 'to_stop': 'Ravi Road', 'via_landmarks': 'Airport Road,Shahdara Link', 'approx_fare': 90, 'fare_type': 'Negotiated', 'distance_km': 12, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '05:00-23:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-115', 'from_stop': 'Airport', 'to_stop': 'Cantt', 'via_landmarks': 'Walton Road', 'approx_fare': 60, 'fare_type': 'Negotiated', 'distance_km': 8, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '05:00-23:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-116', 'from_stop': 'Airport', 'to_stop': 'Gulberg', 'via_landmarks': 'Main Boulevard', 'approx_fare': 75, 'fare_type': 'Negotiated', 'distance_km': 10, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '05:00-23:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-117', 'from_stop': 'Airport', 'to_stop': 'DHA Phase 5', 'via_landmarks': 'Defence Road', 'approx_fare': 90, 'fare_type': 'Negotiated', 'distance_km': 12, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '05:00-23:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-118', 'from_stop': 'Punjab University', 'to_stop': 'Lahore College', 'via_landmarks': 'Canal Bank Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '07:00-19:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-119', 'from_stop': 'University of Lahore', 'to_stop': 'Barkat Market', 'via_landmarks': 'Canal Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '07:00-19:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-120', 'from_stop': 'PIA Housing', 'to_stop': 'Bedian', 'via_landmarks': 'Bedian Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:30-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-121', 'from_stop': 'Askari 10', 'to_stop': 'Cantt', 'via_landmarks': 'Askari Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-122', 'from_stop': 'Jallo Mor', 'to_stop': 'Shahdara', 'via_landmarks': 'GT Road,Ring Road', 'approx_fare': 60, 'fare_type': 'Negotiated', 'distance_km': 8, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-123', 'from_stop': 'Jallo Mor', 'to_stop': 'Babu Sabu', 'via_landmarks': 'Ring Road North', 'approx_fare': 45, 'fare_type': 'Negotiated', 'distance_km': 6, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-124', 'from_stop': 'Mozang Chungi', 'to_stop': 'Data Darbar', 'via_landmarks': 'Jail Road,Circular', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-125', 'from_stop': 'Sanda', 'to_stop': 'Minar-e-Pakistan', 'via_landmarks': 'Sanda Road,Circular Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3, 'nearest_metro_bus_stn': 'Janazgah', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 0},
    {'route_id': 'QQ-126', 'from_stop': 'MM Alam Road', 'to_stop': 'Hussain Chowk', 'via_landmarks': 'Gulberg III Main', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-127', 'from_stop': 'Ichra Metro', 'to_stop': 'Shafiq Colony', 'via_landmarks': 'Ferozepur Road link', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Ichra', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-128', 'from_stop': 'Iqbal Town', 'to_stop': 'Iqbal Town Block A3', 'via_landmarks': 'Iqbal Town Internal', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Qainchi', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-129', 'from_stop': 'Johar Town', 'to_stop': 'Emporium Mall', 'via_landmarks': 'Canal Road, Johar Town', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-130', 'from_stop': 'Kalma Chowk', 'to_stop': 'Fortress Stadium', 'via_landmarks': 'Ferozepur Road, Cantt boundary', 'approx_fare': 30, 'fare_type': 'Negotiated/Zone', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-131', 'from_stop': 'Ravi Road', 'to_stop': 'Shahdara Town', 'via_landmarks': 'GT Road, Shahdara Bridge', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 4, 'nearest_metro_bus_stn': 'Shahdara Terminal', 'nearest_ol_stn': 'Shahdara', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-132', 'from_stop': 'Faisal Town', 'to_stop': 'Gulberg III', 'via_landmarks': 'Main Boulevard, Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-133', 'from_stop': 'Shadbagh', 'to_stop': 'Shalimar Garden', 'via_landmarks': 'GT Road East, Shalamar Link', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2.5, 'nearest_metro_bus_stn': '', 'nearest_ol_stn': 'Shalimar Garden', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-134', 'from_stop': 'Garden Town', 'to_stop': 'Kalma Chowk', 'via_landmarks': 'Gulberg II, Main Boulevard', 'approx_fare': 30, 'fare_type': 'Negotiated', 'distance_km': 2, 'nearest_metro_bus_stn': 'Kalma Chowk', 'nearest_ol_stn': '', 'operating_hours': '06:00-22:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-135', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Manga Mandi', 'via_landmarks': 'Raiwind Road South', 'approx_fare': 50, 'fare_type': 'Negotiated', 'distance_km': 8, 'nearest_metro_bus_stn': 'Gajjumata Terminal', 'nearest_ol_stn': '', 'operating_hours': '06:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-136', 'from_stop': 'Ghazi Chowk', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Canal Road, Khayaban-e-Jinnah', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-137', 'from_stop': 'Kalma Chowk', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Canal Road, Johar Town Ph1', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-138', 'from_stop': 'Model Town Metro', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Model Town Link Road, Canal Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-139', 'from_stop': 'Johar Town G1 Market', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Johar Town Ph1, Khayaban-e-Jinnah', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-140', 'from_stop': 'Faisal Town', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Canal Road, Ghazi Chowk', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-141', 'from_stop': 'Township', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Township Road, Canal Road, Ghazi Chowk', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-142', 'from_stop': 'Wapda Town', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Khayaban-e-Jinnah, Johar Town', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-143', 'from_stop': 'Garden Town', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Canal Road, Kalma Chowk, Johar Town', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-144', 'from_stop': 'Gulberg III', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'MM Alam Road, Canal Bank, Johar Town', 'approx_fare': 35, 'fare_type': 'Fixed', 'distance_km': 5.5, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-145', 'from_stop': 'Iqbal Town', 'to_stop': 'UCP (Khayaban-e-Jinnah)', 'via_landmarks': 'Jail Road, Canal Road, Ghazi Chowk', 'approx_fare': 40, 'fare_type': 'Fixed', 'distance_km': 6, 'nearest_metro_bus_stn': 'Ghazi Chowk', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-146', 'from_stop': 'Punjab University', 'to_stop': 'Kalma Chowk', 'via_landmarks': 'Canal Bank Road, Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-147', 'from_stop': 'Punjab University', 'to_stop': 'Model Town Metro', 'via_landmarks': 'Canal Bank Road, Model Town Link', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-148', 'from_stop': 'Punjab University', 'to_stop': 'Qainchi MB', 'via_landmarks': 'Canal Bank, Jail Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-149', 'from_stop': 'UET Station', 'to_stop': 'GT Road Shalimar', 'via_landmarks': 'GT Road, Ring Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-150', 'from_stop': 'UET Station', 'to_stop': 'Baghbanpura', 'via_landmarks': 'GT Road, UET Gate', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-151', 'from_stop': 'DHA Phase 5', 'to_stop': 'LUMS Gate', 'via_landmarks': 'Sector U, DHA Ph5', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-152', 'from_stop': 'Chungi Amar Sidhu', 'to_stop': 'LUMS Gate', 'via_landmarks': 'DHA Ph4, Sector U', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-153', 'from_stop': 'Canal MB Station', 'to_stop': 'LUMS Gate', 'via_landmarks': 'Canal Road, DHA Ph5', 'approx_fare': 40, 'fare_type': 'Fixed', 'distance_km': 6, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-154', 'from_stop': 'Anarkali OL Station', 'to_stop': 'GCU Gate (Kachehri)', 'via_landmarks': 'Mall Road, GCU Chowk', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-155', 'from_stop': 'GPO Station OL', 'to_stop': 'GCU Gate (Kachehri)', 'via_landmarks': 'Mall Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 1.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-156', 'from_stop': 'Kalma Chowk', 'to_stop': 'FCC Gate (Ferozepur Road)', 'via_landmarks': 'Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-157', 'from_stop': 'Ichra Metro', 'to_stop': 'FCC Gate (Ferozepur Road)', 'via_landmarks': 'Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-158', 'from_stop': 'Ghazi Chowk', 'to_stop': 'UMT Gate (Johar Town)', 'via_landmarks': 'Canal Road, Johar Town C-II', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-159', 'from_stop': 'Kalma Chowk', 'to_stop': 'UMT Gate (Johar Town)', 'via_landmarks': 'Canal Road, Johar Town', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-21:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-160', 'from_stop': 'University of Lahore', 'to_stop': 'Barkat Market', 'via_landmarks': 'Canal Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-161', 'from_stop': 'University of Lahore', 'to_stop': 'Canal MB Station', 'via_landmarks': 'Canal Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-162', 'from_stop': 'Township', 'to_stop': 'Minhaj University Gate', 'via_landmarks': 'Hamdard Chowk, Township Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-163', 'from_stop': 'Youhanabad MB', 'to_stop': 'Minhaj University Gate', 'via_landmarks': 'Township Road, Hamdard Chowk', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-164', 'from_stop': 'DHA Phase 6', 'to_stop': 'LGU Gate (DHA Ph6)', 'via_landmarks': 'Sector C, DHA Phase 6', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-165', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'LGU Gate (DHA Ph6)', 'via_landmarks': 'DHA Phase 6, Sector C', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-166', 'from_stop': 'DHA Phase 6', 'to_stop': 'LSE Gate (Burki Road)', 'via_landmarks': 'Main Boulevard, Burki Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-167', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Superior University Gate', 'via_landmarks': 'Raiwind Road, 17km mark', 'approx_fare': 65, 'fare_type': 'Fixed', 'distance_km': 10, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-168', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'Superior University Gate', 'via_landmarks': 'Raiwind Road South', 'approx_fare': 50, 'fare_type': 'Fixed', 'distance_km': 8, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-169', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'BNU Gate (Tarogil)', 'via_landmarks': 'Raiwind Road, Tarogil', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-170', 'from_stop': 'Ali Town Terminal', 'to_stop': 'BNU Gate (Tarogil)', 'via_landmarks': 'Raiwind Road, Tarogil', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-171', 'from_stop': 'Township', 'to_stop': 'Hajvery University Gate', 'via_landmarks': 'Defence Road, near Kot Lakhpat', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-172', 'from_stop': 'Qainchi MB', 'to_stop': 'Hajvery University Gate', 'via_landmarks': 'Jail Road, Defence Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-173', 'from_stop': 'Kalma Chowk', 'to_stop': 'ITU (Arfa Tech Park)', 'via_landmarks': 'Ferozepur Road, Arfa Tower', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-174', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'ITU (Arfa Tech Park)', 'via_landmarks': 'Ferozepur Road North', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-175', 'from_stop': 'Shahdara Terminal', 'to_stop': 'UVAS Gate (Outfall Road)', 'via_landmarks': 'Outfall Road, Old Shalamar', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 4, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-19:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-176', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'COMSATS Gate (Defence Road)', 'via_landmarks': 'Defence Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-177', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'COMSATS Gate (Defence Road)', 'via_landmarks': 'Defence Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-178', 'from_stop': 'Kalma Chowk', 'to_stop': 'VU Lahore Campus', 'via_landmarks': 'Ferozepur Road', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '08:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-179', 'from_stop': 'Chungi Amar Sidhu', 'to_stop': 'Lahore Leads University Gate', 'via_landmarks': 'Kamahan Road, DHA Ph5', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 3, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-180', 'from_stop': 'Gajjumata Terminal', 'to_stop': 'Nur International University', 'via_landmarks': 'Raiwind Road, 17km', 'approx_fare': 65, 'fare_type': 'Fixed', 'distance_km': 10, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-19:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-181', 'from_stop': 'Cantt Station', 'to_stop': 'USA Gate (Tufail Road)', 'via_landmarks': 'Tufail Road, Cantt', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-20:00', 'is_covered': 0, 'is_new_route': 1},
    {'route_id': 'QQ-182', 'from_stop': 'Thokar Niaz Baig', 'to_stop': 'Qarshi University Gate', 'via_landmarks': 'Canal Bank Road, Izmir Town', 'approx_fare': 30, 'fare_type': 'Fixed', 'distance_km': 2.5, 'nearest_metro_bus_stn': 'Nearby Metro/OL varies', 'nearest_ol_stn': '', 'operating_hours': '07:00-19:00', 'is_covered': 0, 'is_new_route': 1},
  ];

  static const List<Map<String, dynamic>> _interchangeData = [
    {'interchange_id': 'IX-01', 'stop_name': 'MAO College / Anarkali', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Orange Line', 'lat': 31.5772, 'lon': 74.3235, 'transfer_type': 'Direct transfer', 'walk_time_min': '3', 'notes': 'Underground OL connects to BRT here', 'is_new_point': 0},
    {'interchange_id': 'IX-02', 'stop_name': 'Chungi Amar Sidhu', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Electric Bus,Feeder Bus,Qingqi/Van', 'lat': 31.4975, 'lon': 74.344, 'transfer_type': 'Bus bay transfer', 'walk_time_min': '5', 'notes': 'Major south Lahore hub', 'is_new_point': 0},
    {'interchange_id': 'IX-03', 'stop_name': 'Thokar Niaz Baig', 'primary_mode': 'Orange Line', 'secondary_modes': 'Electric Bus,Feeder Bus,Qingqi/Van', 'lat': 31.4558, 'lon': 74.2832, 'transfer_type': 'Open interchange', 'walk_time_min': '8', 'notes': 'Daewoo terminal nearby', 'is_new_point': 0},
    {'interchange_id': 'IX-04', 'stop_name': 'Bhatti Chowk', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.5935, 'lon': 74.3205, 'transfer_type': 'Street transfer', 'walk_time_min': '5', 'notes': 'BRT stop + feeder bay', 'is_new_point': 0},
    {'interchange_id': 'IX-05', 'stop_name': 'Gajjumata Terminal', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.4578, 'lon': 74.353, 'transfer_type': 'Terminal interchange', 'walk_time_min': '3', 'notes': 'South BRT terminus', 'is_new_point': 0},
    {'interchange_id': 'IX-06', 'stop_name': 'Shahdara Terminal', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.618, 'lon': 74.3142, 'transfer_type': 'Terminal interchange', 'walk_time_min': '3', 'notes': 'North BRT terminus', 'is_new_point': 0},
    {'interchange_id': 'IX-07', 'stop_name': 'Canal Metro', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Speedo Bus', 'lat': 31.549, 'lon': 74.328, 'transfer_type': 'Bus bay', 'walk_time_min': '5', 'notes': 'Canal Road crossing', 'is_new_point': 0},
    {'interchange_id': 'IX-08', 'stop_name': 'Model Town Metro', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van,Speedo Bus', 'lat': 31.53, 'lon': 74.3355, 'transfer_type': 'Bus bay transfer', 'walk_time_min': '5', 'notes': 'Model Town major hub', 'is_new_point': 0},
    {'interchange_id': 'IX-09', 'stop_name': 'Kalma Chowk', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.537, 'lon': 74.333, 'transfer_type': 'Flyover interchange', 'walk_time_min': '7', 'notes': 'Major Gulberg crossing', 'is_new_point': 0},
    {'interchange_id': 'IX-10', 'stop_name': 'Qaddafi Stadium', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.543, 'lon': 74.33, 'transfer_type': 'Street transfer', 'walk_time_min': '5', 'notes': 'Stadium area hub', 'is_new_point': 0},
    {'interchange_id': 'IX-11', 'stop_name': 'Railway Station (City)', 'primary_mode': 'Orange Line', 'secondary_modes': 'Feeder Bus,Qingqi/Van,Electric Bus', 'lat': 31.5728, 'lon': 74.3818, 'transfer_type': 'Station interchange', 'walk_time_min': '8', 'notes': 'Pakistan Railway connection', 'is_new_point': 0},
    {'interchange_id': 'IX-12', 'stop_name': 'Baghbanpura', 'primary_mode': 'Orange Line', 'secondary_modes': 'Electric Bus,Feeder Bus', 'lat': 31.5888, 'lon': 74.3958, 'transfer_type': 'Station interchange', 'walk_time_min': '5', 'notes': 'OL + Electric Bus hub', 'is_new_point': 0},
    {'interchange_id': 'IX-13', 'stop_name': 'Ali Town Terminal', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van,Feeder Bus', 'lat': 31.4455, 'lon': 74.2735, 'transfer_type': 'Terminal interchange', 'walk_time_min': '3', 'notes': 'South OL terminus', 'is_new_point': 0},
    {'interchange_id': 'IX-14', 'stop_name': 'Dera Gujran Terminal', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van', 'lat': 31.6192, 'lon': 74.4258, 'transfer_type': 'Terminal interchange', 'walk_time_min': '3', 'notes': 'North-East OL terminus', 'is_new_point': 0},
    {'interchange_id': 'IX-15', 'stop_name': 'Shalimar Garden', 'primary_mode': 'Orange Line', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.594, 'lon': 74.401, 'transfer_type': 'Station interchange', 'walk_time_min': '5', 'notes': 'UNESCO heritage area hub', 'is_new_point': 0},
    {'interchange_id': 'IX-16', 'stop_name': 'Wahdat Road', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van', 'lat': 31.4845, 'lon': 74.3092, 'transfer_type': 'Station transfer', 'walk_time_min': '5', 'notes': 'Wahdat Road area hub', 'is_new_point': 0},
    {'interchange_id': 'IX-17', 'stop_name': 'Youhanabad', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.471, 'lon': 74.35, 'transfer_type': 'BRT stop transfer', 'walk_time_min': '5', 'notes': 'Youhanabad colony hub', 'is_new_point': 0},
    {'interchange_id': 'IX-18', 'stop_name': 'Kamahan', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.491, 'lon': 74.3455, 'transfer_type': 'BRT + Electric bus bay', 'walk_time_min': '5', 'notes': 'East BRT zone', 'is_new_point': 0},
    {'interchange_id': 'IX-19', 'stop_name': 'Johar Town Chowk', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Qingqi/Van,Feeder Bus', 'lat': 31.4818, 'lon': 74.3108, 'transfer_type': 'Street interchange', 'walk_time_min': '5', 'notes': 'Johar Town major crossing', 'is_new_point': 0},
    {'interchange_id': 'IX-20', 'stop_name': 'Liberty Chowk', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Metro Bus,Qingqi/Van', 'lat': 31.5048, 'lon': 74.3358, 'transfer_type': 'Street interchange', 'walk_time_min': '5', 'notes': 'Gulberg-Liberty hub', 'is_new_point': 0},
    {'interchange_id': 'IX-21', 'stop_name': 'Multan Chungi', 'primary_mode': 'Feeder Bus', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.4798, 'lon': 74.3228, 'transfer_type': 'Street transfer', 'walk_time_min': '5', 'notes': 'South Ferozepur Road hub', 'is_new_point': 0},
    {'interchange_id': 'IX-22', 'stop_name': 'Qainchi Morr', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5108, 'lon': 74.3408, 'transfer_type': 'BRT stop transfer', 'walk_time_min': '5', 'notes': 'Iqbal Town connector', 'is_new_point': 0},
    {'interchange_id': 'IX-23', 'stop_name': 'Hamdard Chowk (Green Town)', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.4618, 'lon': 74.2188, 'transfer_type': 'Depot interchange', 'walk_time_min': '5', 'notes': 'Electric Bus main depot', 'is_new_point': 1},
    {'interchange_id': 'IX-24', 'stop_name': 'Abid Market (Ferozepur Road)', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5368, 'lon': 74.2938, 'transfer_type': 'Street transfer', 'walk_time_min': '5', 'notes': 'Ferozepur Road corridor', 'is_new_point': 1},
    {'interchange_id': 'IX-25', 'stop_name': 'Jinnah Terminal (Thokar)', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Orange Line,Feeder Bus', 'lat': 31.4548, 'lon': 74.2808, 'transfer_type': 'Terminal interchange', 'walk_time_min': '3', 'notes': 'Daewoo + Electric Bus terminal', 'is_new_point': 1},
    {'interchange_id': 'IX-26', 'stop_name': 'Gulshan-e-Ravi', 'primary_mode': 'Orange Line', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.542, 'lon': 74.3578, 'transfer_type': 'Station transfer', 'walk_time_min': '5', 'notes': 'OL + Electric Bus connecting', 'is_new_point': 1},
    {'interchange_id': 'IX-27', 'stop_name': 'Bhatti Chowk (Feeder Hub)', 'primary_mode': 'Feeder Bus', 'secondary_modes': 'Metro Bus,Qingqi/Van', 'lat': 31.5935, 'lon': 74.3205, 'transfer_type': 'Dedicated feeder bay', 'walk_time_min': '3', 'notes': 'Walled City gateway', 'is_new_point': 1},
    {'interchange_id': 'IX-28', 'stop_name': 'Badami Bagh Terminal', 'primary_mode': 'Feeder Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5908, 'lon': 74.3438, 'transfer_type': 'Bus terminal', 'walk_time_min': '5', 'notes': 'North Walled City terminal', 'is_new_point': 1},
    {'interchange_id': 'IX-29', 'stop_name': 'Nishtar Colony', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.4778, 'lon': 74.3485, 'transfer_type': 'BRT stop + feeder', 'walk_time_min': '5', 'notes': 'South BRT feeder junction', 'is_new_point': 1},
    {'interchange_id': 'IX-30', 'stop_name': 'Samanabad Station', 'primary_mode': 'Orange Line', 'secondary_modes': 'Electric Bus,Qingqi/Van', 'lat': 31.5325, 'lon': 74.3498, 'transfer_type': 'Station interchange', 'walk_time_min': '5', 'notes': 'Mid-city OL hub', 'is_new_point': 1},
    {'interchange_id': 'IX-31', 'stop_name': 'Babu Sabu Interchange', 'primary_mode': 'Feeder Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.6302, 'lon': 74.3712, 'transfer_type': 'Ring Road interchange', 'walk_time_min': '8', 'notes': 'North Ring Road hub', 'is_new_point': 1},
    {'interchange_id': 'IX-32', 'stop_name': 'Mughalpura', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5718, 'lon': 74.3988, 'transfer_type': 'Street transfer', 'walk_time_min': '5', 'notes': 'East Lahore connector', 'is_new_point': 1},
    {'interchange_id': 'IX-33', 'stop_name': 'Valencia Society Gate', 'primary_mode': 'Electric Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.3978, 'lon': 74.2748, 'transfer_type': 'Housing scheme gate', 'walk_time_min': '5', 'notes': 'South-West Lahore hub', 'is_new_point': 1},
    {'interchange_id': 'IX-34', 'stop_name': 'Chauburji', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5495, 'lon': 74.3635, 'transfer_type': 'Underground station exit', 'walk_time_min': '7', 'notes': 'Inner city OL stop', 'is_new_point': 1},
    {'interchange_id': 'IX-35', 'stop_name': 'GPO (Mall Road)', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van', 'lat': 31.5622, 'lon': 74.374, 'transfer_type': 'Underground station exit', 'walk_time_min': '7', 'notes': 'Central Mall Road hub', 'is_new_point': 1},
    {'interchange_id': 'IX-36', 'stop_name': 'Islam Park', 'primary_mode': 'Orange Line', 'secondary_modes': 'Qingqi/Van,Feeder Bus', 'lat': 31.6092, 'lon': 74.4158, 'transfer_type': 'Station interchange', 'walk_time_min': '5', 'notes': 'East Orange Line hub', 'is_new_point': 1},
    {'interchange_id': 'IX-37', 'stop_name': 'Ghazi Chowk', 'primary_mode': 'Metro Bus', 'secondary_modes': 'Feeder Bus,Qingqi/Van', 'lat': 31.5042, 'lon': 74.3425, 'transfer_type': 'BRT stop transfer', 'walk_time_min': '5', 'notes': 'South BRT connector', 'is_new_point': 1},
  ];

  static const List<Map<String, dynamic>> _electricBusData = [
    {'stop_id': 'EB-001', 'stop_name': 'Hamdard Chowk (Green Town Depot)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4618, 'lon': 74.2188, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Feeder Bus,Qingqi/Van', 'notes_aliases': 'Electric Bus Depot,Green Town Depot'},
    {'stop_id': 'EB-002', 'stop_name': 'Nursery Bus Stop', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4648, 'lon': 74.2218, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Nursery Stop Green Town'},
    {'stop_id': 'EB-003', 'stop_name': 'Minhaj University', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4588, 'lon': 74.2158, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'MUL Stop,Minhaj-ul-Quran University'},
    {'stop_id': 'EB-004', 'stop_name': 'Riphah University', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4678, 'lon': 74.2248, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Riphah International University'},
    {'stop_id': 'EB-005', 'stop_name': 'Honda Mor', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4768, 'lon': 74.2338, 'route_order': 5, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Honda Chowk,Honda Mor Green Town'},
    {'stop_id': 'EB-006', 'stop_name': 'Pindi Stop', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4708, 'lon': 74.2278, 'route_order': 6, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Pindi Stop Ferozepur Road'},
    {'stop_id': 'EB-007', 'stop_name': 'Akbar Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4888, 'lon': 74.2458, 'route_order': 7, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.631, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Akbar Chowk Township,Township Entry'},
    {'stop_id': 'EB-008', 'stop_name': 'Shouq Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4918, 'lon': 74.2488, 'route_order': 8, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Shouq Chowk Stop'},
    {'stop_id': 'EB-009', 'stop_name': 'Shah Di Khoi', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.4978, 'lon': 74.2548, 'route_order': 9, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Shah Di Khui Stop'},
    {'stop_id': 'EB-010', 'stop_name': 'IBA Stop', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5008, 'lon': 74.2578, 'route_order': 10, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'IBA Lahore Stop'},
    {'stop_id': 'EB-011', 'stop_name': 'Hailey College', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5038, 'lon': 74.2608, 'route_order': 11, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Hailey College of Commerce Stop'},
    {'stop_id': 'EB-012', 'stop_name': 'Punjab University Gate No. 4', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5068, 'lon': 74.2638, 'route_order': 12, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 1, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'PU Gate 4,Punjab University Gate 4'},
    {'stop_id': 'EB-013', 'stop_name': 'Campus Bridge (PU)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5098, 'lon': 74.2668, 'route_order': 13, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'PU Campus Bridge,Punjab University Bridge'},
    {'stop_id': 'EB-014', 'stop_name': 'New Garden Town', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5128, 'lon': 74.2698, 'route_order': 14, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Garden Town,New Garden Town Stop'},
    {'stop_id': 'EB-015', 'stop_name': 'Punjab College', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5158, 'lon': 74.2728, 'route_order': 15, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'PC Ferozepur Road,Punjab College Stop'},
    {'stop_id': 'EB-016', 'stop_name': 'Fazlia Colony', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5248, 'lon': 74.2818, 'route_order': 16, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Fazlia Colony Stop'},
    {'stop_id': 'EB-017', 'stop_name': 'Mozang', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5338, 'lon': 74.2908, 'route_order': 17, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Mozang Chungi,Mozang Stop'},
    {'stop_id': 'EB-018', 'stop_name': 'Ganga Ram Hospital', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5428, 'lon': 74.2998, 'route_order': 18, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Ganga Ram Stop,Sir Ganga Ram Hospital'},
    {'stop_id': 'EB-019', 'stop_name': 'Lahore Zoo', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5488, 'lon': 74.3058, 'route_order': 19, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Lahore Zoo Bus Stop,Zoo Stop'},
    {'stop_id': 'EB-020', 'stop_name': 'Charing Cross', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5458, 'lon': 74.3028, 'route_order': 20, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'CC Stop,Charing Cross Mall Road'},
    {'stop_id': 'EB-021', 'stop_name': 'Club Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5578, 'lon': 74.3148, 'route_order': 21, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.753, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Club Road Stop,Gymkhana Chowk'},
    {'stop_id': 'EB-022', 'stop_name': 'Muslim League House', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5608, 'lon': 74.3178, 'route_order': 22, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'ML House,Muslim League Stop'},
    {'stop_id': 'EB-023', 'stop_name': 'Shama', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5605, 'lon': 74.3265, 'route_order': 23, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.825, 'interchange_available': 1, 'connected_modes': 'Metro Bus', 'notes_aliases': 'Shama Chowk,Shama Stop'},
    {'stop_id': 'EB-024', 'stop_name': 'Shimla Pahari', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5668, 'lon': 74.3238, 'route_order': 24, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.746, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Shimla Hill,Shimla Pahari Stop'},
    {'stop_id': 'EB-025', 'stop_name': 'Police Lines', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5698, 'lon': 74.3268, 'route_order': 25, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Police Headquarters Stop'},
    {'stop_id': 'EB-026', 'stop_name': 'Roznama Jang', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5638, 'lon': 74.3208, 'route_order': 26, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.876, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Jang Office Stop'},
    {'stop_id': 'EB-027', 'stop_name': 'Lahore Railway Station (Haji Camp)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5728, 'lon': 74.3298, 'route_order': 27, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 1, 'connected_modes': 'Orange Line,Feeder Bus', 'notes_aliases': 'City Railway Station,Haji Camp,Lahore Station'},
    {'stop_id': 'EB-028', 'stop_name': 'Mughalpura', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5718, 'lon': 74.3988, 'route_order': 28, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 6.538, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Mughal Pura Stop,Mughalpura Stop'},
    {'stop_id': 'EB-029', 'stop_name': 'Harbanspura', 'transport_mode': 'Electric Bus', 'route_id': 'EB-01', 'route_name': 'Green Town - Harbanspura', 'lat': 31.5778, 'lon': 74.4048, 'route_order': 29, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.876, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Harban Spura Terminal,Harbanspura Terminal'},
    {'stop_id': 'EB-030', 'stop_name': 'Jinnah Terminal (Thokar Niaz Baig)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4548, 'lon': 74.2808, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Orange Line,Feeder Bus', 'notes_aliases': 'Daewoo Thokar,Thokar Bus Terminal,Jinnah Terminal Route B'},
    {'stop_id': 'EB-031', 'stop_name': 'Canal Road (Thokar)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4608, 'lon': 74.2898, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.083, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Canal Road Thokar Stop'},
    {'stop_id': 'EB-032', 'stop_name': 'Canal Bank Road', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4538, 'lon': 74.2948, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.911, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Canal Bank,Canal Bank Road Stop'},
    {'stop_id': 'EB-033', 'stop_name': 'NFC Avenue', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4278, 'lon': 74.2818, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 3.143, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'NFC Avenue Stop,NFC Housing'},
    {'stop_id': 'EB-034', 'stop_name': 'Valencia Society', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.3978, 'lon': 74.2748, 'route_order': 5, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 3.401, 'interchange_available': 0, 'connected_modes': 'Feeder Bus,Qingqi/Van', 'notes_aliases': 'Valencia Society Gate,Valencia Town Stop'},
    {'stop_id': 'EB-035', 'stop_name': 'Lake City Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4158, 'lon': 74.2788, 'route_order': 6, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.037, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Lake City Chowk Stop,Lake City Entry'},
    {'stop_id': 'EB-036', 'stop_name': 'Bahria Town Gate', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4378, 'lon': 74.2698, 'route_order': 7, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.591, 'interchange_available': 0, 'connected_modes': 'Feeder Bus,Qingqi/Van', 'notes_aliases': 'Bahria Town Entry,Bahria Town Main Gate'},
    {'stop_id': 'EB-037', 'stop_name': 'Bedian Road Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4458, 'lon': 74.2848, 'route_order': 8, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.678, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Bedian Chowk,Bedian Road Chowk Stop'},
    {'stop_id': 'EB-038', 'stop_name': 'Defence Phase 5', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4618, 'lon': 74.2988, 'route_order': 9, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.22, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'DHA Phase 5,DHA Phase 5 Stop'},
    {'stop_id': 'EB-039', 'stop_name': 'Defence Phase 6', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4538, 'lon': 74.2918, 'route_order': 10, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.11, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'DHA Phase 6 Stop'},
    {'stop_id': 'EB-040', 'stop_name': 'Wapda Town Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4678, 'lon': 74.2968, 'route_order': 11, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.627, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Wapda Town Chowk Stop,Wapda Town Entry'},
    {'stop_id': 'EB-041', 'stop_name': 'Johar Town Phase 2', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4748, 'lon': 74.3038, 'route_order': 12, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.023, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Johar Town P2,Johar Town Phase 2 Stop'},
    {'stop_id': 'EB-042', 'stop_name': 'Johar Town Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4818, 'lon': 74.3108, 'route_order': 13, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.023, 'interchange_available': 1, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Johar Town Intersection,Johar Town Main Chowk'},
    {'stop_id': 'EB-043', 'stop_name': 'Kot Lakhpat', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4838, 'lon': 74.3148, 'route_order': 14, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.44, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Kot Lakhpat Industrial Area,Kot Lakhpat Stop'},
    {'stop_id': 'EB-044', 'stop_name': 'Multan Road Chungi', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4798, 'lon': 74.3228, 'route_order': 15, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.879, 'interchange_available': 0, 'connected_modes': 'Feeder Bus', 'notes_aliases': 'Multan Chungi,Multan Road Stop'},
    {'stop_id': 'EB-045', 'stop_name': 'Firdous Market', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.4988, 'lon': 74.3298, 'route_order': 16, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.215, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Firdaus Market,Firdous Market Stop'},
    {'stop_id': 'EB-046', 'stop_name': 'Liberty Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5048, 'lon': 74.3358, 'route_order': 17, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 1, 'connected_modes': 'Metro Bus,Qingqi/Van', 'notes_aliases': 'Liberty Chowk Stop,Liberty Market Intersection'},
    {'stop_id': 'EB-047', 'stop_name': 'Canal Road (Hussain Chowk)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5358, 'lon': 74.3628, 'route_order': 18, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 4.293, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Hussain Chowk Canal Road,Hussain Chowk Stop'},
    {'stop_id': 'EB-048', 'stop_name': 'Gulberg Main Boulevard', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5298, 'lon': 74.3578, 'route_order': 19, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.818, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Gulberg Boulevard Stop,Main Gulberg'},
    {'stop_id': 'EB-049', 'stop_name': 'Samanabad Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5418, 'lon': 74.3688, 'route_order': 20, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.693, 'interchange_available': 0, 'connected_modes': 'Orange Line,Qingqi/Van', 'notes_aliases': 'Samanabad Chowk Stop,Samanabad Intersection'},
    {'stop_id': 'EB-050', 'stop_name': 'Canal Road (Bund Road Chowk)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5538, 'lon': 74.3808, 'route_order': 21, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.753, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Bund Road Chowk Canal,Bund Road Intersection'},
    {'stop_id': 'EB-051', 'stop_name': 'Shalimar Garden', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.594, 'lon': 74.401, 'route_order': 22, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 4.862, 'interchange_available': 1, 'connected_modes': 'Orange Line,Qingqi/Van', 'notes_aliases': 'Shalimar Bagh UNESCO,Shalimar Garden Station,Shalimar Garden Stop'},
    {'stop_id': 'EB-052', 'stop_name': 'Baghbanpura', 'transport_mode': 'Electric Bus', 'route_id': 'EB-02', 'route_name': 'Thokar - Baghbanpura', 'lat': 31.5888, 'lon': 74.3958, 'route_order': 23, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.76, 'interchange_available': 1, 'connected_modes': 'Orange Line,Feeder Bus', 'notes_aliases': 'Bagh Ban Pura,Bagh Ban Pura OLMT,Baghbanpura Station,Baghbanpura Stop'},
    {'stop_id': 'EB-053', 'stop_name': 'Mochi Pura', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.4828, 'lon': 74.2398, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Mochi Pura Stop,Mochipura'},
    {'stop_id': 'EB-054', 'stop_name': 'Model Road Link Road', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.4798, 'lon': 74.2368, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Model Road Link Road Stop'},
    {'stop_id': 'EB-055', 'stop_name': 'Government Employees Society', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.4738, 'lon': 74.2308, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'GES Stop,Govt Employees Society Stop'},
    {'stop_id': 'EB-056', 'stop_name': 'Ravi Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.4948, 'lon': 74.2518, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 3.069, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Ravi Chowk Stop,Ravi Intersection'},
    {'stop_id': 'EB-057', 'stop_name': 'Ichhra Bridge', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5188, 'lon': 74.2758, 'route_order': 5, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 3.507, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Ichhra Canal Bridge,Ichra Bridge Stop'},
    {'stop_id': 'EB-058', 'stop_name': 'Ichhra', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5278, 'lon': 74.2848, 'route_order': 6, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.315, 'interchange_available': 1, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Ichhra Bazaar,Ichra Stop'},
    {'stop_id': 'EB-059', 'stop_name': 'Rahman Pura', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5218, 'lon': 74.2788, 'route_order': 7, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.877, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Rahmanpura,Rehman Pura Stop'},
    {'stop_id': 'EB-060', 'stop_name': 'Waris Road', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5398, 'lon': 74.2968, 'route_order': 8, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.63, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Waris Road Stop'},
    {'stop_id': 'EB-061', 'stop_name': 'Bagh-e-Jinnah (Lawrence Garden)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5518, 'lon': 74.3088, 'route_order': 9, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.753, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Bagh-e-Jinnah Stop,Lawrence Garden'},
    {'stop_id': 'EB-062', 'stop_name': 'Governor House', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5548, 'lon': 74.3118, 'route_order': 10, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.438, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Aiwan-e-Sadr Stop,Governor House Stop'},
    {'stop_id': 'EB-063', 'stop_name': 'Abid Market', 'transport_mode': 'Electric Bus', 'route_id': 'EB-03', 'route_name': 'Mochi Pura - Abid Market', 'lat': 31.5368, 'lon': 74.2938, 'route_order': 11, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.63, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Abid Market Stop,Ferozepur Road Abid'},
    {'stop_id': 'EB-064', 'stop_name': 'Raiwind Markaz (Daewoo Terminal)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-04', 'route_name': 'Manga Mandi - Adda Plot', 'lat': 31.2475, 'lon': 74.2168, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 25, 'dist_from_prev_km': 0, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Raiwind Bus Terminal,Raiwind Daewoo Terminal,Raiwind Markaz'},
    {'stop_id': 'EB-065', 'stop_name': 'Raiwind Road Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-04', 'route_name': 'Manga Mandi - Adda Plot', 'lat': 31.2672, 'lon': 74.2278, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 25, 'dist_from_prev_km': 2.427, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Raiwind Road Chowk Stop'},
    {'stop_id': 'EB-066', 'stop_name': 'Manga Mandi', 'transport_mode': 'Electric Bus', 'route_id': 'EB-04', 'route_name': 'Manga Mandi - Adda Plot', 'lat': 31.2985, 'lon': 74.2418, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 25, 'dist_from_prev_km': 3.726, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Manga Mandi Stop,Manga Stop'},
    {'stop_id': 'EB-067', 'stop_name': 'Adda Plot (Thokar Bypass)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-04', 'route_name': 'Manga Mandi - Adda Plot', 'lat': 31.3698, 'lon': 74.2688, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 25, 'dist_from_prev_km': 8.333, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Adda Plot Stop,Thokar Bypass Stop'},
    {'stop_id': 'EB-068', 'stop_name': 'Township Bazaar', 'transport_mode': 'Electric Bus', 'route_id': 'EB-05', 'route_name': 'Township - DHA Phase 1', 'lat': 31.4858, 'lon': 74.2428, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Township Bazaar Stop,Township Market'},
    {'stop_id': 'EB-069', 'stop_name': 'DHA Phase 1 Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-05', 'route_name': 'Township - DHA Phase 1', 'lat': 31.4698, 'lon': 74.3058, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 6.234, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'DHA Phase 1 Chowk,Defence Phase 1 Stop'},
    {'stop_id': 'EB-070', 'stop_name': 'Walton Road', 'transport_mode': 'Electric Bus', 'route_id': 'EB-05', 'route_name': 'Township - DHA Phase 1', 'lat': 31.4748, 'lon': 74.3148, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.019, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Walton Airport Road,Walton Road Stop'},
    {'stop_id': 'EB-071', 'stop_name': 'Expo Centre Lahore', 'transport_mode': 'Electric Bus', 'route_id': 'EB-05', 'route_name': 'Township - DHA Phase 1', 'lat': 31.4868, 'lon': 74.3168, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 1.348, 'interchange_available': 0, 'connected_modes': 'Qingqi/Van', 'notes_aliases': 'Expo Centre Stop,Lahore Expo Centre'},
    {'stop_id': 'EB-072', 'stop_name': 'Kamahan', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.491, 'lon': 74.3455, 'route_order': 1, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0, 'interchange_available': 1, 'connected_modes': 'Metro Bus', 'notes_aliases': 'Kamahan BRT Stop,Kamahan Metro,Kamahan Stop'},
    {'stop_id': 'EB-073', 'stop_name': 'Chungi Amar Sidhu', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.4975, 'lon': 74.344, 'route_order': 2, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.737, 'interchange_available': 1, 'connected_modes': 'Metro Bus,Feeder Bus', 'notes_aliases': 'Amar Sidhu Chungi,Amar Sidhu Stop,Chungi Amar Sidhu Metro'},
    {'stop_id': 'EB-074', 'stop_name': 'Qaddafi Stadium', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.543, 'lon': 74.33, 'route_order': 3, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 5.231, 'interchange_available': 1, 'connected_modes': 'Metro Bus', 'notes_aliases': 'Cricket Stadium BRT,Gaddafi Stadium Metro'},
    {'stop_id': 'EB-075', 'stop_name': 'Kalma Chowk', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.537, 'lon': 74.333, 'route_order': 4, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.725, 'interchange_available': 1, 'connected_modes': 'Metro Bus,Qingqi/Van', 'notes_aliases': 'Kalma Chowk Metro,Kalma Flyover'},
    {'stop_id': 'EB-076', 'stop_name': 'Canal Bank (Model Town Link)', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.5168, 'lon': 74.3468, 'route_order': 5, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 2.599, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Canal Bank Model Town,Model Town Link Canal'},
    {'stop_id': 'EB-077', 'stop_name': 'Ichra Canal Bridge', 'transport_mode': 'Electric Bus', 'route_id': 'EB-06', 'route_name': 'Gulberg - Kamahan', 'lat': 31.5228, 'lon': 74.3518, 'route_order': 6, 'base_fare': 50, 'student_fare': 25, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'dist_from_prev_km': 0.818, 'interchange_available': 0, 'connected_modes': 'Electric Bus', 'notes_aliases': 'Ichhra Bridge Stop,Ichra Canal Bridge'},
  ];

  static const List<Map<String, dynamic>> _feederBusData = [
    {'route_id': 'FB-01', 'route_name': 'Shahdara Lari Adda - Babu Sabu', 'from_terminal': 'Shahdara Lari Adda', 'to_terminal': 'Babu Sabu Interchange', 'via_key_stops': 'GT Road,Ring Road Junction', 'approx_length_km': 8.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '21:00', 'headway_min': 25, 'connects_metro_bus': 'Yes - Shahdara Terminal', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Ring Road interchange connector'},
    {'route_id': 'FB-02', 'route_name': 'Shahdara - R.A. Bazaar', 'from_terminal': 'Shahdara Terminal', 'to_terminal': 'R.A. Bazaar', 'via_key_stops': 'Shahdara Bazaar,Data Nagar,Badami Bagh', 'approx_length_km': 7.2, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:00', 'headway_min': 30, 'connects_metro_bus': 'Yes - Shahdara Terminal', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Walled City north connector'},
    {'route_id': 'FB-03', 'route_name': 'Shahdara - Dharampura', 'from_terminal': 'Shahdara Terminal', 'to_terminal': 'Dharampura', 'via_key_stops': 'Shalimar Link Road,Kot Khawaja Saeed', 'approx_length_km': 9, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:00', 'headway_min': 35, 'connects_metro_bus': 'Yes - Shahdara Terminal', 'connects_orange_line': 'Yes - Islam Park', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'East Lahore feeder'},
    {'route_id': 'FB-04', 'route_name': 'Gajjumata - Green Town', 'from_terminal': 'Gajjumata Terminal', 'to_terminal': 'Green Town Depot', 'via_key_stops': 'Multan Chungi,Ferozepur Road,Canal', 'approx_length_km': 12, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'connects_metro_bus': 'Yes - Gajjumata Terminal', 'connects_orange_line': 'No', 'connects_electric_bus': 'Yes - Hamdard Chowk', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'South-West connector'},
    {'route_id': 'FB-05', 'route_name': 'Gajjumata - Valencia', 'from_terminal': 'Gajjumata Terminal', 'to_terminal': 'Valencia Town', 'via_key_stops': 'Nishtar Colony,Kahna', 'approx_length_km': 10.5, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:30', 'headway_min': 30, 'connects_metro_bus': 'Yes - Gajjumata Terminal', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Valencia feeder route'},
    {'route_id': 'FB-06', 'route_name': 'Nishtar Colony - Bhatti Chowk', 'from_terminal': 'Nishtar Colony', 'to_terminal': 'Bhatti Chowk Metro', 'via_key_stops': 'Youhanabad,Multan Road', 'approx_length_km': 8, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:00', 'headway_min': 25, 'connects_metro_bus': 'Yes - Bhatti Chowk', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Youhanabad connector'},
    {'route_id': 'FB-07', 'route_name': 'Model Town - Scheme Morr', 'from_terminal': 'Model Town Metro', 'to_terminal': 'Scheme Morr', 'via_key_stops': 'Model Town Extension,Garden Town', 'approx_length_km': 4.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 15, 'connects_metro_bus': 'Yes - Model Town', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Model Town internal feeder'},
    {'route_id': 'FB-08', 'route_name': 'Model Town - Rana Town', 'from_terminal': 'Model Town Metro', 'to_terminal': 'Rana Town', 'via_key_stops': 'Rana Town Road,Mozang', 'approx_length_km': 5, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:30', 'headway_min': 20, 'connects_metro_bus': 'Yes - Model Town', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Mozang area feeder'},
    {'route_id': 'FB-09', 'route_name': 'Canal - R.A. Bazaar', 'from_terminal': 'Canal Metro', 'to_terminal': 'R.A. Bazaar', 'via_key_stops': 'Shadbagh,Circular Road', 'approx_length_km': 6.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'connects_metro_bus': 'Yes - Canal', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'East canal feeder'},
    {'route_id': 'FB-10', 'route_name': 'Bhatti Chowk - Badami Bagh', 'from_terminal': 'Bhatti Chowk Metro', 'to_terminal': 'Badami Bagh Bus Terminal', 'via_key_stops': 'Mochi Gate,Circular Road', 'approx_length_km': 3.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 15, 'connects_metro_bus': 'Yes - Bhatti Chowk', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '30-seat minibus', 'status': 'Active', 'notes': 'Walled City connector'},
    {'route_id': 'FB-11', 'route_name': 'Bhatti Chowk - Raj Garh', 'from_terminal': 'Bhatti Chowk Metro', 'to_terminal': 'Raj Garh', 'via_key_stops': 'Abbot Road,Shadman', 'approx_length_km': 4, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:30', 'headway_min': 20, 'connects_metro_bus': 'Yes - Bhatti Chowk', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '30-seat minibus', 'status': 'Active', 'notes': 'Shadman area feeder'},
    {'route_id': 'FB-12', 'route_name': 'Thokar - Gajjumata Local', 'from_terminal': 'Thokar Niaz Baig', 'to_terminal': 'Gajjumata Terminal', 'via_key_stops': 'DHA Phase 6,Bedian Road', 'approx_length_km': 9.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'connects_metro_bus': 'Yes - Gajjumata Terminal', 'connects_orange_line': 'Yes - Thokar Niaz Baig', 'connects_electric_bus': 'Yes - Thokar', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'DHA south feeder'},
    {'route_id': 'FB-13', 'route_name': 'Thokar - Bahria Town', 'from_terminal': 'Thokar Niaz Baig', 'to_terminal': 'Bahria Town Main Gate', 'via_key_stops': 'Raiwind Road,Valencia', 'approx_length_km': 11, 'base_fare': 40, 'first_service': '06:30', 'last_service': '21:00', 'headway_min': 30, 'connects_metro_bus': 'Yes - Gajjumata Terminal', 'connects_orange_line': 'Yes - Thokar Niaz Baig', 'connects_electric_bus': 'Yes - Jinnah Terminal', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'Bahria Town connector'},
    {'route_id': 'FB-14', 'route_name': 'Baghbanpura - Singhpura', 'from_terminal': 'Baghbanpura Station', 'to_terminal': 'Singhpura', 'via_key_stops': 'Shalimar,Kot Khawaja Saeed', 'approx_length_km': 5.5, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:00', 'headway_min': 25, 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes - Baghbanpura', 'connects_electric_bus': 'Yes - Baghbanpura', 'capacity': '30-seat minibus', 'status': 'Active', 'notes': 'East Orange Line feeder'},
    {'route_id': 'FB-15', 'route_name': 'Baghbanpura - Mehmood Booti Local', 'from_terminal': 'Baghbanpura Station', 'to_terminal': 'Mehmood Booti', 'via_key_stops': 'Dharampura,Pakistan Mint', 'approx_length_km': 4, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes - Baghbanpura,Mehmood Booti', 'connects_electric_bus': 'Yes - Baghbanpura', 'capacity': '30-seat minibus', 'status': 'Active', 'notes': 'Orange Line internal connector'},
    {'route_id': 'FB-16', 'route_name': 'Chungi Amar Sidhu - Walton', 'from_terminal': 'Chungi Amar Sidhu', 'to_terminal': 'Walton Road', 'via_key_stops': 'Canal Road,DHA Phase 2', 'approx_length_km': 7, 'base_fare': 20, 'first_service': '06:30', 'last_service': '21:30', 'headway_min': 25, 'connects_metro_bus': 'Yes - Chungi Amar Sidhu', 'connects_orange_line': 'No', 'connects_electric_bus': 'Yes - Chungi Amar Sidhu', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'DHA east feeder'},
    {'route_id': 'FB-17', 'route_name': 'Chungi Amar Sidhu - Multan Chungi', 'from_terminal': 'Chungi Amar Sidhu', 'to_terminal': 'Multan Chungi', 'via_key_stops': 'Ferozepur Road,Peco Road', 'approx_length_km': 6, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 20, 'connects_metro_bus': 'Yes - Chungi Amar Sidhu', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'South Ferozepur Road feeder'},
    {'route_id': 'FB-18', 'route_name': 'Azadi Chowk - Minar-e-Pakistan', 'from_terminal': 'Azadi Chowk Metro', 'to_terminal': 'Minar-e-Pakistan', 'via_key_stops': 'Circular Road,Bhatti Gate', 'approx_length_km': 2.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 15, 'connects_metro_bus': 'Yes - Azadi Chowk', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '30-seat minibus', 'status': 'Active', 'notes': 'Walled City tourist feeder'},
    {'route_id': 'FB-19', 'route_name': 'Azadi Chowk - Lari Adda Shahdara', 'from_terminal': 'Azadi Chowk Metro', 'to_terminal': 'Shahdara Lari Adda', 'via_key_stops': 'Ravi Bridge,GT Road', 'approx_length_km': 6, 'base_fare': 20, 'first_service': '06:00', 'last_service': '21:30', 'headway_min': 20, 'connects_metro_bus': 'Yes - Azadi Chowk,Shahdara Terminal', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '40-seat bus', 'status': 'Active', 'notes': 'North Ravi feeder'},
    {'route_id': 'FB-20', 'route_name': 'Johar Town - Expo Centre', 'from_terminal': 'Johar Town Chowk', 'to_terminal': 'Expo Centre Lahore', 'via_key_stops': 'Jail Road,Canal Road', 'approx_length_km': 5, 'base_fare': 20, 'first_service': '07:00', 'last_service': '21:00', 'headway_min': 30, 'connects_metro_bus': 'No', 'connects_orange_line': 'No', 'connects_electric_bus': 'Yes - Johar Town Chowk', 'capacity': '30-seat minibus', 'status': 'Active (NEW)', 'notes': 'Expo Centre connector'},
    {'route_id': 'FB-21', 'route_name': 'Iqbal Town - Barkat Market', 'from_terminal': 'Qainchi Metro', 'to_terminal': 'Barkat Market', 'via_key_stops': 'Iqbal Town,Gulberg Road', 'approx_length_km': 3.5, 'base_fare': 20, 'first_service': '07:00', 'last_service': '21:00', 'headway_min': 25, 'connects_metro_bus': 'Yes - Qainchi', 'connects_orange_line': 'No', 'connects_electric_bus': 'No', 'capacity': '30-seat minibus', 'status': 'Active (NEW)', 'notes': 'Gulberg east feeder'},
    {'route_id': 'FB-22', 'route_name': 'Anarkali - Data Darbar', 'from_terminal': 'Anarkali Station', 'to_terminal': 'Data Darbar', 'via_key_stops': 'Sanda Road,Shah Alam Market', 'approx_length_km': 2.5, 'base_fare': 20, 'first_service': '06:00', 'last_service': '22:00', 'headway_min': 15, 'connects_metro_bus': 'No', 'connects_orange_line': 'Yes - Anarkali', 'connects_electric_bus': 'No', 'capacity': '30-seat minibus', 'status': 'Active (NEW)', 'notes': 'Walled City heritage feeder'},
  ];
}
