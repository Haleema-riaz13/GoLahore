import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/transitions.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class WelcomeScreen extends StatelessWidget {
  final String language;

  const WelcomeScreen({super.key, this.language = "English"});

  @override
  Widget build(BuildContext context) {
    // Default English Strings
    String welcomeText = "WELCOME";
    String subtitleText = "Smart travel, made for Lahore";
    String loginBtn = "LOGIN";
    String signupBtn = "Create an account";

    // Debugging line
    print("WelcomeScreen Language Received: '$language'");

    // Logic for Localization (Robust check)
    final String langNormalized = language.trim().toLowerCase();

    if (langNormalized == "urdu") {
      welcomeText = "خوش آمدید";
      subtitleText = "لاہور کے لیے بہترین سمارٹ سفر";
      loginBtn = "لاگ ان";
      signupBtn = "نیا اکاؤنٹ بنائیں";
    }
    else if (langNormalized == "roman urdu") {
      welcomeText = "KHUSH AMDEED";
      subtitleText = "Smart safar, sirf Lahore ke liye";
      loginBtn = "LOGIN KAREIN";
      signupBtn = "Naya account banayein";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Immersive Background with Fade
          Positioned.fill(
            child: ShaderMask(
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.4),
                  Colors.black
                ],
              ).createShader(rect),
              blendMode: BlendMode.darken,
              child: Image.asset(
                'assets/train.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, _, __) => Container(color: Colors.black),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Navigation
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 24),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Spacer(flex: 3),

                        // Main Heading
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

                        // Subtitle
                        Text(
                          subtitleText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 16,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 1.2,
                            height: 1.4, // Line height for better readability
                          ),
                        ),

                        const Spacer(flex: 4),

                        // --- PRIMARY BUTTON (LOGIN) ---
                        _buildHeavyButton(
                          text: loginBtn,
                          onPressed: () => Navigator.of(context).push(
                            createSmoothRoute(LoginScreen(language: language)),
                          ),
                          isPrimary: true,
                        ),

                        const SizedBox(height: 20),

                        // --- SECONDARY BUTTON (SIGNUP) ---
                        _buildHeavyButton(
                          text: signupBtn,
                          onPressed: () => Navigator.of(context).push(
                            createSmoothRoute(SignUpScreen(language: language)),
                          ),
                          isPrimary: false,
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

  // Heavy Button Logic (Code As It Is)
  Widget _buildHeavyButton({required String text, required VoidCallback onPressed, required bool isPrimary}) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: isPrimary
            ? [BoxShadow(color: const Color(0xFFE28A2B).withValues(alpha: 0.3), blurRadius: 15, offset: const Offset(0, 8))]
            : [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: isPrimary ? 0 : 10, sigmaY: isPrimary ? 0 : 10),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: isPrimary ? const Color(0xFFE28A2B) : Colors.white.withValues(alpha: 0.08),
              foregroundColor: isPrimary ? Colors.black : Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: isPrimary ? BorderSide.none : const BorderSide(color: Colors.white24)
              ),
            ),
            child: Text(
                text,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: isPrimary ? FontWeight.w900 : FontWeight.w500,
                    letterSpacing: 1.5
                )
            ),
          ),
        ),
      ),
    );
  }
}