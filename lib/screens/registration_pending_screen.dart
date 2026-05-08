import 'dart:ui';
import 'package:flutter/material.dart';
import 'driver_dashboard.dart';

class RegistrationPendingScreen extends StatelessWidget {
  final String language;
  const RegistrationPendingScreen({super.key, required this.language});

  @override
  Widget build(BuildContext context) {
    // Localization logic
    String title = "Application Received!";
    String subtitle = "Your documents are under review. Our team is verifying your details for the GoLahore fleet.";
    String progressText = "Verification in progress (24-48h)";
    String homeBtn = "BACK TO HOME";
    String developerHint = "(Long press icon to preview dashboard)";

    if (language == "Urdu") {
      title = "درخواست موصول ہو گئی!";
      subtitle = "آپ کی فراہم کردہ معلومات کی جانچ پڑتال کی جا رہی ہے۔ تصدیق مکمل ہونے پر آپ کو مطلع کر دیا جائے گا۔";
      progressText = "تصدیق کا عمل جاری ہے (24-48 گھنٹے)";
      homeBtn = "ہوم اسکرین پر واپس جائیں";
      developerHint = "(ڈیش بورڈ دیکھنے کے لیے آئیکن کو دبا کر رکھیں)";
    } else if (language == "Roman Urdu") {
      title = "Arzi Mil Gayi Hai!";
      subtitle = "Aap ki info check ho rahi hai. Tasdeeq hote hi aapko bata diya jayega.";
      progressText = "Tasdeeq jaari hai (24-48 ghante)";
      homeBtn = "HOME PAR JAYEIN";
      developerHint = "(Dashboard dekhne ke liye icon dabaye rakhein)";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Subtle Background Depth
          Positioned.fill(
            child: Opacity(
              opacity: 0.15,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.4), Colors.black],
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
                  // --- Modern Pulsing Icon Section ---
                  GestureDetector(
                    onLongPress: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => DriverDashboard(language: language)),
                      );
                    },
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer Glowing Ring
                        _buildAnimatedRipple(200, Colors.orangeAccent.withValues(alpha: 0.1)),
                        _buildAnimatedRipple(160, Colors.orangeAccent.withValues(alpha: 0.2)),

                        Container(
                          height: 120, width: 120,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A1A),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.3), width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orangeAccent.withValues(alpha: 0.15),
                                blurRadius: 30,
                                spreadRadius: 5,
                              )
                            ],
                          ),
                          child: const Icon(Icons.verified_user_rounded, size: 55, color: Colors.orangeAccent),
                        ),

                        // Circular Loader spinning around the ring
                        const SizedBox(
                          height: 140, width: 140,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.orangeAccent),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 50),

                  // --- Content Section ---
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 15,
                      fontWeight: FontWeight.w300,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 50),

                  // --- Glassmorphic Status Card ---
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.timer_sharp, color: Colors.orangeAccent, size: 28),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Text(
                                progressText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 60),

                  // --- Heavy Back to Home Button ---
                  SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.05),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: Colors.white12),
                        ),
                      ),
                      onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                      child: Text(
                        homeBtn,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),
                  Text(
                    developerHint,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.2), fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper for glowing ripple effect
  Widget _buildAnimatedRipple(double size, Color color) {
    return Container(
      height: size, width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}