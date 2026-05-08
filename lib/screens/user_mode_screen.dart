import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/transitions.dart';
import 'choose_vehicle_screen.dart';
import 'welcome_screen_booking.dart';

class UserModeScreen extends StatefulWidget {
  final String language;
  const UserModeScreen({super.key, required this.language});

  @override
  State<UserModeScreen> createState() => _UserModeScreenState();
}

class _UserModeScreenState extends State<UserModeScreen> {
  String selectedMode = "";
  bool isLoading = false;

  // --- Auto-Action Logic ---
  void _handleModeSelection(String mode) async {
    setState(() {
      selectedMode = mode;
      isLoading = true;
    });

    // 1.8 seconds ka delay premium feel ke liye
    await Future.delayed(const Duration(milliseconds: 1800));

    if (!mounted) return;

    if (mode == "Passenger") {
      Navigator.push(context, createSmoothRoute(WelcomeScreenBooking(language: widget.language)));
    } else if (mode == "Driver") {
      Navigator.push(context, createSmoothRoute(ChooseVehicleScreen(language: widget.language)));
    }

    // Agar user wapis aaye toh loading khatam ho chuki ho
    setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    // Translations
    String title = "Choose Your Role";
    String subtitle = "How would you like to use GoLahore?";
    String passengerTitle = "Passenger";
    String passengerSub = "I want to find routes & travel";
    String driverTitle = "Driver";
    String driverSub = "I want to provide transport services";

    if (widget.language == "Urdu") {
      title = "اپنا کردار منتخب کریں";
      subtitle = "آپ گو لاہور کو کیسے استعمال کرنا چاہیں گے؟";
      passengerTitle = "مسافر";
      passengerSub = "میں راستے تلاش کر کے سفر کرنا چاہتا ہوں";
      driverTitle = "ڈرائیور";
      driverSub = "میں ٹرانسپورٹ کی خدمات فراہم کرنا چاہتا ہوں";
    } else if (widget.language == "Roman Urdu") {
      title = "ROLE CHUNEIN";
      subtitle = "Aap GoLahore kaise istemal karein ge?";
      passengerTitle = "Musafir";
      passengerSub = "Main raste talash kar ke safar karna chahta hoon";
      driverTitle = "Driver";
      driverSub = "Main transport ki sahulat dena chahta hoon";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Immersive Background
          Positioned.fill(
            child: Opacity(
              opacity: 0.12,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28.0),
              child: Column(
                children: [
                  const SizedBox(height: 60),

                  _buildHeaderIcon(),

                  const SizedBox(height: 35),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  Text(subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 15, fontWeight: FontWeight.w300)),

                  const SizedBox(height: 50),

                  // 2. Role Tiles (No Continue Button Needed)
                  _buildModernRoleTile(passengerTitle, passengerSub, Icons.directions_bus_filled_rounded, "Passenger"),
                  _buildModernRoleTile(driverTitle, driverSub, Icons.settings_remote_rounded, "Driver"),

                  const Spacer(),
                ],
              ),
            ),
          ),

          // 3. MODERN AUTO-LOADING OVERLAY
          if (isLoading) _buildModernLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildHeaderIcon() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.orangeAccent.withValues(alpha: 0.05),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.15), width: 1),
      ),
      child: const Icon(Icons.person_search_rounded, color: Colors.orangeAccent, size: 45),
    );
  }

  Widget _buildModernRoleTile(String title, String sub, IconData icon, String modeKey) {
    bool isBeingSelected = selectedMode == modeKey && isLoading;

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: InkWell(
        onTap: isLoading ? null : () => _handleModeSelection(modeKey),
        borderRadius: BorderRadius.circular(28),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isBeingSelected ? Colors.orangeAccent.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isBeingSelected ? Colors.orangeAccent : Colors.white.withValues(alpha: 0.08),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isBeingSelected ? Colors.orangeAccent : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: isBeingSelected ? Colors.black : Colors.white70, size: 30),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 19)),
                    const SizedBox(height: 4),
                    Text(sub,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white12, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernLoadingOverlay() {
    String loadingMsg = "Setting up your profile...";
    if (widget.language == "Urdu") {
      loadingMsg = "آپ کا پروفائل تیار ہو رہا ہے...";
    } else if (widget.language == "Roman Urdu") {
      loadingMsg = "Profile setup ho raha hai...";
    }

    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          color: Colors.black.withValues(alpha: 0.85),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 75, height: 75,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.orangeAccent),
                ),
              ),
              const SizedBox(height: 40),
              Text(
                "JOINING AS $selectedMode".toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                loadingMsg,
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