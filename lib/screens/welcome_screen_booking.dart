import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/transitions.dart';
import 'login_screen_booking.dart';
import 'signup_screen_booking.dart';

class WelcomeScreenBooking extends StatelessWidget {
  final String language;

  const WelcomeScreenBooking({super.key, required this.language});

  @override
  Widget build(BuildContext context) {
    // --- Localization Logic ---
    String welcomeText = "WELCOME";
    String subtitleText = "Premium travel,\ntailored for you";
    String loginBtn = "LOGIN";
    String signupBtn = "Create an account";

    if (language == "Urdu") {
      welcomeText = "خوش آمدید";
      subtitleText = "لاہور کے لیے بہترین\nپرائیویٹ سفر";
      loginBtn = "لاگ ان";
      signupBtn = "نیا اکاؤنٹ بنائیں";
    }
    else if (language == "Roman Urdu") {
      welcomeText = "KHUSH AMDEED";
      subtitleText = "Lahore ke liye behtareen\nprivate safar";
      loginBtn = "LOGIN KAREIN";
      signupBtn = "Naya account banayein";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Immersive Background with Zoom feel
          Positioned.fill(
            child: ShaderMask(
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 0.2), Colors.black],
              ).createShader(rect),
              blendMode: BlendMode.darken,
              child: Image.asset(
                'assets/train.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(color: Colors.black),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Back Button
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: _circleActionBtn(Icons.arrow_back_ios_new_rounded, () => Navigator.pop(context)),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center, // Center alignment for better look
                      children: [
                        const Spacer(flex: 2),

                        // Main Premium Heading
                        Text(
                          welcomeText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4,
                          ),
                        ),

                        const SizedBox(height: 10),

                        // Subtitle with Modern Spacing
                        Text(
                          subtitleText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 16,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 1.2,
                            height: 1.4,
                          ),
                        ),

                        const Spacer(flex: 3),

                        // --- HEAVY PRIMARY BUTTON (LOGIN) ---
                        _buildHeavyButton(
                          text: loginBtn,
                          isPrimary: true,
                          onPressed: () {
                            Navigator.of(context).push(createSmoothRoute(LoginScreenBooking(language: language)));
                          },
                        ),

                        const SizedBox(height: 20),

                        // --- GLASSMORPHIC SECONDARY BUTTON (SIGNUP) ---
                        _buildHeavyButton(
                          text: signupBtn,
                          isPrimary: false,
                          onPressed: () {
                            Navigator.of(context).push(createSmoothRoute(SignupScreenBooking(language: language)));
                          },
                        ),

                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Modern Heavy Button Logic (As It Is)
  Widget _buildHeavyButton({required String text, required bool isPrimary, required VoidCallback onPressed}) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: isPrimary ? [
          BoxShadow(
            color: const Color(0xFFE67E22).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ] : [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: isPrimary ? 0 : 10, sigmaY: isPrimary ? 0 : 10),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: isPrimary ? const Color(0xFFE67E22) : Colors.white.withValues(alpha: 0.08),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: isPrimary ? BorderSide.none : const BorderSide(color: Colors.white24),
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isPrimary ? FontWeight.w900 : FontWeight.w500,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleActionBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white12),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}