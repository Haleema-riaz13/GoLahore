import 'dart:async';
import 'dart:convert';


import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import '../services/ai_shield_service.dart';
import 'help_support_screen.dart';

// ════════════════════════════════════════════════════════════════════
//  GoLahore — safety_mode_screen.dart
//
//  Offline safety screen:
//  - SOS long press only calls Police 15.
//  - Share Live Location is separate and opens the native share sheet.
//  - No Firebase is used here.
//
//  Note:
//  A true expiring live location is controlled by apps like WhatsApp
//  or Google Maps. This screen shares a GPS map link through the native
//  share sheet so the user can choose WhatsApp, SMS, Telegram, etc.
// ════════════════════════════════════════════════════════════════════

class SafetyModeScreen extends StatefulWidget {
  final String language;

  const SafetyModeScreen({super.key, this.language = "English"});

  @override
  State<SafetyModeScreen> createState() => _SafetyModeScreenState();
}

class _SafetyModeScreenState extends State<SafetyModeScreen> {
  bool _themeDarkMode = false;
  bool _isGettingLocation = false;
  bool _isCheckingShield = false;
  bool _autoNightMode = true;
  bool _manualNightMode = false;
  int _sosCountdown = 0;
  Timer? _sosTimer;
  String _lastShieldMessage = '';

  static const Color _orange = Color(0xFFE28A2B);

  String _t(String ur, String ro, String en) {
    final String lang = widget.language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary =>
      _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary =>
      _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted =>
      _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder =>
      _screenDark ? Colors.white12 : _orange.withValues(alpha: 0.35);
  Color get _screenCard =>
      _screenDark ? const Color(0xFF1E1E1E) : Colors.white;
  Color get _screenBg =>
      _screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4);

  Future<void> _loadScreenTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _themeDarkMode = prefs.getBool('dark_mode') ?? false;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadScreenTheme();
    _loadAiShieldPrefs();
  }

  @override
  void dispose() {
    _sosTimer?.cancel();
    super.dispose();
  }



  Future<void> _loadAiShieldPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _autoNightMode = prefs.getBool('ai_shield_auto_night_mode') ?? true;
      _manualNightMode = prefs.getBool('ai_shield_manual_night_mode') ?? false;
    });
    await _refreshShieldStatus();
  }

  Future<void> _setAutoNightMode(bool value) async {
    await AiShieldService.instance.setAutoNightMode(value);
    if (!mounted) return;
    setState(() => _autoNightMode = value);
    await _refreshShieldStatus();
  }

  Future<void> _setManualNightMode(bool value) async {
    await AiShieldService.instance.setManualNightMode(value);
    if (!mounted) return;
    setState(() => _manualNightMode = value);
    await _refreshShieldStatus();
  }

  Future<void> _refreshShieldStatus() async {
    final active = await AiShieldService.instance.isNightMode();
    if (!mounted) return;
    setState(() {
      _lastShieldMessage = active
          ? _t('AI Shield فعال ہے — رات کے unsafe routes avoid ہوں گے', 'AI Shield active hai — raat ke unsafe routes avoid honge', 'AI Shield is active — unsafe night routes will be avoided.')
          : _t('AI Shield ready ہے — raat 8 baje auto activate ho jayega', 'AI Shield ready hai — raat 8 baje auto activate ho jayega', 'AI Shield is ready — it will auto activate after 8 PM.');
    });
  }

  Future<String> _reverseAreaFromGps(Position position) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
            '?lat=${position.latitude}'
            '&lon=${position.longitude}'
            '&format=json'
            '&zoom=16'
            '&addressdetails=1',
      );

      final response = await http.get(
        uri,
        headers: {'User-Agent': 'GoLahore/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        return _t('موجودہ GPS لوکیشن', 'Current GPS location', 'current GPS location');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final address = data['address'] as Map<String, dynamic>? ?? {};

      final road = address['road']?.toString() ?? '';
      final suburb = address['suburb']?.toString() ??
          address['neighbourhood']?.toString() ??
          address['quarter']?.toString() ??
          '';
      final city = address['city']?.toString() ??
          address['town']?.toString() ??
          address['county']?.toString() ??
          '';

      final parts = <String>[
        if (road.trim().isNotEmpty) road.trim(),
        if (suburb.trim().isNotEmpty) suburb.trim(),
        if (city.trim().isNotEmpty) city.trim(),
      ];

      return parts.isNotEmpty
          ? parts.take(3).join(', ')
          : _t('موجودہ GPS لوکیشن', 'Current GPS location', 'current GPS location');
    } catch (_) {
      return _t('موجودہ GPS لوکیشن', 'Current GPS location', 'current GPS location');
    }
  }

  String _safeMessageForCurrentArea(String area, double accuracy) {
    final accuracyText = accuracy.isFinite ? accuracy.toStringAsFixed(0) : 'unknown';

    return _t(
      'آپ کی موجودہ جگہ: $area\nAI Shield نے موجودہ GPS اور online map lookup سے safety check مکمل کر لیا ہے۔ GPS accuracy: $accuracyText m',
      'Aap ki current jagah: $area\nAI Shield ne current GPS aur online map lookup se safety check complete kar liya hai. GPS accuracy: $accuracyText m',
      'Current area: $area\nAI Shield checked your current GPS location using online map lookup. GPS accuracy: $accuracyText m',
    );
  }

  String _warningMessageForCurrentArea(String area, double accuracy) {
    final accuracyText = accuracy.isFinite ? accuracy.toStringAsFixed(0) : 'unknown';

    return _t(
      'احتیاط: آپ کی موجودہ جگہ $area safe corridor سے match نہیں ہو رہی یا GPS accuracy کمزور ہے۔ GPS accuracy: $accuracyText m',
      'Ehtiyaat: Aap ki current jagah $area safe corridor se match nahi ho rahi ya GPS accuracy weak hai. GPS accuracy: $accuracyText m',
      'Caution: Your current area $area does not clearly match a safe corridor, or GPS accuracy is weak. GPS accuracy: $accuracyText m',
    );
  }

  Future<void> _checkSafeCorridorNow() async {
    if (_isCheckingShield || _isGettingLocation) return;

    setState(() => _isCheckingShield = true);

    final position = await _getCurrentLocation();
    if (position == null) {
      if (mounted) setState(() => _isCheckingShield = false);
      return;
    }

    final area = await _reverseAreaFromGps(position);

    final result = await AiShieldService.instance.detectPathDeviation(
      currentLat: position.latitude,
      currentLon: position.longitude,
    );

    if (!mounted) return;
    setState(() => _isCheckingShield = false);

    // Do not show raw corridor names from the offline safety dataset here.
    // Some generated nearest-corridor names can be misleading for the user's
    // exact GPS point. The user-facing message is based on current GPS +
    // live online map lookup and translated according to app language.
    final weakGps = position.accuracy.isFinite && position.accuracy > 80;
    final shouldAlert = result.shouldAlert || weakGps;
    final message = shouldAlert
        ? _warningMessageForCurrentArea(area, position.accuracy)
        : _safeMessageForCurrentArea(area, position.accuracy);

    _showSnack(message, shouldAlert ? Colors.redAccent : Colors.green);

    if (shouldAlert) {
      _showDeviationDialog(message);
    }
  }

  void _showDeviationDialog(String message) {
    _sosTimer?.cancel();
    _sosTimer = AiShieldService.instance.startSosCountdown(
      seconds: 10,
      onTick: (left) {
        if (mounted) setState(() => _sosCountdown = left);
      },
      onTrigger: () {
        if (!mounted) return;
        setState(() => _sosCountdown = 0);
        _callNumber('15');
      },
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: _screenCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            _t('AI Shield Warning', 'AI Shield Warning', 'AI Shield Warning'),
            style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w900),
          ),
          content: Text(
            '$message\n\n${_t('SOS $_sosCountdown seconds mein trigger ho jayega.', 'SOS $_sosCountdown seconds mein trigger ho jayega.', 'SOS will trigger in $_sosCountdown seconds.')}',
            style: TextStyle(color: _screenTextSecondary, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _sosTimer?.cancel();
                setState(() => _sosCountdown = 0);
                Navigator.pop(ctx);
              },
              child: Text(_t('میں ٹھیک ہوں', 'Main theek hoon', 'I am OK')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () {
                _sosTimer?.cancel();
                Navigator.pop(ctx);
                _callNumber('15');
              },
              child: const Text('SOS', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Calls a real phone number using the system phone app.
  Future<void> _callNumber(String number) async {
    final cleaned = number.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: cleaned);

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalNonBrowserApplication);
      return;
    }

    _showSnack(
      _t(
        'کال نہیں ہو سکی',
        'Call nahi ho saki',
        'Could not open phone dialer.',
      ),
      Colors.redAccent,
    );
  }

  // Checks GPS service + runtime permission, then returns current GPS position.
  Future<Position?> _getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnack(
        _t(
          'براہ کرم موبائل GPS / Location آن کریں',
          'Baraye mehrbani mobile GPS / Location on karein',
          'Please turn on your mobile GPS / Location.',
        ),
        Colors.orangeAccent,
      );
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      _showSnack(
        _t(
          'لوکیشن اجازت نہیں ملی',
          'Location permission nahi mili',
          'Location permission was denied.',
        ),
        Colors.redAccent,
      );
      return null;
    }

    if (permission == LocationPermission.deniedForever) {
      _showSnack(
        _t(
          'سیٹنگز میں جا کر لوکیشن اجازت دیں',
          'Settings mein ja kar location permission dein',
          'Please enable location permission from app settings.',
        ),
        Colors.redAccent,
      );
      return null;
    }

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (_) {
      _showSnack(
        _t(
          'لوکیشن حاصل نہیں ہو سکی',
          'Location hasil nahi ho saki',
          'Could not get location. Please try again.',
        ),
        Colors.redAccent,
      );
      return null;
    }
  }

  String _buildLocationMessage(Position position) {
    final lat = position.latitude;
    final lng = position.longitude;
    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=$lat,$lng';

    return _t(
      'GoLahore Safety Alert\nمیری موجودہ لوکیشن یہ ہے:\n$mapsUrl\n\nاگر آپ WhatsApp پر Live Location بھیجنا چاہتی ہیں تو WhatsApp میں contact کھول کر Attach > Location > Share Live Location منتخب کریں، پھر 15 minutes / 1 hour choose کریں۔',
      'GoLahore Safety Alert\nMeri current location yeh hai:\n$mapsUrl\n\nAgar WhatsApp par expiring Live Location bhejni ho to WhatsApp mein contact open karein: Attach > Location > Share Live Location, phir 15 minutes / 1 hour choose karein.',
      'GoLahore Safety Alert\nMy current location is here:\n$mapsUrl\n\nFor expiring WhatsApp Live Location, open WhatsApp contact: Attach > Location > Share Live Location, then choose 15 minutes / 1 hour.',
    );
  }

  // Shares the location through the native share sheet, so the user can choose any app.
  Future<void> _shareLiveLocation() async {
    if (_isGettingLocation) return;

    setState(() => _isGettingLocation = true);
    final position = await _getCurrentLocation();
    if (!mounted) return;
    setState(() => _isGettingLocation = false);

    if (position == null) return;

    final message = _buildLocationMessage(position);
    await Share.share(
      message,
      subject: 'GoLahore Safety Location',
    );
  }

  // SOS must only call Police 15. It does not share location.
  Future<void> _handleSOSLongPress() async {
    _showSnack(
      _t(
        'پولیس 15 کو کال ہو رہی ہے',
        'Police 15 ko call ho rahi hai',
        'Calling Police 15.',
      ),
      Colors.redAccent,
    );
    await _callNumber('15');
  }

  @override
  Widget build(BuildContext context) {
    final appBarTitle = _t("حفاظتی موڈ", "Safety Mode", "Safety Mode");
    final emergencyQ = _t(
      "کیا آپ کسی مشکل میں ہیں؟",
      "Kya aap kisi mushkil mein hain?",
      "Are you in an emergency?",
    );
    final sosDesc = _t(
      "SOS کو دبائے رکھیں، صرف پولیس 15 کو کال ہو گی۔ لوکیشن شیئر کرنے کے لیے نیچے الگ بٹن استعمال کریں۔",
      "SOS ko press aur hold karein, sirf Police 15 ko call ho gi. Location share karne ke liye neeche alag button use karein.",
      "Press and hold SOS to call Police 15 only. Use the separate button below to share location.",
    );

    return Scaffold(
      backgroundColor: _screenBg,
      appBar: AppBar(
        backgroundColor: _screenDark ? const Color(0xFF1A1A1A) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: _screenTextPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          appBarTitle,
          style: TextStyle(
            color: _screenTextPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.1,
              child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
            ),
          ),
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(25, 28, 25, 28),
            child: Column(
              children: [

                _buildAiShieldPanel(),
                const SizedBox(height: 18),

                // SOS Button
                GestureDetector(
                  onTap: () {
                    _showSnack(
                      _t(
                        'کال کے لیے SOS کو دبائے رکھیں',
                        'Call ke liye SOS ko press aur hold karein',
                        'Press and hold SOS to call 15.',
                      ),
                      Colors.redAccent,
                    );
                  },
                  onLongPress: _handleSOSLongPress,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withValues(alpha: 0.7),
                              blurRadius: 30,
                              spreadRadius: 10,
                            ),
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

                const SizedBox(height: 42),
                Text(
                  emergencyQ,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _screenTextPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  sosDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _screenTextSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 42),

                _buildSafetyAction(
                  icon: _isGettingLocation
                      ? Icons.hourglass_empty_rounded
                      : Icons.share_location_rounded,
                  label: _isGettingLocation
                      ? _t(
                    'لوکیشن مل رہی ہے...',
                    'Location mil rahi hai...',
                    'Getting location...',
                  )
                      : _t(
                    "لوکیشن کسی بھی ایپ پر شیئر کریں",
                    "Location kisi bhi app par share karein",
                    "Share Location to Any App",
                  ),
                  subtitle: _t(
                    'WhatsApp, SMS, Telegram یا کسی بھی ایپ میں بھیجیں',
                    'WhatsApp, SMS, Telegram ya kisi bhi app mein bhejein',
                    'Send via WhatsApp, SMS, Telegram, or any app.',
                  ),
                  color: Colors.blueAccent,
                  onTap: _isGettingLocation ? null : _shareLiveLocation,
                ),
                const SizedBox(height: 15),
                _buildSafetyAction(
                  icon: Icons.local_police_rounded,
                  label: _t(
                    "پولیس کال کریں — 15",
                    "Police ko call karein — 15",
                    "Call Police — 15",
                  ),
                  subtitle: _t(
                    'فوری پولیس ایمرجنسی کال',
                    'Fori police emergency call',
                    'Immediate police emergency call.',
                  ),
                  color: Colors.blueAccent,
                  onTap: () => _callNumber('15'),
                ),
                const SizedBox(height: 15),
                _buildSafetyAction(
                  icon: Icons.medical_services_rounded,
                  label: _t(
                    "ریسکیو ایمبولینس — 1122",
                    "Rescue / Ambulance — 1122",
                    "Rescue / Ambulance — 1122",
                  ),
                  subtitle: _t(
                    'ریسکیو یا ایمبولینس کے لیے کال',
                    'Rescue ya ambulance ke liye call',
                    'Call rescue or ambulance service.',
                  ),
                  color: Colors.redAccent,
                  onTap: () => _callNumber('1122'),
                ),
                const SizedBox(height: 15),

                _buildSafetyAction(
                  icon: _isCheckingShield
                      ? Icons.hourglass_empty_rounded
                      : Icons.shield_rounded,
                  label: _isCheckingShield
                      ? _t(
                    "AI Shield چیک کر رہا ہے...",
                    "AI Shield check kar raha hai...",
                    "AI Shield is checking...",
                  )
                      : _t(
                    "AI Shield live safety check",
                    "AI Shield live safety check",
                    "AI Shield Live Safety Check",
                  ),
                  subtitle: _t(
                    'موجودہ GPS اور online map lookup سے safety check',
                    'Current GPS aur online map lookup se safety check',
                    'Uses current GPS and online map lookup for safety check.',
                  ),
                  color: const Color(0xFFFFD700),
                  onTap: (_isGettingLocation || _isCheckingShield) ? null : _checkSafeCorridorNow,
                ),
                const SizedBox(height: 15),
                _buildSafetyAction(
                  icon: Icons.contact_emergency_rounded,
                  label: _t(
                    "مدد اور سپورٹ",
                    "Help aur Support",
                    "Help & Support",
                  ),
                  subtitle: _t(
                    'تمام اہم ہیلپ لائنز دیکھیں',
                    'Tamam important helplines dekhein',
                    'View all important helplines.',
                  ),
                  color: Colors.greenAccent,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            HelpSupportScreen(language: widget.language),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildAiShieldPanel() {
    final active = _manualNightMode || (DateTime.now().hour >= 20 || DateTime.now().hour <= 5) && _autoNightMode;
    final color = active ? const Color(0xFFFFD700) : Colors.blueGrey;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.16) : _screenCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_rounded, color: color, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  active ? _t('AI Shield فعال', 'AI Shield Active', 'AI Shield Active') : _t('AI Shield تیار', 'AI Shield Ready', 'AI Shield Ready'),
                  style: TextStyle(color: _screenTextPrimary, fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(999)),
                child: Text(active ? 'ON' : 'AUTO', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_lastShieldMessage, style: TextStyle(color: _screenTextSecondary, fontSize: 12, height: 1.35)),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _autoNightMode,
            activeColor: _orange,
            title: Text(_t('Auto Night Safety Mode', 'Auto Night Safety Mode', 'Auto Night Safety Mode'), style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w800, fontSize: 13)),
            subtitle: Text(_t('Raat 8 baje ke baad automatically unsafe routes block honge', 'Raat 8 baje ke baad automatically unsafe routes block honge', 'After 8 PM, unsafe routes are automatically avoided.'), style: TextStyle(color: _screenTextMuted, fontSize: 11)),
            onChanged: _setAutoNightMode,
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _manualNightMode,
            activeColor: Colors.redAccent,
            title: Text(_t('Force Night Safety Now', 'Force Night Safety Now', 'Force Night Safety Now'), style: TextStyle(color: _screenTextPrimary, fontWeight: FontWeight.w800, fontSize: 13)),
            subtitle: Text(_t('Abhi se safe route filtering ON karein', 'Abhi se safe route filtering ON karein', 'Turn safe route filtering on immediately.'), style: TextStyle(color: _screenTextMuted, fontSize: 11)),
            onChanged: _setManualNightMode,
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyAction({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          decoration: BoxDecoration(
            color: _screenCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _screenBorder),
            boxShadow: _screenDark
                ? []
                : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: _screenTextPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: _screenTextMuted,
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: _screenDark ? Colors.white24 : _orange,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
