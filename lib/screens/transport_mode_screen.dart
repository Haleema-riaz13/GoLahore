import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/transitions.dart';
import 'welcome_screen.dart';
import 'user_mode_screen.dart';

// ════════════════════════════════════════════════════════════════════
//  transport_mode_screen.dart
//  Public → saves last_mode = 'public'
//  Private → goes to UserModeScreen (passenger/driver choice)
// ════════════════════════════════════════════════════════════════════

class TransportModeScreen extends StatefulWidget {
  final String language;
  const TransportModeScreen({super.key, required this.language});

  @override
  State<TransportModeScreen> createState() => _TransportModeScreenState();
}

class _TransportModeScreenState extends State<TransportModeScreen> {
  String? selectedMode;
  bool isLoading = false;

  void _handleModeSelection(String mode) async {
    setState(() {
      selectedMode = mode;
      isLoading    = true;
    });

    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;

    if (mode == "Public") {
      // ── Save last_mode = 'public' ─────────────────────────────────
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_mode', 'public');

      if (!mounted) return;
      Navigator.push(context, createSmoothRoute(WelcomeScreen(language: widget.language)));
    } else {
      // Private → user/driver choice in UserModeScreen
      // last_mode will be saved inside UserModeScreen after final choice
      Navigator.push(context, createSmoothRoute(UserModeScreen(language: widget.language)));
    }

    if (mounted) setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    String title       = "CHOOSE MODE";
    String privateText = "Private Mode";
    String publicText  = "Public Mode";

    if (widget.language == "Urdu") {
      title       = "موڈ منتخب کریں";
      privateText = "پرائیویٹ موڈ";
      publicText  = "پبلک موڈ";
    } else if (widget.language == "Roman Urdu") {
      title       = "MODE CHUNEIN";
      privateText = "Private Mode";
      publicText  = "Public Mode";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.transparent, Colors.black],
              ).createShader(rect),
              blendMode: BlendMode.dstIn,
              child: Image.asset(
                'assets/mosque.jpg',
                fit: BoxFit.cover,
                color: Colors.black.withValues(alpha: 0.4),
                colorBlendMode: BlendMode.darken,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25.0),
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  Text(title,
                    style: const TextStyle(
                      color: Colors.white, fontSize: 34,
                      fontWeight: FontWeight.w900, letterSpacing: 2.0,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 4, width: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE28A2B),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Spacer(),
                  _buildHeavyCard(title: privateText, icon: Icons.directions_car_filled_rounded, modeValue: "Private"),
                  const SizedBox(height: 25),
                  _buildHeavyCard(title: publicText,  icon: Icons.directions_bus_rounded,        modeValue: "Public"),
                  const Spacer(flex: 2),
                ],
              ),
            ),
          ),
          if (isLoading) _buildModernLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildHeavyCard({required String title, required IconData icon, required String modeValue}) {
    bool isSelected = selectedMode == modeValue;

    return GestureDetector(
      onTap: isLoading ? null : () => _handleModeSelection(modeValue),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: isSelected ? Colors.orangeAccent.withValues(alpha: 0.15) : const Color(0xFF161616),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: isSelected ? const Color(0xFFE28A2B) : Colors.white10, width: 2),
          boxShadow: isSelected
              ? [BoxShadow(color: const Color(0xFFE28A2B).withValues(alpha: 0.2), blurRadius: 20)]
              : [],
        ),
        child: Row(
          children: [
            Container(
              height: 65, width: 65,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFE28A2B) : Colors.black,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, color: isSelected ? Colors.white : Colors.white38, size: 32),
            ),
            const SizedBox(width: 20),
            Text(title, style: TextStyle(
              color: isSelected ? Colors.white : Colors.white60,
              fontSize: 20, fontWeight: FontWeight.w800,
            )),
            const Spacer(),
            Icon(
              isSelected ? Icons.check_circle_rounded : Icons.arrow_forward_ios_rounded,
              color: isSelected ? const Color(0xFFE28A2B) : Colors.white10,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernLoadingOverlay() {
    String loadingMsg = "Preparing your journey...";
    if (widget.language == "Urdu")       loadingMsg = "آپ کا سفر تیار کیا جا رہا ہے...";
    if (widget.language == "Roman Urdu") loadingMsg = "Safar ki tayari ho rahi hai...";

    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          color: Colors.black.withValues(alpha: 0.8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 70, height: 70,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE28A2B)),
                ),
              ),
              const SizedBox(height: 35),
              Text(
                "SELECTING $selectedMode".toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 14,
                    fontWeight: FontWeight.w900, letterSpacing: 4),
              ),
              const SizedBox(height: 12),
              Text(loadingMsg,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w300),
              ),
            ],
          ),
        ),
      ),
    );
  }
}