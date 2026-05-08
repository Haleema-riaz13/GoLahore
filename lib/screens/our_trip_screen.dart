import 'package:flutter/material.dart';
import 'trip_completion_screen.dart';

class OurTripScreen extends StatelessWidget {
  final String modeTitle;
  final String icons;
  final String price;
  final String time;
  final String language;

  const OurTripScreen({
    super.key,
    required this.modeTitle,
    required this.icons,
    required this.price,
    required this.time,
    this.language = "English",
  });

  // Helper method for localized string selection
  String _t(String ur, String ro, String en) {
    final String lang = language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // --- Map Background Layer ---
          Positioned.fill(
            child: Stack(
              children: [
                Image.asset(
                  'assets/map.jpg',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[300]),
                ),
                // Draws the visual representation of the journey segments
                _buildDynamicColoredPaths(),
              ],
            ),
          ),

          // --- Cancel Trip Button ---
          Positioned(
            top: 50,
            right: 20,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.7),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              child: Text(
                  _t("سفر ختم کریں", "Trip Khatam Karein", "Cancel Trip"),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)
              ),
            ),
          ),

          // --- Side Safety/Alert Widgets ---
          Positioned(
              left: 20,
              top: MediaQuery.of(context).size.height * 0.3,
              child: _buildSideAlerts()
          ),

          // --- Bottom Trip Information Panel ---
          Positioned(
              bottom: 30,
              left: 15,
              right: 15,
              child: _buildBottomTripPanel(context)
          ),
        ],
      ),
    );
  }

  /// Logic to render different path segments based on the transport icons string
  Widget _buildDynamicColoredPaths() {
    String raw = icons.toLowerCase();

    bool isBike = icons.contains("🏍️") || raw.contains("bike");
    bool isCar = icons.contains("🚗") || raw.contains("car");
    bool hasWalk = icons.contains("🚶") || raw.contains("walk");
    bool hasPublic = icons.contains("🚆") || icons.contains("🚌") || icons.contains("🚇") || raw.contains("metro") || raw.contains("bus");
    bool hasRickshaw = icons.contains("🛺") || raw.contains("rickshaw");

    final Color lineCol = (isBike || isCar) ? Colors.blueAccent : Colors.red;

    return Stack(
      children: [
        // Pickup Point
        Positioned(top: 100, left: 30, child: const Icon(Icons.location_on, color: Colors.red, size: 50)),
        Positioned(top: 140, left: 50, child: _buildCornerPin()),

        // Walking Leg
        if (hasWalk) ...[
          Positioned(top: 150, left: 52, child: Container(width: 6, height: 100, color: Colors.yellowAccent)),
          Positioned(top: 245, left: 50, child: _buildCornerPin()),
          Positioned(top: 180, left: 45, child: const Text("🚶", style: TextStyle(fontSize: 22))),
        ],

        // Main Transit Leg
        Positioned(top: 250, left: 52, child: Container(width: 200, height: 6, color: lineCol)),
        Positioned(top: 247, left: 242, child: _buildCornerPin()),
        Positioned(top: 250, left: 246, child: Container(width: 6, height: 300, color: lineCol)),
        Positioned(top: 546, left: 242, child: _buildCornerPin()),

        if (hasPublic) Positioned(top: 400, left: 235, child: Text(icons.contains("🚆") ? "🚆" : "🚌", style: const TextStyle(fontSize: 26))),
        if (isBike) Positioned(top: 235, left: 140, child: const Text("🏍️", style: TextStyle(fontSize: 28))),
        if (hasRickshaw) Positioned(top: 235, left: 140, child: const Text("🛺", style: TextStyle(fontSize: 28))),

        // Final/Last Mile Leg
        Positioned(top: 550, left: 246, child: Container(width: 100, height: 6, color: Colors.greenAccent)),
        Positioned(top: 547, left: 342, child: _buildCornerPin()),

        if (icons.contains("+")) ...[
          Positioned(top: 540, left: 300, child: Text(icons.split("+").last.trim(), style: const TextStyle(fontSize: 26))),
        ],

        // Destination Marker
        Positioned(top: 535, left: 340, child: const Icon(Icons.location_on, color: Colors.black, size: 40)),
      ],
    );
  }

  Widget _buildCornerPin() => Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle));

  Widget _buildSideAlerts() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
      decoration: BoxDecoration(
          color: Colors.grey[800]!.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: Colors.white12)
      ),
      child: const Column(children: [
        Icon(Icons.location_on, color: Colors.red, size: 30),
        SizedBox(height: 25),
        Icon(Icons.warning_amber_rounded, color: Colors.yellow, size: 30),
        SizedBox(height: 25),
        Icon(Icons.local_fire_department_rounded, color: Colors.orange, size: 30),
      ]),
    );
  }

  Widget _buildBottomTripPanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: const Color(0xFF2C2C2C).withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(35),
          border: Border.all(color: Colors.white10, width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, -5))]
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Localized Trip Mode Tag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
            child: Text(
                modeTitle,
                style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(
                      icons,
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)
                  )
              ),
              Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(price, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                    Text(
                        time,
                        style: TextStyle(color: Colors.greenAccent[400], fontSize: 16, fontWeight: FontWeight.bold)
                    ),
                  ]
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Complete Trip CTA
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.greenAccent[700],
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => TripCompletionScreen(
                          price: price,
                          time: time,
                          language: language,
                        )
                    )
                );
              },
              child: Text(
                  _t("سفر مکمل", "Trip Mukammal", "TRIP COMPLETE"),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1)
              ),
            ),
          ),
        ],
      ),
    );
  }
}