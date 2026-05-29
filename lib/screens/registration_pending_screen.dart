import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'driver_dashboard.dart';

// =========================================================
// SCREEN: REGISTRATION PENDING
// - Shows verification status
// - HOLD icon 3 seconds → navigate to Dashboard (when approved)
// - Progress ring fills as you hold
// =========================================================
class RegistrationPendingScreen extends StatefulWidget {
  final String language;
  const RegistrationPendingScreen({super.key, required this.language});

  @override
  State<RegistrationPendingScreen> createState() => _RegistrationPendingScreenState();
}

class _RegistrationPendingScreenState extends State<RegistrationPendingScreen>
    with SingleTickerProviderStateMixin {

  // ── Hold-to-navigate state ────────────────────────────────
  bool _isHolding = false;
  double _holdProgress = 0.0; // 0.0 → 1.0
  Timer? _holdTimer;
  static const int _holdDurationMs = 3000;
  static const int _tickMs = 30;

  // ── TRANSLATIONS ──────────────────────────────────────────
  String get _title {
    if (widget.language == "Urdu") return "درخواست موصول ہو گئی!";
    if (widget.language == "Roman Urdu") return "Arzi Mil Gayi Hai!";
    return "Application Received!";
  }

  String get _subtitle {
    if (widget.language == "Urdu") {
      return "آپ کی فراہم کردہ معلومات کی جانچ پڑتال کی جا رہی ہے۔ تصدیق مکمل ہونے پر آپ کو مطلع کر دیا جائے گا۔";
    }
    if (widget.language == "Roman Urdu") {
      return "Aap ki info check ho rahi hai. Tasdeeq hote hi aapko bata diya jayega.";
    }
    return "Your documents are under review. Our team is verifying your details for the GoLahore fleet.";
  }

  String get _progressText {
    if (widget.language == "Urdu") return "تصدیق کا عمل جاری ہے (24-48 گھنٹے)";
    if (widget.language == "Roman Urdu") return "Tasdeeq jaari hai (24-48 ghante)";
    return "Verification in progress (24-48h)";
  }

  String get _homeBtn {
    if (widget.language == "Urdu") return "ہوم اسکرین پر واپس جائیں";
    if (widget.language == "Roman Urdu") return "HOME PAR JAYEIN";
    return "BACK TO HOME";
  }

  String get _holdHint {
    if (widget.language == "Urdu") return "آئیکن کو 3 سیکنڈ دبائے رکھیں تاکہ ڈیش بورڈ کھلے";
    if (widget.language == "Roman Urdu") return "Icon ko 3 second dabaye rakhein → Dashboard khulay ga";
    return "Hold icon 3 seconds → Dashboard opens";
  }

  // ── Hold logic ────────────────────────────────────────────
  void _startHold() {
    setState(() {
      _isHolding = true;
      _holdProgress = 0.0;
    });

    _holdTimer = Timer.periodic(const Duration(milliseconds: _tickMs), (timer) {
      if (!mounted) { timer.cancel(); return; }

      setState(() {
        _holdProgress += _tickMs / _holdDurationMs;
      });

      if (_holdProgress >= 1.0) {
        timer.cancel();
        _holdProgress = 1.0;
        _navigateToDashboard();
      }
    });
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    if (mounted) {
      setState(() {
        _isHolding = false;
        _holdProgress = 0.0;
      });
    }
  }

  void _navigateToDashboard() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            DriverDashboard(language: widget.language),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          // Background
          Positioned.fill(
            child: Opacity(
              opacity: 0.15,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0D0D0D))),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withOpacity(0.4), Colors.black],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 35.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [

                  // ── HOLD-TO-NAVIGATE ICON ──────────────────
                  _buildHoldIcon(),

                  const SizedBox(height: 50),

                  // ── Title ─────────────────────────────────
                  Text(
                    _title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    _subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 14,
                      fontWeight: FontWeight.w300,
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // ── Status Card ────────────────────────────
                  _buildStatusCard(),

                  const SizedBox(height: 16),

                  // ── Hold hint ─────────────────────────────
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: _isHolding ? 1.0 : 0.5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withOpacity(_isHolding ? 0.12 : 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.orangeAccent.withOpacity(_isHolding ? 0.4 : 0.1),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isHolding ? Icons.touch_app_rounded : Icons.touch_app_outlined,
                            color: Colors.orangeAccent,
                            size: 14,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _isHolding
                                  ? '${(_holdProgress * 100).toInt()}% — Release nahi karna!'
                                  : _holdHint,
                              style: TextStyle(
                                color: Colors.orangeAccent.withOpacity(0.9),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 50),

                  // ── Back to Home Button ────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withOpacity(0.05),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: Colors.white12),
                        ),
                      ),
                      onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                      child: Text(
                        _homeBtn,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── HOLD ICON WIDGET ──────────────────────────────────────
  Widget _buildHoldIcon() {
    return GestureDetector(
      onLongPressStart: (_) => _startHold(),
      onLongPressEnd: (_) => _cancelHold(),
      onLongPressCancel: () => _cancelHold(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer ripple rings
          _buildRipple(200, Colors.orangeAccent.withOpacity(_isHolding ? 0.15 : 0.07)),
          _buildRipple(160, Colors.orangeAccent.withOpacity(_isHolding ? 0.25 : 0.12)),

          // Progress ring (fills as user holds)
          SizedBox(
            width: 150,
            height: 150,
            child: CircularProgressIndicator(
              value: _holdProgress > 0 ? _holdProgress : null,
              strokeWidth: _holdProgress > 0 ? 4 : 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                _holdProgress >= 1.0 ? Colors.greenAccent : Colors.orangeAccent,
              ),
              backgroundColor: Colors.white.withOpacity(0.08),
            ),
          ),

          // Icon container
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 120,
            width: 120,
            decoration: BoxDecoration(
              color: _isHolding ? const Color(0xFF221A00) : const Color(0xFF1A1A1A),
              shape: BoxShape.circle,
              border: Border.all(
                color: _isHolding
                    ? Colors.orangeAccent.withOpacity(0.6)
                    : Colors.orangeAccent.withOpacity(0.25),
                width: _isHolding ? 2.5 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.orangeAccent.withOpacity(_isHolding ? 0.35 : 0.12),
                  blurRadius: _isHolding ? 40 : 20,
                  spreadRadius: _isHolding ? 8 : 3,
                ),
              ],
            ),
            child: Icon(
              _holdProgress >= 1.0
                  ? Icons.check_circle_rounded
                  : Icons.verified_user_rounded,
              size: 52,
              color: _holdProgress >= 1.0 ? Colors.greenAccent : Colors.orangeAccent,
            ),
          ),
        ],
      ),
    );
  }

  // ── STATUS CARD ───────────────────────────────────────────
  Widget _buildStatusCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Icon(Icons.timer_sharp, color: Colors.orangeAccent, size: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _progressText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.orangeAccent,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.orangeAccent.withOpacity(0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRipple(double size, Color color) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}