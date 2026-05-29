import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/transitions.dart';
import 'transport_mode_screen.dart';

// ════════════════════════════════════════════════════════════════════
//  select_language_screen.dart
//
//  - Saves selected_language to SharedPreferences
//  - Clears last_mode so next time user picks mode fresh
//    (language change = fresh start through mode selection)
//  - If user already logged in → TransportModeScreen
//    (they need to pick public/private again since language changed)
//  - If not logged in → TransportModeScreen
// ════════════════════════════════════════════════════════════════════

class SelectLanguageScreen extends StatefulWidget {
  const SelectLanguageScreen({super.key});

  @override
  State<SelectLanguageScreen> createState() => _SelectLanguageScreenState();
}

class _SelectLanguageScreenState extends State<SelectLanguageScreen> {
  String selectedLang = "";
  bool   isLoading    = false;

  void _handleLanguageSelection(String lang) async {
    setState(() {
      selectedLang = lang;
      isLoading    = true;
    });

    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;

    // ── Save language; clear last_mode (fresh mode choice needed) ──
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_language', lang);
    await prefs.setBool('has_completed_onboarding', true);
    // ✅ Clear last_mode: after language change, user must re-pick mode
    // This prevents going to a stale screen with old language
    await prefs.remove('last_mode');

    if (!mounted) return;

    // Always go to TransportModeScreen — user picks public/private
    // (login check happens inside each mode's flow)
    Navigator.pushReplacement(
      context,
      createSmoothRoute(TransportModeScreen(language: lang)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.15,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Column(
                children: [
                  const SizedBox(height: 70),
                  _buildHeaderLogo(),
                  const SizedBox(height: 35),
                  const Text(
                    "Select Language",
                    style: TextStyle(
                      color: Colors.white, fontSize: 34,
                      fontWeight: FontWeight.w900, letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Tap your preferred language to get started",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 15, fontWeight: FontWeight.w300,
                    ),
                  ),
                  const SizedBox(height: 60),
                  Expanded(
                    child: ListView(
                      physics: const BouncingScrollPhysics(),
                      children: [
                        _buildModernLangTile("English",     "Official Language",        Icons.language_rounded),
                        _buildModernLangTile("Urdu",        "اردو - قومی زبان",         Icons.translate_rounded),
                        _buildModernLangTile("Roman Urdu",  "Urdu in English Script",   Icons.history_edu_rounded),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isLoading) _buildModernLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildHeaderLogo() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.orangeAccent.withValues(alpha: 0.05),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.15), width: 1),
      ),
      child: const Icon(Icons.translate_rounded, color: Colors.orangeAccent, size: 45),
    );
  }

  Widget _buildModernLangTile(String title, String subtitle, IconData icon) {
    bool isBeingSelected = selectedLang == title && isLoading;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: InkWell(
        onTap: isLoading ? null : () => _handleLanguageSelection(title),
        borderRadius: BorderRadius.circular(25),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isBeingSelected
                ? Colors.orangeAccent.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: isBeingSelected ? Colors.orangeAccent : Colors.white12,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: isBeingSelected ? Colors.orangeAccent : Colors.white70, size: 26),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12)),
                ]),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernLoadingOverlay() {
    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          color: Colors.black.withValues(alpha: 0.85),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 70, height: 70,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.orangeAccent),
                ),
              ),
              const SizedBox(height: 35),
              TweenAnimationBuilder(
                duration: const Duration(milliseconds: 500),
                tween: Tween<double>(begin: 0, end: 1),
                builder: (context, double value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(offset: Offset(0, 10 * (1 - value)), child: child),
                ),
                child: Column(children: [
                  Text(
                    "SETTING UP $selectedLang".toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white, fontSize: 14,
                      fontWeight: FontWeight.w900, letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    "Personalizing your experience...",
                    style: TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w300),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}