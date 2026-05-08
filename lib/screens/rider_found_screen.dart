import 'package:flutter/material.dart';

class RiderFoundScreen extends StatelessWidget {
  final String vehicleType;
  final String language;

  const RiderFoundScreen({super.key, required this.vehicleType, required this.language});

  // --- Translation Helper Method ---
  String _t(String ur, String ro, String en) {
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    // Localization Strings
    String statusMsg = _t("آپ کا ڈرائیور راستے میں ہے", "Aapka driver raste mein hai", "Your driver is on the way");
    String ridesCount = _t("سفر", "safar", "rides");
    String cancelTrip = _t("سفر منسوخ کریں", "Safar cancel karein", "Cancel Trip");
    String msgLabel = _t("پیغام", "Message", "Message");
    String callLabel = _t("کال کریں", "Call karein", "Call");

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Stack(
        children: [
          // 1. Background Map Layer
          Positioned.fill(
            child: Opacity(
              opacity: 0.4, // Slightly lower for better contrast
              child: Image.asset(
                'assets/map.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[900]),
              ),
            ),
          ),

          // 2. Bottom Rider Info Panel
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E).withValues(alpha: 0.98),
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(35), topRight: Radius.circular(35)),
                boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 20, spreadRadius: 5)],
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Status Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        statusMsg,
                        style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      const Text("3 min", style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900, fontSize: 18)),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 30),

                  // Rider Profile Section
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.white12,
                        child: Icon(Icons.person_rounded, color: Colors.white, size: 40),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Arslan Ahmed", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 18),
                                const SizedBox(width: 4),
                                Text("4.8 (450 $ridesCount)", style: const TextStyle(color: Colors.white38, fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0xFFFFD700), borderRadius: BorderRadius.circular(10)),
                            child: const Text("LEC-4592", style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 14)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            vehicleType == "Car" ? "White Corolla" : (vehicleType == "Bike" ? "Honda CD-70" : "Auto Rickshaw"),
                            style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),

                  // Action Buttons
                  Row(
                    children: [
                      _actionBtn(Icons.chat_bubble_rounded, msgLabel, Colors.white10, Colors.white),
                      const SizedBox(width: 15),
                      _actionBtn(Icons.call_rounded, callLabel, const Color(0xFF2ECC71), Colors.white),
                    ],
                  ),
                  const SizedBox(height: 15),

                  // Secondary Action
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                        cancelTrip,
                        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, letterSpacing: 0.5)
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(IconData icon, String label, Color bg, Color iconCol) {
    return Expanded(
      child: Container(
        height: 55,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          boxShadow: bg != Colors.white10 ? [BoxShadow(color: bg.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))] : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconCol, size: 20),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: iconCol, fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}