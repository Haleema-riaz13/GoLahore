import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/transitions.dart';
import 'select_language_screen.dart';
import 'search_routes_screen.dart';
import 'private_transport_booking_screen.dart';
import 'driver_dashboard.dart';

// ════════════════════════════════════════════════════════════════════
//  GoLahore — display_screen.dart  [SMART ROUTING]
//
//  Logic:
//  1st time open → Language screen → Mode screen (normal flow)
//
//  Returning user (last_mode saved in SharedPreferences):
//    last_mode = 'public'  → SearchRoutesScreen (Public transport)
//    last_mode = 'private' → PrivateTransportBookingScreen
//    last_mode = 'driver'  → DriverDashboard
//
//  Agar Firebase user logged out ho chuka ho → SelectLanguageScreen
// ════════════════════════════════════════════════════════════════════

class DisplayScreen extends StatefulWidget {
  const DisplayScreen({super.key});

  @override
  State<DisplayScreen> createState() => _DisplayScreenState();
}

class _DisplayScreenState extends State<DisplayScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double>   _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ── Smart navigation on "TAP TO START" ───────────────────────────
  Future<void> _handleStartNavigation() async {
    final prefs    = await SharedPreferences.getInstance();
    final lang     = prefs.getString('selected_language') ?? 'English';
    final lastMode = prefs.getString('last_mode');          // public / private / driver
    final user     = FirebaseAuth.instance.currentUser;

    if (!mounted) return;

    // ── First time ever (no language chosen yet) ──────────────────
    if (lastMode == null) {
      Navigator.of(context).push(createSmoothRoute(const SelectLanguageScreen()));
      return;
    }

    // ── Returning user: but not logged in → re-login ──────────────
    if (user == null) {
      Navigator.of(context).push(createSmoothRoute(const SelectLanguageScreen()));
      return;
    }

    // ── Returning user: go straight to last used mode ─────────────
    switch (lastMode) {
      case 'driver':
        Navigator.of(context).pushReplacement(
          createSmoothRoute(DriverDashboard(language: lang)),
        );
        break;
      case 'private':
        Navigator.of(context).pushReplacement(
          createSmoothRoute(PrivateTransportBookingScreen(language: lang)),
        );
        break;
      case 'public':
      default:
        Navigator.of(context).pushReplacement(
          createSmoothRoute(SearchRoutesScreen(language: lang)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/mosque.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0A0A0A)),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.4, 0.9],
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.black.withValues(alpha: 0.3),
                    Colors.black,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  _buildModernLogo(),
                  const SizedBox(height: 25),
                  const Text(
                    "GO LAHORE",
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w100,
                      color: Colors.white,
                      letterSpacing: 10,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      "An intelligent route advisor for multimodal transport",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 0.8,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const Spacer(),
                  ScaleTransition(
                    scale: _pulseAnimation,
                    child: _buildTapToStartButton(context),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernLogo() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 110, width: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFE67E22), Color(0xFFD35400)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE67E22).withValues(alpha: 0.25),
                blurRadius: 25,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(Icons.directions_bus_filled_rounded, size: 38, color: Colors.white),
        ),
      ],
    );
  }

  Widget _buildTapToStartButton(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(40),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.white.withValues(alpha: 0.03),
          child: InkWell(
            onTap: _handleStartNavigation,
            splashColor: const Color(0xFFE67E22).withValues(alpha: 0.2),
            highlightColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 35, vertical: 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "TAP TO START",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                    ),
                  ),
                  SizedBox(width: 15),
                  Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFE67E22), size: 14),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}