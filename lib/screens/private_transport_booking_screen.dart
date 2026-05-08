import 'dart:ui';
import 'package:flutter/material.dart';

class PrivateTransportBookingScreen extends StatefulWidget {
  final String language;
  const PrivateTransportBookingScreen({super.key, this.language = "English"});

  @override
  State<PrivateTransportBookingScreen> createState() => _PrivateTransportBookingScreenState();
}

class _PrivateTransportBookingScreenState extends State<PrivateTransportBookingScreen> {
  String selectedVehicle = "Car";
  bool isSearching = false;
  bool hasSearched = false;

  String selectedPaymentMethod = "Cash";
  final TextEditingController _promoController = TextEditingController();
  final TextEditingController _sourceController = TextEditingController(text: "My Current Location");
  final TextEditingController _destController = TextEditingController();

  bool get _showRides => hasSearched && !isSearching && _destController.text.isNotEmpty;

  // --- LANGUAGE STRINGS LOGIC ---
  String get _pickupHint => widget.language == "Urdu" ? "کہاں سے؟" : (widget.language == "Roman Urdu" ? "Kahan se?" : "Pickup Location");
  String get _destHint => widget.language == "Urdu" ? "کہاں جانا ہے؟" : (widget.language == "Roman Urdu" ? "Kahan jana hai?" : "Where to?");
  String get _ridesTitle => widget.language == "Urdu" ? "دستیاب سواریاں" : (widget.language == "Roman Urdu" ? "SAWARI CHUNEIN" : "RECOMMENDED RIDES");
  String get _bookBtnText => widget.language == "Urdu" ? "ابھی بک کریں" : (widget.language == "Roman Urdu" ? "ABHI BOOK KAREIN" : "CONFIRM BOOKING");

  void _executeSearch() async {
    if (_destController.text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      isSearching = true;
      hasSearched = false;
    });
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() {
      isSearching = false;
      hasSearched = true;
    });
  }

  void _showPromoDialog() {
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25), side: const BorderSide(color: Colors.white12)),
          title: Text(
            widget.language == "Urdu" ? "پروومو کوڈ درج کریں" : (widget.language == "Roman Urdu" ? "Promo code likhein" : "Enter Promo Code"),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: _promoController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "GO-LAHORE-50",
              hintStyle: const TextStyle(color: Colors.white24),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.language == "Urdu" ? "کینسل" : "Cancel", style: const TextStyle(color: Colors.white54))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
              onPressed: () { Navigator.pop(context); },
              child: Text(widget.language == "Urdu" ? "اپلائی" : "Apply", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentSelection() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 15),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
          const SizedBox(height: 20),
          _paymentTile("Cash", Icons.payments_outlined, Colors.greenAccent),
          _paymentTile("JazzCash", Icons.wallet, const Color(0xFFD42027)),
          _paymentTile("EasyPaisa", Icons.phonelink_ring, const Color(0xFF1CB14B)),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _paymentTile(String method, IconData icon, Color color) {
    bool isSel = selectedPaymentMethod == method;
    return ListTile(
      leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(icon, color: color, size: 20)),
      title: Text(method, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      trailing: isSel ? const Icon(Icons.check_circle, color: Color(0xFFFFD700)) : const Icon(Icons.circle_outlined, color: Colors.white10),
      onTap: () { setState(() => selectedPaymentMethod = method); Navigator.pop(context); },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.4,
              child: Image.asset('assets/map.jpg', fit: BoxFit.cover, errorBuilder: (c,e,s) => Container(color: const Color(0xFF0F0F0F))),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      _circleBtn(Icons.arrow_back_ios_new, () => Navigator.pop(context)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          border: Border.all(color: Colors.white12),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Column(
                          children: [
                            _buildSearchField(_sourceController, _pickupHint, Icons.circle_outlined, Colors.greenAccent),
                            const Padding(padding: EdgeInsets.only(left: 35), child: Divider(color: Colors.white10, height: 25)),
                            Row(
                              children: [
                                Expanded(child: _buildSearchField(_destController, _destHint, Icons.location_on_rounded, Colors.redAccent)),
                                GestureDetector(
                                  onTap: _executeSearch,
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: const Color(0xFFFFD700), borderRadius: BorderRadius.circular(15)),
                                    child: const Icon(Icons.search_rounded, color: Colors.black, size: 22),
                                  ),
                                ),
                              ],
                            ),
                            if (isSearching)
                              const Padding(padding: EdgeInsets.only(top: 20), child: LinearProgressIndicator(color: Color(0xFFFFD700), backgroundColor: Colors.white10, minHeight: 2)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_showRides)
            DraggableScrollableSheet(
              initialChildSize: 0.48, minChildSize: 0.4, maxChildSize: 0.9,
              builder: (context, scrollController) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 15),
                  decoration: BoxDecoration(
                    color: const Color(0xFF121212),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 40)],
                    border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      Center(child: Container(width: 45, height: 4, decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(10)))),
                      const SizedBox(height: 25),
                      Text(_ridesTitle, style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      const SizedBox(height: 20),
                      _buildVehicleOption("Bike", widget.language == "Urdu" ? "بائیک (تیز رفتار)" : (widget.language == "Roman Urdu" ? "Bike (Tez)" : "Bike • Fast Move"), "Rs. 180", Icons.motorcycle_rounded),
                      _buildVehicleOption("Rickshaw", widget.language == "Urdu" ? "رکشہ (مناسب)" : (widget.language == "Roman Urdu" ? "Rickshaw (Sasta)" : "Rickshaw • Eco Save"), "Rs. 320", Icons.electric_rickshaw_rounded),
                      _buildVehicleOption("Car", widget.language == "Urdu" ? "کار (آرام دہ)" : (widget.language == "Roman Urdu" ? "Car (Aaramdah)" : "Car • Premium AC"), "Rs. 550", Icons.directions_car_filled_rounded),
                      const Divider(color: Colors.white10, height: 40),

                      Row(
                        children: [
                          _bottomActionChip(selectedPaymentMethod, Icons.payments_rounded, _showPaymentSelection),
                          const Spacer(),
                          _bottomActionChip(widget.language == "Urdu" ? "پروومو" : (widget.language == "Roman Urdu" ? "PROMO" : "PROMO"), Icons.local_offer_rounded, _showPromoDialog),
                        ],
                      ),
                      const SizedBox(height: 25),
                      SizedBox(
                        width: double.infinity, height: 65,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                          onPressed: () => _searchingRiderSheet(),
                          child: Text(_bookBtnText, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1)),
                        ),
                      ),
                      const SizedBox(height: 30),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _circleBtn(IconData i, VoidCallback t) => GestureDetector(onTap: t, child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.black, shape: BoxShape.circle, border: Border.all(color: Colors.white12)), child: Icon(i, color: Colors.white, size: 18)));

  Widget _bottomActionChip(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
        child: Row(children: [Icon(icon, color: const Color(0xFFFFD700), size: 16), const SizedBox(width: 8), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold))]),
      ),
    );
  }

  Widget _buildSearchField(TextEditingController controller, String hint, IconData icon, Color iconColor) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 15),
        Expanded(child: TextField(controller: controller, onSubmitted: (_) => _executeSearch(), style: const TextStyle(color: Colors.white, fontSize: 14), decoration: InputDecoration(hintText: hint, hintStyle: const TextStyle(color: Colors.white24, fontSize: 14), border: InputBorder.none))),
      ],
    );
  }

  Widget _buildVehicleOption(String key, String title, String price, IconData icon) {
    bool isSelected = selectedVehicle == key;
    String timing = widget.language == "Urdu" ? "3 منٹ دوری" : (widget.language == "Roman Urdu" ? "3 min door" : "Arriving in 3m");
    return GestureDetector(
      onTap: () => setState(() => selectedVehicle = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFD700).withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.05), width: 1.5),
        ),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: isSelected ? const Color(0xFFFFD700) : Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: isSelected ? Colors.black : Colors.white54, size: 24)),
            const SizedBox(width: 15),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)), Text(timing, style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 11))])),
            Text(price, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
      ),
    );
  }

  void _searchingRiderSheet() {
    showModalBottomSheet(
      context: context, backgroundColor: const Color(0xFF121212), isDismissible: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(40))),
      builder: (context) {
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            Navigator.pop(context);
            Navigator.push(context, MaterialPageRoute(builder: (context) => RiderFoundScreen(vehicleType: selectedVehicle, language: widget.language)));
          }
        });
        return Container(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 20),
              const CircularProgressIndicator(color: Color(0xFFFFD700), strokeWidth: 5),
              const SizedBox(height: 30),
              Text(widget.language == "Urdu" ? "ڈرائیور کی تلاش جاری ہے..." : (widget.language == "Roman Urdu" ? "DRIVER DHOOND RAHE HAIN..." : "FINDING NEARBY DRIVER"), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const SizedBox(height: 40),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.language == "Urdu" ? "کینسل" : (widget.language == "Roman Urdu" ? "CANCEL" : "CANCEL REQUEST"), style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)))
            ],
          ),
        );
      },
    );
  }
}

// --- RIDER DETAILS SCREEN ---
class RiderFoundScreen extends StatelessWidget {
  final String vehicleType;
  final String language;
  const RiderFoundScreen({super.key, required this.vehicleType, required this.language});

  @override
  Widget build(BuildContext context) {
    bool isUrdu = language == "Urdu";
    bool isRoman = language == "Roman Urdu";

    String statusText = isUrdu ? "آپ کا ڈرائیور راستے میں ہے" : (isRoman ? "Driver aa raha hai" : "DRIVER ARRIVING");
    String ridesCount = isUrdu ? "(450 سفر)" : (isRoman ? "(450 safar)" : "(450 rides)");
    String msgLabel = isUrdu ? "پیغام" : (isRoman ? "MESSAGE" : "CHAT");
    String callLabel = isUrdu ? "کال کریں" : (isRoman ? "CALL" : "CALL");
    String cancelLabel = isUrdu ? "سفر منسوخ کریں" : (isRoman ? "CANCEL TRIP" : "CANCEL TRIP");

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(child: Opacity(opacity: 0.5, child: Image.asset('assets/map.jpg', fit: BoxFit.cover))),
          Positioned(top: 50, left: 20, child: _circleBtn(Icons.arrow_back_ios_new, context)),

          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: const Color(0xFF141414),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(45)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 30)],
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(statusText, style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                      Text(isUrdu ? "3 منٹ" : "3 MIN", style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 25),
                  Row(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          const CircleAvatar(radius: 35, backgroundColor: Colors.white10, child: Icon(Icons.person_rounded, color: Colors.white70, size: 45)),
                          Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Color(0xFFFFD700), shape: BoxShape.circle), child: const Icon(Icons.star, size: 12, color: Colors.black)),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Arslan Ahmed", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                            const SizedBox(height: 4),
                            Text("4.8 ★ $ridesCount", style: const TextStyle(color: Colors.white38, fontSize: 12)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFFFD700), borderRadius: BorderRadius.circular(10)), child: const Text("LEC-4592", style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 14))),
                          const SizedBox(height: 8),
                          Text(vehicleType == "Car" ? (isUrdu ? "سفید کرولا" : "White Corolla") : (vehicleType == "Bike" ? "Honda CD-70" : "Auto Rickshaw"), style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Row(
                    children: [
                      _modernActionBtn(Icons.message_rounded, msgLabel, Colors.white.withValues(alpha: 0.05), Colors.white),
                      const SizedBox(width: 15),
                      _modernActionBtn(Icons.call_rounded, callLabel, const Color(0xFF2ECC71), Colors.white),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(cancelLabel, style: const TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleBtn(IconData i, BuildContext context) => GestureDetector(onTap: () => Navigator.pop(context), child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.black, shape: BoxShape.circle, border: Border.all(color: Colors.white12)), child: Icon(i, color: Colors.white, size: 18)));

  Widget _modernActionBtn(IconData icon, String label, Color bg, Color iconCol) {
    return Expanded(child: Container(height: 60, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.05))), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: iconCol, size: 20), const SizedBox(width: 12), Text(label, style: TextStyle(color: iconCol, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1))])));
  }
}