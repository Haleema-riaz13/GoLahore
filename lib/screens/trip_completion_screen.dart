// ════════════════════════════════════════════════════════════════════════════
//  GoLahore — trip_completion_screen.dart
//  Saves completed trip to Firebase: users/{uid}/travel_history
//  Offline-safe: Firestore local write queues when offline, syncs on reconnect
//  lib/screens/trip_completion_screen.dart
// ════════════════════════════════════════════════════════════════════════════

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'search_routes_screen.dart';
import 'saved_routes_screen.dart';

class TripCompletionScreen extends StatefulWidget {
  final String price;       // Fare / savings shown (e.g. "Rs. 40")
  final String time;        // Total journey time (e.g. "35 min")
  final String language;    // App language state
  final String source;      // Trip origin name
  final String destination; // Trip destination name
  final String mode;        // Primary transport mode used

  const TripCompletionScreen({
    super.key,
    required this.price,
    required this.time,
    this.language    = "English",
    this.source      = '',
    this.destination = '',
    this.mode        = 'Public',
  });

  @override
  State<TripCompletionScreen> createState() => _TripCompletionScreenState();
}

// Simple confetti painter
class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<Map<String, dynamic>> particles;
  _ConfettiPainter(this.progress, this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final paint = Paint()..color = (p['color'] as Color).withOpacity((1 - progress).clamp(0, 1));
      final x = (p['x'] as double) * size.width + progress * (p['vx'] as double) * size.width;
      final y = (p['y'] as double) * size.height + progress * (p['vy'] as double) * size.height;
      final rot = progress * (p['rot'] as double);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 10, height: 6),
        const Radius.circular(2),
      ), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.progress != progress;
}

class _TripCompletionScreenState extends State<TripCompletionScreen>
    with SingleTickerProviderStateMixin {
  bool _themeDarkMode = false;
  static const Color _orange = Color(0xFFE28A2B);


  bool   _saving    = false;
  bool   _saved     = false;  // trip history saved
  int    _rating    = 0;
  String _savedDocId = '';
  bool   _routeSaved = false;
  bool   _tripHistorySaved = false; // controls save button
  bool   _showConfetti = false;

  late AnimationController _confettiCtrl;
  late Animation<double>   _confettiAnim;
  List<Map<String, dynamic>> _particles = [];

  static const List<Color> _confettiColors = [
    Color(0xFFE28A2B), Color(0xFF27AE60), Color(0xFF3498DB),
    Color(0xFFE74C3C), Color(0xFFF1C40F), Color(0xFF9B59B6),
    Colors.white,
  ];

  String _t(String ur, String ro, String en) {
    final lang = widget.language.trim().toLowerCase();
    if (lang == "urdu")       return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }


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
    // Auto-save trip to history on arrival
    _autoSaveTripHistory();

    _confettiCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2200));
    _confettiAnim = CurvedAnimation(
        parent: _confettiCtrl, curve: Curves.easeOut);

    // Pre-generate random particles
    final rng = math.Random();
    _particles = List.generate(60, (_) => {
      'x': rng.nextDouble(),
      'y': rng.nextDouble() * 0.5,
      'vx': (rng.nextDouble() - 0.5) * 0.6,
      'vy': rng.nextDouble() * 1.5 + 0.5,
      'rot': (rng.nextDouble() - 0.5) * 20,
      'color': _confettiColors[rng.nextInt(_confettiColors.length)],
    });
  }

  @override
  void dispose() {
    _confettiCtrl.dispose();
    super.dispose();
  }

  void _launchConfetti() {
    setState(() => _showConfetti = true);
    _confettiCtrl.forward(from: 0).then((_) {
      if (mounted) setState(() => _showConfetti = false);
    });
  }

  Future<void> _autoSaveTripHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      final src = widget.source.trim().isNotEmpty ? widget.source.trim() : 'Unknown';
      final dst = widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Unknown';
      final docRef = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('travel_history')
          .add({
        'route':       '$src → $dst',
        'source':      src,
        'destination': dst,
        'fare':        widget.price,
        'time':        widget.time,
        'mode':        widget.mode,
        'rating':      0,
        'timestamp':   FieldValue.serverTimestamp(),
        'uid':         user.uid,
      });
      if (mounted) setState(() {
        _saving              = false;
        _saved               = true;
        _tripHistorySaved    = true;
        _savedDocId          = docRef.id;
      });
    } catch (e) {
      debugPrint('⚠️ Trip save queued (offline?): $e');
      if (mounted) setState(() { _saving = false; _saved = true; _tripHistorySaved = true; });
    }
  }

  // ✅ Rating update — uses stored docId
  Future<void> _submitRating(int stars) async {
    setState(() => _rating = stars);
    final ratingLabel = [
      '', 'Very Poor', 'Poor', 'OK', 'Good', 'Excellent'
    ][stars];
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _savedDocId.isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('travel_history')
          .doc(_savedDocId)
          .update({
        'rating':      stars,
        'ratingLabel': ratingLabel,
      });

      // If user already saved this route, keep saved_routes rating in sync too.
      if (_routeSaved) {
        await RoutesSaveService.saveRoute(
          source: widget.source.trim().isNotEmpty ? widget.source.trim() : 'Unknown',
          destination: widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Unknown',
          type: widget.mode,
          fare: widget.price,
          time: widget.time,
          ratingLabel: ratingLabel,
          rating: stars,
        );
      }
    } catch (e) {
      debugPrint('Rating update error: $e');
    }
  }

  // ── Save Route to saved_routes ──────────────────────────────────────────
  Future<void> _saveRoute() async {
    if (_routeSaved) return;
    final src = widget.source.trim().isNotEmpty ? widget.source.trim() : 'Unknown';
    final dst = widget.destination.trim().isNotEmpty ? widget.destination.trim() : 'Unknown';
    final ratingLabel = _rating > 0
        ? ['', 'Very Poor', 'Poor', 'OK', 'Good', 'Excellent'][_rating]
        : '';

    await RoutesSaveService.saveRoute(
      source:      src,
      destination: dst,
      type:        widget.mode,
      fare:        widget.price,
      time:        widget.time,
      ratingLabel: ratingLabel,
      rating:      _rating,
    );
    if (mounted) {
      setState(() => _routeSaved = true);
      _launchConfetti(); // 🎉 Party popper!
    }
  }
  // ════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    // Localization strings
    final screenTitle  = _t("سفر مکمل 🎉", "Safar Mukammal 🎉", "Trip Complete 🎉");
    final timeLabel    = _t("صرف شدہ وقت", "Safar ka waqt", "Time taken");
    final savingsLabel = _t("کرایہ", "Kiraya", "Fare");
    final badgeLabel   = _t("بیج", "Badge", "AI Badge");
    final rateLabel    = _t("سفر کو ریٹ کریں", "Rate karein", "Rate this trip");
    final doneBtn      = _t("مکمل", "MUKAMMAL", "DONE");

    final src = widget.source.trim().isNotEmpty ? widget.source : '—';
    final dst = widget.destination.trim().isNotEmpty ? widget.destination : '—';

    return Scaffold(
      backgroundColor: (_screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4)),
      body: Stack(
        children: [
          // ── Main content ──────────────────────────────────────────
          Stack(
            children: [
              // Background
              Positioned.fill(
                child: Image.asset(
                  'assets/mosque.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: Colors.black),
                ),
              ),

              // Dark overlay
              Positioned.fill(
                child: Container(color: _screenDark ? Colors.black.withOpacity(0.72) : Colors.white.withOpacity(0.86)),
              ),

              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 50),

                    // Save indicator (top right badge)
                    Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 22),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          child: _saving
                              ? Row(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(width: 14, height: 14,
                                child: CircularProgressIndicator(
                                    color: _screenTextSecondary, strokeWidth: 1.5)),
                            const SizedBox(width: 6),
                            Text(
                              _t("محفوظ ہو رہا ہے...", "Save ho raha hai...",
                                  "Saving..."),
                              style: TextStyle(
                                  color: _screenTextMuted, fontSize: 11),
                            ),
                          ])
                              : _saved
                              ? Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.check_circle_outline_rounded,
                                color: Colors.greenAccent, size: 15),
                            const SizedBox(width: 5),
                            Text(
                              _t("محفوظ ✓", "Saved ✓", "Saved ✓"),
                              style: const TextStyle(
                                  color: Colors.greenAccent, fontSize: 11),
                            ),
                          ])
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Title
                    Text(
                      screenTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _screenTextPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),

                    // Route display
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        '$src → $dst',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: _screenTextSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                    ),

                    const SizedBox(height: 34),

                    // Summary card (glassmorphism)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _screenDark ? Colors.white.withOpacity(0.11) : Colors.white.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: _screenBorder),
                        ),
                        child: Column(
                          children: [
                            _buildSummaryRow(
                                Icons.timer_rounded, timeLabel, widget.time),
                            const SizedBox(height: 22),
                            _buildSummaryRow(Icons.account_balance_wallet_rounded,
                                savingsLabel, widget.price),
                            const SizedBox(height: 22),
                            _buildSummaryRow(
                                Icons.emoji_events_rounded, badgeLabel, "100 pts"),
                            const SizedBox(height: 22),
                            _buildSummaryRow(
                                Icons.directions_rounded,
                                _t("موڈ", "Mode", "Mode"),
                                widget.mode),

                            // ── Star Rating ─────────────────────────────────────
                            const SizedBox(height: 28),
                            Text(
                              rateLabel,
                              style: TextStyle(
                                  color: _screenTextSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(5, (i) {
                                final star = i + 1;
                                return GestureDetector(
                                  onTap: () => _submitRating(star),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 2),
                                    child: Icon(
                                      star <= _rating
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      color: star <= _rating
                                          ? Colors.amber
                                          : (_screenDark ? Colors.white38 : Colors.black26),
                                      size: 34,
                                    ),
                                  ),
                                );
                              }),
                            ),
                            if (_rating > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  [
                                    '',
                                    _t("بہت برا", "Bohat bura", "Very Poor"),
                                    _t("برا", "Bura", "Poor"),
                                    _t("ٹھیک ہے", "Theek hai", "OK"),
                                    _t("اچھا", "Acha", "Good"),
                                    _t("بہترین!", "Behtareen!", "Excellent!"),
                                  ][_rating],
                                  style: const TextStyle(
                                      color: Colors.amber,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // ── Save Route button ──────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 12),
                      child: GestureDetector(
                        onTap: _routeSaved ? null : _saveRoute,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: double.infinity,
                          height: 50,
                          decoration: BoxDecoration(
                            color: _routeSaved
                                ? Colors.green.withOpacity(_screenDark ? 0.15 : 0.10)
                                : (_screenDark ? Colors.white.withOpacity(0.1) : Colors.white.withOpacity(0.92)),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _routeSaved
                                  ? Colors.green.withOpacity(0.5)
                                  : _screenBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _routeSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: _routeSaved
                                    ? Colors.greenAccent
                                    : Colors.white70,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _routeSaved
                                    ? _t("روٹ محفوظ ہو گیا ✓", "Route Save Ho Gaya ✓", "Route Saved ✓")
                                    : _t("یہ روٹ محفوظ کریں", "Ye Route Save Karein", "Save This Route"),
                                style: TextStyle(
                                  color: _routeSaved
                                      ? Colors.greenAccent
                                      : _screenTextSecondary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // DONE button
                    Padding(
                      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 44),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: (_screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4)),
                            foregroundColor: _screenDark ? Colors.white : Colors.black,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18)),
                          ),
                          onPressed: () {
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => SearchRoutesScreen(
                                      language: widget.language)),
                                  (route) => false,
                            );
                          },
                          child: Text(
                            doneBtn,
                            style: TextStyle(
                                color: _screenDark ? Colors.white : Colors.black,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                letterSpacing: 1.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // ── Confetti overlay ────────────────────────────────────
          if (_showConfetti)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confettiAnim,
                  builder: (_, __) => CustomPaint(
                    painter: _ConfettiPainter(
                        _confettiAnim.value, _particles),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          // Celebration text overlay
          if (_showConfetti)
            Positioned(
              top: 100,
              left: 0, right: 0,
              child: AnimatedBuilder(
                animation: _confettiAnim,
                builder: (_, __) => Opacity(
                  opacity: (1 - _confettiAnim.value * 1.5).clamp(0, 1),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      decoration: BoxDecoration(
                        color: _screenDark ? Colors.black87 : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: const Color(0xFFE28A2B), width: 1.5),
                      ),
                      child: Text(
                        _t('🎉 روٹ محفوظ ہو گیا!',
                            '🎉 Route Save Ho Gaya!',
                            '🎉 Route Saved!'),
                        style: TextStyle(
                          color: _screenTextPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _screenSoftSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.orangeAccent, size: 22),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: _screenTextSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500)),
              Text(value,
                  style: TextStyle(
                      color: _screenTextPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Confetti overlay widget ───────────────────────────────────────────────