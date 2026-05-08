import 'package:flutter/material.dart';
import 'help_support_screen.dart';

class SafetyModeScreen extends StatelessWidget {
  final String language; // Holds the current language state passed from previous screens

  const SafetyModeScreen({super.key, this.language = "English"});

  // --- Translation Helper ---
  String _t(String ur, String ro, String en) {
    // Robust check for language strings
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    // Dynamic Strings for UI
    String appBarTitle = _t("حفاظتی موڈ", "Safety Mode", "Safety Mode");
    String sosSent = _t("ہنگامی SOS سگنل بھیج دیا گیا!", "Emergency SOS Signal bhej diya gaya!", "Emergency SOS Signal Sent!");
    String emergencyQ = _t("کیا آپ کسی مشکل میں ہیں؟", "Kya aap kisi mushkil mein hain?", "Are you in an emergency?");
    String sosDesc = _t(
        "بٹن دبانے سے آپ کے ہنگامی رابطوں اور حکام کو آپ کی لائیو لوکیشن بھیج دی جائے گی۔",
        "SOS button dabanay se live location authorities aur contacts ko bhej di jaye gi.",
        "Pressing the SOS button will notify your emergency contacts and local authorities with your live location."
    );

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          appBarTitle,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Stack(
        children: [
          // Background Layer: Subdued branding
          Positioned.fill(
            child: Opacity(
              opacity: 0.1,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Interactive SOS Button
                GestureDetector(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(sosSent, style: const TextStyle(fontWeight: FontWeight.bold)),
                        backgroundColor: Colors.redAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3), width: 2),
                    ),
                    child: Center(
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.red, blurRadius: 30, spreadRadius: 10)
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            "SOS",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 50),

                Text(
                  emergencyQ,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 15),
                Text(
                  sosDesc,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 60),

                // Secondary Safety Actions
                _buildSafetyAction(
                  icon: Icons.share_location_rounded,
                  label: _t("لائیو لوکیشن شیئر کریں", "Live Location Share karein", "Share Live Location"),
                  color: Colors.blueAccent,
                  onTap: () {},
                ),
                const SizedBox(height: 15),
                _buildSafetyAction(
                  icon: Icons.contact_emergency_rounded,
                  label: _t("ہنگامی رابطے", "Emergency Contacts", "Emergency Contacts"),
                  color: Colors.greenAccent,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HelpSupportScreen(language: language),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 15),
                _buildSafetyAction(
                  icon: Icons.local_police_rounded,
                  label: _t("قریبی پولیس اسٹیشن کال کریں", "Police ko call karein", "Call Nearest Police Station"),
                  color: Colors.orangeAccent,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Helper widget for safety action tiles
  Widget _buildSafetyAction({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 15),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 14),
          ],
        ),
      ),
    );
  }
}