import 'package:flutter/material.dart';

class HelpSupportScreen extends StatelessWidget {
  final String language; // Holds the current application language state (English, Urdu, or Roman Urdu)

  const HelpSupportScreen({super.key, this.language = "English"});

  // --- Translation Helper Method ---
  String _t(String ur, String ro, String en) {
    // Trim aur case normalize karna taake string matching mein masla na ho
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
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
          _t("مدد اور سپورٹ", "Help aur Support", "Help & Support"),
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

          // Content Layer: Emergency and Support List
          ListView(
            padding: const EdgeInsets.all(16.0),
            physics: const BouncingScrollPhysics(),
            children: [
              // Header for Public Emergency services
              Text(
                _t("لاہور ایمرجنسی ہیلپ لائنز", "Lahore Emergency Helplines", "Lahore Emergency Helplines"),
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.5),
              ),
              const SizedBox(height: 20),

              // Emergency Tiles
              _buildHelpTile(_t("پولیس ایمرجنسی", "Police Emergency", "Police Emergency"), "15", Icons.local_police, Colors.blue),
              _buildHelpTile(_t("ریسکیو / ایمبولینس", "Rescue / Ambulance", "Rescue / Ambulance"), "1122", Icons.medical_services, Colors.red),
              _buildHelpTile(_t("اورنج لائن میٹرو", "Orange Line Metro", "Orange Line Metro"), "042-111-222-627", Icons.train, Colors.orange),
              _buildHelpTile(_t("میٹرو بس ہیلپ لائن", "Metro Bus Helpline", "Metro Bus Helpline"), "042-111-222-627", Icons.directions_bus, Colors.green),
              _buildHelpTile(_t("لاہور ٹریفک پولیس", "Lahore Traffic Police", "Lahore Traffic Police"), "1915", Icons.traffic, Colors.blueAccent),
              _buildHelpTile(_t("ایدھی ایمبولینس", "Edhi Ambulance", "Edhi Ambulance"), "115", Icons.health_and_safety, Colors.redAccent),
              _buildHelpTile(_t("موٹروے پولیس", "Motorway Police", "Motorway Police"), "130", Icons.add_road, Colors.grey),
              _buildHelpTile(_t("واپڈا (بجلی)", "WAPDA (Bijli)", "WAPDA (Electricity)"), "118", Icons.electric_bolt, Colors.yellow),

              const SizedBox(height: 30),
              const Divider(color: Colors.white10),
              const SizedBox(height: 10),

              // Header for App-specific Support
              Text(
                _t("ایپ سپورٹ سے رابطہ کریں", "App Support se rabta karein", "Contact App Support"),
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 15),

              _buildHelpTile(_t("ہمیں ای میل کریں", "Humein Email karein", "Email Us"), "support@lahoretransit.com", Icons.email, Colors.teal),
              _buildHelpTile(_t("ایپ کی خرabi رپورٹ کریں", "App Masla report karein", "Report an App Bug"), _t("رائے جمع کروائیں", "Feedback dein", "Submit Feedback"), Icons.bug_report, Colors.purpleAccent),

              const SizedBox(height: 40),
            ],
          ),
        ],
      ),
    );
  }

  /// Helper widget to build standard support tiles
  Widget _buildHelpTile(String title, String subtitle, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 14),
        onTap: () {
          // Future: Add url_launcher logic here
        },
      ),
    );
  }
}