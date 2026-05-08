import 'package:flutter/material.dart';
import 'search_routes_screen.dart';

class TripCompletionScreen extends StatelessWidget {
  final String price;    // Displays the fare or savings amount calculated during the trip
  final String time;     // Displays the total time taken for the journey
  final String language; // Holds the current application language state (English, Urdu, or Roman Urdu)

  const TripCompletionScreen({
    super.key,
    required this.price,
    required this.time,
    this.language = "English",
  });

  // --- Translation Helper Method ---
  String _t(String ur, String ro, String en) {
    // Robust check for language strings (handling case sensitivity)
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    // Localization Strings
    String screenTitle = _t("سفر مکمل 🎉", "Safar Mukammal 🎉", "Trip Complete 🎉");
    String timeLabel = _t("صرف شدہ وقت", "Safar ka waqt", "Time taken");
    String savingsLabel = _t("بچت", "Bachat", "Fare saved");
    String badgeLabel = _t("بیج", "Badge", "AI Badge");
    String rateLabel = _t("رائے دیں ⭐⭐⭐⭐⭐", "Rate karein ⭐⭐⭐⭐⭐", "Rate trip ⭐⭐⭐⭐⭐");
    String doneBtn = _t("مکمل", "MUKAMMAL", "DONE");

    return Scaffold(
      body: Stack(
        children: [
          // Background Layer: Mosque themed branding
          Positioned.fill(
            child: Image.asset(
              'assets/mosque.jpg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(color: Colors.black),
            ),
          ),

          // Dark Overlay
          Positioned.fill(
            child: Container(color: Colors.black.withValues(alpha: 0.7)),
          ),

          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 60),
                // Screen Title
                Text(
                  screenTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 40),

                // Summary Card (Glassmorphism)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(35),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Column(
                      children: [
                        _buildSummaryRow(Icons.timer_rounded, timeLabel, time),
                        const SizedBox(height: 25),
                        _buildSummaryRow(Icons.account_balance_wallet_rounded, savingsLabel, price),
                        const SizedBox(height: 25),
                        _buildSummaryRow(Icons.emoji_events_rounded, badgeLabel, "100 pts"),
                        const SizedBox(height: 30),

                        // Feedback Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                                rateLabel,
                                style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)
                            ),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                  width: 60, height: 40,
                                  color: Colors.white10,
                                  child: Image.asset(
                                    'assets/map.jpg',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => const Icon(Icons.map, color: Colors.white24),
                                  )
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),

                // Final Confirmation Button
                Padding(
                  padding: const EdgeInsets.only(left: 40, right: 40, bottom: 50),
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: () {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (context) => SearchRoutesScreen(language: language)),
                              (route) => false,
                        );
                      },
                      child: Text(
                          doneBtn,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.5)
                      ),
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

  Widget _buildSummaryRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Colors.orangeAccent, size: 24),
        ),
        const SizedBox(width: 20),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w500)),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          ],
        ),
      ],
    );
  }
}