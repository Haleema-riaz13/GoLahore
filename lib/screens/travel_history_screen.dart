import 'package:flutter/material.dart';

class TravelHistoryScreen extends StatelessWidget {
  final String language; // Stores the current application language state

  const TravelHistoryScreen({super.key, this.language = "English"});

  // --- Translation Helper Method ---
  String _t(String ur, String ro, String en) {
    // Robust check for language strings
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    // Sample Data: List representing the user's transit history in Lahore
    final List<Map<String, String>> history = [
      {"route": "Arfa Tower → Liberty", "date": "Feb 14, 2026", "fare": "Rs. 40", "mode": _t("میٹرو بس", "Metro Bus", "Metro Bus")},
      {"route": "Anarkali → Raiwind", "date": "Feb 12, 2026", "fare": "Rs. 120", "mode": _t("سپیڈو بس", "Speedo Bus", "Speedo Bus")},
      {"route": "Gulberg → Mall Road", "date": "Feb 10, 2026", "fare": "Rs. 80", "mode": _t("اورنج لائن", "Orange Line", "Orange Line")},
      {"route": "DHA Ph 5 → Model Town", "date": "Feb 05, 2026", "fare": "Rs. 250", "mode": _t("پرائیویٹ ٹیکسی", "Private Taxi", "Private Taxi")},
    ];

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
          _t("سفر کی تاریخ", "Safar ki History", "Travel History"),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Stack(
        children: [
          // Background Layer: Subdued branding consistency
          Positioned.fill(
            child: Opacity(
              opacity: 0.15,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 15),
                // Section Subheader: Localized explanation
                Text(
                  _t("حالیہ مکمل شدہ سفر", "Haliyah mukammal safar", "Recent Completed Journeys"),
                  style: const TextStyle(color: Colors.white60, fontSize: 13, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 20),

                // Main History List
                Expanded(
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      return _buildHistoryTile(
                        history[index]['route']!,
                        history[index]['date']!,
                        history[index]['fare']!,
                        history[index]['mode']!,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Helper widget to build individual travel history cards
  Widget _buildHistoryTile(String route, String date, String fare, String mode) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20), // Slightly more rounded for modern look
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          // Leading: Visual icon based on transport mode
          CircleAvatar(
            backgroundColor: Colors.blueAccent.withValues(alpha: 0.1),
            child: Icon(
              (mode.contains("Metro") || mode.contains("Bus") || mode.contains("بس"))
                  ? Icons.directions_bus_filled_rounded
                  : Icons.train_rounded,
              color: Colors.blueAccent,
              size: 22,
            ),
          ),
          const SizedBox(width: 15),

          // Center: Route details and meta-data
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "$date | $mode",
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),

          // Trailing: Fare display
          Text(
            fare,
            style: const TextStyle(
              color: Colors.greenAccent,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}