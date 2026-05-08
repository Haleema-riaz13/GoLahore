import 'dart:ui';
import 'package:flutter/material.dart';
import 'driver_signup_screen.dart';

// =========================================================
// SCREEN 1: CHOOSE VEHICLE SCREEN
// Flow: ChooseVehicle → DriverSignupScreen (Auth first)
// =========================================================
class ChooseVehicleScreen extends StatefulWidget {
  final String language;
  const ChooseVehicleScreen({super.key, required this.language});

  @override
  State<ChooseVehicleScreen> createState() => _ChooseVehicleScreenState();
}

class _ChooseVehicleScreenState extends State<ChooseVehicleScreen> {
  bool isNavigating = false;
  String? _selectedVehicle;

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title': 'گاڑی منتخب کریں',
        'subtitle': 'آمدنی شروع کرنے کے لیے اپنی گاڑی چنیں',
        'closeBtn': 'بند کریں',
        'loading': 'تیاری ہو رہی ہے...',
        'carSub': 'پریمیم آرام',
        'bikeSub': 'تیز ترسیل',
        'rickshawSub': 'شہر کا ماہر',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title': 'GARI SELECT KAREIN',
        'subtitle': 'Kamai shuru karne ke liye apni ride chunein',
        'closeBtn': 'BAND KAREIN',
        'loading': 'Tayyari ho rahi hai...',
        'carSub': 'Premium Comfort',
        'bikeSub': 'Swift Delivery',
        'rickshawSub': 'City Specialist',
      };
    }
    return {
      'title': 'CHOOSE YOUR RIDE',
      'subtitle': 'Select your vehicle to start earning',
      'closeBtn': 'CLOSE',
      'loading': 'Setting up...',
      'carSub': 'Premium Comfort',
      'bikeSub': 'Swift Delivery',
      'rickshawSub': 'City Specialist',
    };
  }

  Future<void> _navigateToSignup(String vehicleType) async {
    if (isNavigating) return;
    setState(() {
      isNavigating = true;
      _selectedVehicle = vehicleType;
    });

    // Smooth transition delay
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    setState(() => isNavigating = false);

    // ✅ CORRECT FLOW: Vehicle select → Signup (Firebase Auth banaye ga pehle)
    // Signup screen ko vehicleType pass karo taake registration mein use ho sake
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            DriverSignupScreen(
              language: widget.language,
              vehicleType: vehicleType,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Image
          Positioned.fill(
            child: Opacity(
              opacity: 0.25,
              child: Image.asset(
                'assets/mosque.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0D0D0D)),
              ),
            ),
          ),
          // Gradient overlay
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.1),
                    Colors.black.withOpacity(0.95),
                  ],
                  stops: const [0.3, 1.0],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          _t['closeBtn']!,
                          style: const TextStyle(
                            color: Color(0xFFE28A2B),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 20),

                        // GoLahore Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE28A2B).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE28A2B).withOpacity(0.4)),
                          ),
                          child: const Text(
                            'GO LAHORE DRIVER',
                            style: TextStyle(
                              color: Color(0xFFE28A2B),
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text(
                          _t['title']!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _t['subtitle']!,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 15,
                            fontWeight: FontWeight.w300,
                          ),
                        ),

                        const SizedBox(height: 40),

                        _buildVehicleCard(
                          vehicleType: 'Car',
                          label: 'Car',
                          sub: _t['carSub']!,
                          icon: Icons.directions_car_filled_rounded,
                          accentColor: const Color(0xFF4A90E2),
                          earningText: 'Up to Rs. 2,500/day',
                        ),
                        _buildVehicleCard(
                          vehicleType: 'Motorcycle',
                          label: 'Motorcycle',
                          sub: _t['bikeSub']!,
                          icon: Icons.motorcycle_rounded,
                          accentColor: const Color(0xFFE28A2B),
                          earningText: 'Up to Rs. 1,800/day',
                        ),
                        _buildVehicleCard(
                          vehicleType: 'Rickshaw',
                          label: 'Rickshaw',
                          sub: _t['rickshawSub']!,
                          icon: Icons.electric_rickshaw_rounded,
                          accentColor: const Color(0xFF27AE60),
                          earningText: 'Up to Rs. 1,500/day',
                        ),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Loading overlay
          if (isNavigating) _buildLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildVehicleCard({
    required String vehicleType,
    required String label,
    required String sub,
    required IconData icon,
    required Color accentColor,
    required String earningText,
  }) {
    final bool isSelected = _selectedVehicle == vehicleType;

    return GestureDetector(
      onTap: () => _navigateToSignup(vehicleType),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? accentColor : Colors.white.withOpacity(0.08),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected ? accentColor.withOpacity(0.2) : Colors.black.withOpacity(0.3),
              blurRadius: isSelected ? 25 : 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.all(20),
              color: isSelected ? accentColor.withOpacity(0.08) : Colors.white.withOpacity(0.04),
              child: Row(
                children: [
                  // Icon Container
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: accentColor.withOpacity(0.2)),
                    ),
                    child: Icon(icon, color: accentColor, size: 32),
                  ),
                  const SizedBox(width: 18),

                  // Text Content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          sub,
                          style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            earningText,
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: accentColor.withOpacity(0.8),
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          color: Colors.black.withOpacity(0.75),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFFE28A2B),
                        strokeWidth: 3,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _t['loading']!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}