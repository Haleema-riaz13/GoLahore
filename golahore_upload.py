#!/usr/bin/env python3
"""
GoLahore Route Name Fix Patcher
Run from your Flutter project root:
  python3 apply_route_name_fix.py

It updates:
  lib/services/routing_engine.dart
  lib/services/database_helper.dart

Fixes:
  - Qingqi/Van legs show actual from_stop -> to_stop names
  - via_landmarks are shown as intermediate stops
  - generic fallback no longer says "Nearest Metro Stop" / "Closest Stop to Dest"
  - DB version bumped so old SQLite cache rebuilds
"""
from pathlib import Path
import re
import shutil
import sys

ROOT = Path.cwd()
ENGINE = ROOT / "lib" / "services" / "routing_engine.dart"
DB = ROOT / "lib" / "services" / "database_helper.dart"


def die(msg):
    print("ERROR:", msg)
    sys.exit(1)


def backup(path: Path):
    bak = path.with_suffix(path.suffix + ".routeNameFix.bak")
    if not bak.exists():
        shutil.copy2(path, bak)
    return bak


def replace_once(text, old, new, label):
    if old not in text:
        print(f"WARN: pattern not found for {label}; skipped")
        return text
    return text.replace(old, new, 1)


def patch_database():
    if not DB.exists():
        print("WARN: database_helper.dart not found; skipped DB version bump")
        return
    backup(DB)
    s = DB.read_text(encoding="utf-8")
    original = s

    # Bump DB path + version so the old cached database is rebuilt.
    s = s.replace("golahore_v7.db", "golahore_v8.db")
    s = re.sub(r"openDatabase\(\s*path,\s*version:\s*7,", "openDatabase(\n      path,\n      version: 8,", s, count=1)
    s = s.replace("Database version bumped to 7", "Database version bumped to 8")

    if s != original:
        DB.write_text(s, encoding="utf-8")
        print("OK: database_helper.dart patched + DB version bumped to v8")
    else:
        print("WARN: database_helper.dart unchanged")


def patch_engine():
    if not ENGINE.exists():
        die("lib/services/routing_engine.dart not found. Run this script from your project root.")
    backup(ENGINE)
    s = ENGINE.read_text(encoding="utf-8")
    original = s

    # Add via_landmarks to QingqiRoute model.
    if "final String viaLandmarks;" not in s:
        s = replace_once(
            s,
            "  final String toStop;\n  final int approxFare;",
            "  final String toStop;\n  final String viaLandmarks;\n  final int approxFare;",
            "QingqiRoute.viaLandmarks field",
        )
        s = replace_once(
            s,
            "    required this.toStop,\n    required this.approxFare,",
            "    required this.toStop,\n    required this.viaLandmarks,\n    required this.approxFare,",
            "QingqiRoute.viaLandmarks constructor",
        )
        s = replace_once(
            s,
            "    toStop: m['to_stop']?.toString() ?? '',\n    approxFare:",
            "    toStop: m['to_stop']?.toString() ?? '',\n    viaLandmarks: m['via_landmarks']?.toString() ?? '',\n    approxFare:",
            "QingqiRoute.viaLandmarks map parse",
        )

    # Use actual qingqi route endpoints for any RouteLeg built inside qIn/qOut style blocks.
    # These replacements are deliberately broad but only change exact source/station pairs.
    replacements = [
        ("fromName: c.sourceName,\n          toName: c.srcMb!.name,", "fromName: _qingqiBoardingName(qIn, preferred: c.sourceName),\n          toName: _qingqiDropName(qIn, fallback: c.srcMb!.name),\n          intermediateStops: _qingqiVia(qIn),"),
        ("fromName: c.sourceName,\n          toName: c.srcOl!.name,", "fromName: _qingqiBoardingName(qIn, preferred: c.sourceName),\n          toName: _qingqiDropName(qIn, fallback: c.srcOl!.name),\n          intermediateStops: _qingqiVia(qIn),"),
        ("fromName: c.dstMb!.name,\n          toName: c.destName,", "fromName: _qingqiBoardingName(qOut, preferred: c.dstMb!.name),\n          toName: _qingqiDropName(qOut, fallback: c.destName),\n          intermediateStops: _qingqiVia(qOut),"),
        ("fromName: c.dstOl!.name,\n          toName: c.destName,", "fromName: _qingqiBoardingName(qOut, preferred: c.dstOl!.name),\n          toName: _qingqiDropName(qOut, fallback: c.destName),\n          intermediateStops: _qingqiVia(qOut),"),
    ]
    for old, new in replacements:
        count = s.count(old)
        if count:
            s = s.replace(old, new)
            print(f"OK: replaced {count} generic Qingqi display block(s)")

    # Add helper methods before the fallback block.
    helper = r'''
  // ── Human-readable stop/station names for Qingqi/Van legs ────────
  static String _cleanPlaceName(String value, {String fallback = ''}) {
    final v = value.trim();
    if (v.isEmpty) return fallback.trim();

    final lower = v.toLowerCase();
    const bad = {
      'nearest metro stop',
      'closest stop to dest',
      'nearby metro/ol varies',
      'nearby metro varies',
      'nearby ol varies',
      'metro stop',
      'station',
      'stop',
    };
    if (bad.contains(lower)) return fallback.trim();
    return v;
  }

  static String _qingqiBoardingName(QingqiRoute route, {required String preferred}) {
    final from = _cleanPlaceName(route.fromStop, fallback: preferred);
    return from.isNotEmpty ? from : preferred;
  }

  static String _qingqiDropName(QingqiRoute route, {required String fallback}) {
    final to = _cleanPlaceName(route.toStop, fallback: fallback);
    return to.isNotEmpty ? to : fallback;
  }

  static List<String> _qingqiVia(QingqiRoute route) {
    final raw = route.viaLandmarks.trim();
    if (raw.isEmpty) return const [];
    return raw
        .split(RegExp(r'[,>→-]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .where((e) => !_cleanPlaceName(e).toLowerCase().contains('varies'))
        .toList(growable: false);
  }

  static String _nodeName(dynamic node, String fallback) {
    if (node == null) return fallback;
    try {
      final name = (node.name as String?)?.trim() ?? '';
      return _cleanPlaceName(name, fallback: fallback).isNotEmpty
          ? _cleanPlaceName(name, fallback: fallback)
          : fallback;
    } catch (_) {
      return fallback;
    }
  }
'''
    if "static String _qingqiBoardingName" not in s:
        marker = "  // ── Generic fallback ──────────────────────────────────────────────"
        if marker in s:
            s = s.replace(marker, helper + "\n" + marker, 1)
            print("OK: inserted Qingqi name helper methods")
        else:
            print("WARN: fallback marker not found; helper methods not inserted")

    # Replace generic fallback invocation and method with location-aware fallback.
    s = s.replace("results.add(_fallbackRoute(sourceName, destName));", "results.add(_fallbackRouteFromCommon(common));")

    old_fallback = r'''  // ── Generic fallback ──────────────────────────────────────────────
  static RouteResult _fallbackRoute(String src, String dst) {
    return RouteResult(
      label: 'Suggested',
      legs: [
        RouteLeg(
          mode: 'Qingqi',
          fromName: src,
          toName: 'Nearest Metro Stop',
          fareRs: 30,
          timeMinutes: 12,
          walkKm: 0,
          icon: Icons.electric_rickshaw,
          color: const Color(0xFFF39C12),
        ),
        RouteLeg(
          mode: 'Metro Bus',
          fromName: 'Nearest Metro Stop',
          toName: 'Closest Stop to Dest',
          fareRs: 30,
          timeMinutes: 25,
          walkKm: 0,
          icon: Icons.directions_bus_rounded,
          color: const Color(0xFF27AE60),
        ),
        RouteLeg(
          mode: 'Qingqi',
          fromName: 'Closest Stop to Dest',
          toName: dst,
          fareRs: 20,
          timeMinutes: 12,
          walkKm: 0,
          icon: Icons.electric_rickshaw,
          color: const Color(0xFFF39C12),
        ),
      ],
      totalFare: 80,
      totalMinutes: 49,
      totalWalkKm: 0.0,
      accentColor: Colors.blueGrey,
      accentIcon: Icons.route,
    );
  }'''
    new_fallback = r'''  // ── Generic fallback with real stop/station names ──────────────────
  static RouteResult _fallbackRouteFromCommon(_RouteCommon c) {
    final srcHub = _nodeName(c.srcMb ?? c.srcOl ?? c.srcEb, 'Main Public Transport Hub');
    final dstHub = _nodeName(c.dstMb ?? c.dstOl ?? c.dstEb, 'Destination Public Transport Hub');
    final mainMode = c.srcOl != null && c.dstOl != null
        ? 'Orange Line'
        : c.srcEb != null && c.dstEb != null
            ? 'Electric Bus'
            : 'Metro Bus';

    final mainIcon = mainMode == 'Orange Line'
        ? Icons.train_rounded
        : Icons.directions_bus_rounded;
    final mainColor = mainMode == 'Orange Line'
        ? const Color(0xFFE67E22)
        : mainMode == 'Electric Bus'
            ? const Color(0xFF2980B9)
            : const Color(0xFF27AE60);

    return RouteResult(
      label: 'Suggested',
      legs: [
        RouteLeg(
          mode: 'Qingqi/Van',
          fromName: _cleanPlaceName(c.sourceName, fallback: 'Your Location'),
          toName: srcHub,
          fareRs: 30,
          timeMinutes: 12,
          walkKm: 0,
          icon: Icons.electric_rickshaw,
          color: const Color(0xFFF39C12),
        ),
        RouteLeg(
          mode: mainMode,
          fromName: srcHub,
          toName: dstHub,
          fareRs: mainMode == 'Electric Bus' ? 50 : 30,
          timeMinutes: 25,
          walkKm: 0,
          icon: mainIcon,
          color: mainColor,
        ),
        RouteLeg(
          mode: 'Qingqi/Van',
          fromName: dstHub,
          toName: _cleanPlaceName(c.destName, fallback: 'Destination'),
          fareRs: 20,
          timeMinutes: 12,
          walkKm: 0,
          icon: Icons.electric_rickshaw,
          color: const Color(0xFFF39C12),
        ),
      ],
      totalFare: mainMode == 'Electric Bus' ? 100 : 80,
      totalMinutes: 49,
      totalWalkKm: 0.0,
      accentColor: Colors.blueGrey,
      accentIcon: Icons.route,
    );
  }'''
    if old_fallback in s:
        s = s.replace(old_fallback, new_fallback, 1)
        print("OK: replaced generic fallback route")
    else:
        # regex fallback for formatting differences
        s2 = re.sub(
            r"  // ── Generic fallback .*?\n  static RouteResult _fallbackRoute\(String src, String dst\) \{.*?\n  \}",
            new_fallback,
            s,
            count=1,
            flags=re.S,
        )
        if s2 != s:
            s = s2
            print("OK: replaced generic fallback route by regex")
        else:
            print("WARN: old _fallbackRoute method not found; add _fallbackRouteFromCommon manually if compile error appears")

    if s != original:
        ENGINE.write_text(s, encoding="utf-8")
        print("OK: routing_engine.dart patched")
    else:
        print("WARN: routing_engine.dart unchanged")


def main():
    patch_engine()
    patch_database()
    print("\nDone. Now run: flutter clean && flutter pub get && flutter run")
    print("Backup files were created with .routeNameFix.bak extension.")

if __name__ == "__main__":
    main()
