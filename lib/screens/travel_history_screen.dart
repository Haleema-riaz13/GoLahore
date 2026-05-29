// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — travel_history_screen.dart
//  Loads real trip history from Firebase Firestore
//  Collection: users/{uid}/travel_history  (ordered by timestamp desc)
//  Offline-safe: shows cached Firestore data when no internet
//  lib/screens/travel_history_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // add intl to pubspec if not already present

class TravelHistoryScreen extends StatefulWidget {
  final String language;

  const TravelHistoryScreen({super.key, this.language = "English"});

  @override
  State<TravelHistoryScreen> createState() => _TravelHistoryScreenState();
}

class _TravelHistoryScreenState extends State<TravelHistoryScreen> {
  bool _themeDarkMode = false;


  // ── Colors ───────────────────────────────────────────────────────────────
  Color get _bg => _screenDark ? const Color(0xFF121212) : const Color(0xFFF4F4F4);
  Color get _appBar => _screenDark ? const Color(0xFF1A1A1A) : Colors.white;
  Color get _card => _screenDark ? const Color(0xFF1E1E1E) : Colors.white;
  static const Color _orange  = Color(0xFFE28A2B);

  // ── State ────────────────────────────────────────────────────────────────
  bool                        _loading = true;
  List<Map<String, dynamic>>  _history = [];
  String?                     _error;

  // ── Localization ─────────────────────────────────────────────────────────
  String _t(String ur, String ro, String en) {
    final lang = widget.language.trim().toLowerCase();
    if (lang == "urdu")       return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  // ── Icon helper ──────────────────────────────────────────────────────────
  IconData _modeIcon(String mode) {
    final m = mode.toLowerCase();
    if (m.contains('orange') || m.contains('train')) return Icons.train_rounded;
    if (m.contains('qingqi') || m.contains('rickshaw')) return Icons.electric_rickshaw_rounded;
    if (m.contains('taxi') || m.contains('car') || m.contains('uber') || m.contains('careem'))
      return Icons.local_taxi_rounded;
    if (m.contains('bike') || m.contains('motor')) return Icons.two_wheeler_rounded;
    if (m.contains('walk')) return Icons.directions_walk_rounded;
    return Icons.directions_bus_filled_rounded; // default: bus
  }

  Color _modeColor(String mode) {
    final m = mode.toLowerCase();
    if (m.contains('orange'))   return const Color(0xFFE67E22);
    if (m.contains('metro'))    return const Color(0xFF27AE60);
    if (m.contains('electric')) return const Color(0xFF2980B9);
    if (m.contains('feeder'))   return const Color(0xFF8E44AD);
    if (m.contains('qingqi') || m.contains('rickshaw')) return const Color(0xFFE74C3C);
    if (m.contains('taxi') || m.contains('uber') || m.contains('careem'))
      return const Color(0xFF1ABC9C);
    if (m.contains('bike'))     return const Color(0xFF3498DB);
    return Colors.blueAccent;
  }

  // ── Format Timestamp ─────────────────────────────────────────────────────
  String _formatDate(dynamic ts) {
    try {
      final DateTime dt = (ts is Timestamp)
          ? ts.toDate()
          : DateTime.parse(ts.toString());
      return DateFormat('MMM d, yyyy  h:mm a').format(dt);
    } catch (_) {
      return ts?.toString() ?? '—';
    }
  }

  // ════════════════════════════════════════════════════════════════════════
  //  FIREBASE LOAD
  //  Collection path: users/{uid}/travel_history
  //  Each doc fields: route, fare, time, mode, timestamp, source, destination
  // ════════════════════════════════════════════════════════════════════════

  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);


  Future<void> _loadScreenTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _themeDarkMode = prefs.getBool('dark_mode') ?? false;
    });
  }
  @override
  void initState() {
    super.initState();
    _loadScreenTheme();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() { _loading = false; _error = 'not_logged_in'; });
      return;
    }

    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('travel_history')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .get(const GetOptions(source: Source.serverAndCache));
      // ↑ serverAndCache = tries server first, falls back to offline cache

      if (!mounted) return;

      final List<Map<String, dynamic>> loaded = snap.docs.map((doc) {
        final d = doc.data();
        return {
          'id':          doc.id,
          'route':       d['route']       ?? '${d['source'] ?? '?'} → ${d['destination'] ?? '?'}',
          'fare':        d['fare']        ?? 'Rs. —',
          'time':        d['time']        ?? '—',
          'mode':        d['mode']        ?? 'Public',
          'timestamp':   d['timestamp'],
          'fromCache':   snap.metadata.isFromCache,
        };
      }).toList();

      setState(() {
        _history = loaded;
        _loading = false;
      });

    } catch (e) {
      debugPrint('TravelHistory load error: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _error   = e.toString();
        });
      }
    }
  }

  // ════════════════════════════════════════════════════════════════════════
  //  DELETE a single trip entry
  // ════════════════════════════════════════════════════════════════════════
  Future<void> _deleteTrip(String docId, int index) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Optimistic UI remove
    final removed = _history[index];
    setState(() => _history.removeAt(index));

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('travel_history')
          .doc(docId)
          .delete();
    } catch (_) {
      // Rollback on failure
      if (mounted) setState(() => _history.insert(index, removed));
    }
  }

  // ════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _appBar,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: _screenDark ? Colors.white : const Color(0xFF111111), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _t("سفر کی تاریخ", "Safar ki History", "Travel History"),
          style: TextStyle(
              color: _screenTextPrimary, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          // Refresh button
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: _screenTextSecondary, size: 22),
            onPressed: _loadHistory,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Subtle background
          Positioned.fill(
            child: Opacity(
              opacity: 0.12,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          ),

          // Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),

                  // Subheader
                  Row(
                    children: [
                      Text(
                        _t("حالیہ مکمل شدہ سفر", "Haliyah mukammal safar",
                            "Recent Completed Journeys"),
                        style: TextStyle(
                            color: _screenTextSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                      ),
                      const Spacer(),
                      if (!_loading && _history.isNotEmpty)
                        Text(
                          '${_history.length} ${_t("سفر", "safar", "trips")}',
                          style: TextStyle(
                              color: _orange,
                              fontSize: 12,
                              fontWeight: FontWeight.w700),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Offline cache badge
                  if (!_loading && _history.isNotEmpty && _history.first['fromCache'] == true)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.orange.withOpacity(0.3)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.wifi_off_rounded,
                            color: Colors.orange, size: 15),
                        const SizedBox(width: 8),
                        Text(
                          _t("آف لائن ڈیٹا دکھایا جا رہا ہے",
                              "Offline data dikh raha hai",
                              "Showing cached data (offline)"),
                          style: const TextStyle(
                              color: Colors.orange, fontSize: 12),
                        ),
                      ]),
                    ),

                  // Body states
                  Expanded(child: _buildBody()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return _buildLoading();
    if (_error != null) return _buildError();
    if (_history.isEmpty) return _buildEmpty();
    return _buildList();
  }

  // ── Loading ───────────────────────────────────────────────────────────────
  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: _orange, strokeWidth: 2.5),
          const SizedBox(height: 18),
          Text(
            _t("سفر کی تاریخ لوڈ ہو رہی ہے...",
                "History load ho rahi hai...",
                "Loading your trip history..."),
            style: TextStyle(color: _screenTextSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ── Error ─────────────────────────────────────────────────────────────────
  Widget _buildError() {
    final isNotLoggedIn = _error == 'not_logged_in';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isNotLoggedIn ? Icons.lock_outline_rounded : Icons.cloud_off_rounded,
            color: Colors.white24,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            isNotLoggedIn
                ? _t("لاگ ان کریں", "Login karein", "Please log in to view history")
                : _t("ڈیٹا لوڈ نہ ہو سکا", "Data load nahi hua",
                "Could not load history"),
            style: TextStyle(
                color: _screenTextSecondary, fontSize: 15, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          if (!isNotLoggedIn)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(_t("دوبارہ کوشش", "Dobara koshish", "Try Again")),
              onPressed: _loadHistory,
            ),
        ],
      ),
    );
  }

  // ── Empty ─────────────────────────────────────────────────────────────────
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_rounded, color: _screenBorder, size: 72),
          const SizedBox(height: 18),
          Text(
            _t("ابھی تک کوئی سفر مکمل نہیں",
                "Abhi tak koi safar nahi",
                "No trips completed yet"),
            style: TextStyle(
                color: _screenTextMuted,
                fontSize: 15,
                fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _t("سفر مکمل ہونے پر یہاں نظر آئے گا",
                "Trip mukammal hone par yahan ayega",
                "Completed trips will appear here"),
            style: TextStyle(color: _screenTextMuted, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ── List ──────────────────────────────────────────────────────────────────
  Widget _buildList() {
    return RefreshIndicator(
      color: _orange,
      backgroundColor: _card,
      onRefresh: _loadHistory,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics()),
        itemCount: _history.length,
        itemBuilder: (context, index) {
          final item = _history[index];
          return _buildHistoryTile(item, index);
        },
      ),
    );
  }

  // ── History Tile ──────────────────────────────────────────────────────────
  Widget _buildHistoryTile(Map<String, dynamic> item, int index) {
    final mode      = item['mode']?.toString() ?? 'Public';
    final route     = item['route']?.toString() ?? '—';
    final fare      = item['fare']?.toString() ?? 'Rs. —';
    final time      = item['time']?.toString() ?? '—';
    final dateStr   = _formatDate(item['timestamp']);
    final iconData  = _modeIcon(mode);
    final iconColor = _modeColor(mode);
    final docId     = item['id']?.toString() ?? '';

    return Dismissible(
      key: Key(docId.isNotEmpty ? docId : '$index-$route'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
        ),
        alignment: Alignment.centerRight,
        child: const Icon(Icons.delete_outline_rounded,
            color: Colors.redAccent, size: 26),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: (_screenDark ? const Color(0xFF1E1E1E) : Colors.white),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: Text(
              _t("حذف کریں؟", "Delete karein?", "Delete this trip?"),
              style: TextStyle(
                  color: _screenTextPrimary, fontWeight: FontWeight.w700),
            ),
            content: Text(
              route,
              style: TextStyle(color: _screenTextSecondary, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  _t("منسوخ", "Nahi", "Cancel"),
                  style: TextStyle(color: _screenTextSecondary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(_t("حذف", "Delete", "Delete")),
              ),
            ],
          ),
        ) ?? false;
      },
      onDismissed: (_) => _deleteTrip(docId, index),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            // Mode icon
            CircleAvatar(
              backgroundColor: iconColor.withOpacity(0.12),
              child: Icon(iconData, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    route,
                    style: TextStyle(
                        color: _screenTextPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$dateStr  •  $mode',
                    style: TextStyle(color: _screenTextMuted, fontSize: 11),
                  ),
                  if (time != '—' && time.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(children: [
                      const Icon(Icons.timer_outlined,
                          color: Colors.white24, size: 12),
                      const SizedBox(width: 4),
                      Text(time,
                          style: const TextStyle(
                              color: Colors.white24, fontSize: 11)),
                    ]),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Fare
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fare,
                  style: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.w900,
                      fontSize: 14),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}