import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'driver_login_screen.dart';
import '../utils/transitions.dart';

// =========================================================
// SCREEN 5: DRIVER DASHBOARD
// - Loads real driver data from Firestore on init
// - Online/Offline status synced to Firestore
// - Real-time earnings from Firestore stream
// - Proper logout with FirebaseAuth.signOut()
// =========================================================
class DriverDashboard extends StatefulWidget {
  final String language;
  const DriverDashboard({super.key, required this.language});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends State<DriverDashboard> {
  // ── STATE ─────────────────────────────────────────────────
  bool isOnline = false;
  bool _isDarkMode = true;
  bool _isLoadingData = true;

  // Driver data from Firestore
  String _driverName = '';
  String _driverEmail = '';
  String _profileUrl = '';
  String _vehicleType = '';
  double _rating = 4.8;
  int _totalRides = 0;
  double _totalEarnings = 0;
  double _todayEarnings = 0;

  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _loadDriverData();
  }

  // ── LOAD DRIVER DATA FROM FIRESTORE ──────────────────────
  Future<void> _loadDriverData() async {
    if (_uid.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('drivers')
          .doc(_uid)
          .get();

      if (!mounted) return;

      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _driverName     = (data['name']           ?? 'Driver') as String;
          _driverEmail    = (data['email']          ?? '')        as String;
          _profileUrl     = (data['profileUrl']     ?? '')        as String;
          _vehicleType    = (data['vehicleType']    ?? 'Car')     as String;
          _rating         = ((data['rating']        ?? 4.8) as num).toDouble();
          _totalRides     = ((data['totalRides']    ?? 0)   as num).toInt();
          _totalEarnings  = ((data['totalEarnings'] ?? 0)   as num).toDouble();
          _todayEarnings  = ((data['todayEarnings'] ?? 0)   as num).toDouble();
          isOnline        = (data['isOnline']       ?? false) as bool;
          _isLoadingData  = false;
        });
      } else {
        setState(() => _isLoadingData = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  // ── TOGGLE ONLINE STATUS ──────────────────────────────────
  Future<void> _toggleOnlineStatus() async {
    final newStatus = !isOnline;
    setState(() => isOnline = newStatus);
    try {
      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'isOnline': newStatus,
        'lastStatusChange': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Revert if Firestore update fails
      if (mounted) setState(() => isOnline = !newStatus);
    }
  }

  // ── LOGOUT ────────────────────────────────────────────────
  Future<void> _handleLogout() async {
    try {
      // Set offline before logout
      await FirebaseFirestore.instance.collection('drivers').doc(_uid).update({
        'isOnline': false,
        'lastStatusChange': FieldValue.serverTimestamp(),
      });
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        createSmoothRoute(DriverLoginScreen(language: widget.language)),
      );
    } catch (_) {
      // Force logout even on error
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          createSmoothRoute(DriverLoginScreen(language: widget.language)),
        );
      }
    }
  }

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'earningsLabel': 'آج کی آمدن',
        'ridesLabel': 'کل سفر',
        'ratingLabel': 'ریٹنگ',
        'online': 'آن لائن',
        'offline': 'آف لائن',
        'waiting': 'سواری کا انتظار ہے...',
        'startDuty': 'ڈیوٹی شروع کرنے کے لیے بٹن دبائیں',
        'history': 'سفر کی تاریخ',
        'ratings': 'ریٹنگ',
        'notifications': 'اطلاعات',
        'settings': 'سیٹنگز',
        'help': 'مدد',
        'wallet': 'والٹ',
        'logout': 'لاگ آؤٹ',
        'logoutQ': 'لاگ آؤٹ کریں؟',
        'logoutConfirm': 'کیا آپ واقعی لاگ آؤٹ کرنا چاہتے ہیں؟',
        'yes': 'ہاں',
        'cancel': 'منسوخ',
        'newRide': 'نئی سواری!',
        'viewRide': 'دیکھیں',
        'darkMode': 'ڈارک موڈ',
        'totalEarnings': 'کل آمدن',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'earningsLabel': 'AAJ KI KAMAI',
        'ridesLabel': 'KUL SAFAR',
        'ratingLabel': 'RATING',
        'online': 'ONLINE',
        'offline': 'OFFLINE',
        'waiting': 'Sawarion ka intezar hai...',
        'startDuty': 'Duty shuru karne ke liye button dabayein',
        'history': 'Safar ki Tareekh',
        'ratings': 'Ratings',
        'notifications': 'Notifications',
        'settings': 'Settings',
        'help': 'Help',
        'wallet': 'Wallet',
        'logout': 'Logout',
        'logoutQ': 'Logout karein?',
        'logoutConfirm': 'Kya aap waqai logout karna chahte hain?',
        'yes': 'Haan',
        'cancel': 'Wapas',
        'newRide': 'NAYI SAWARI!',
        'viewRide': 'DEKHEIN',
        'darkMode': 'Dark Mode',
        'totalEarnings': 'Kul Kamai',
      };
    }
    return {
      'earningsLabel': "TODAY'S EARNINGS",
      'ridesLabel': 'TOTAL RIDES',
      'ratingLabel': 'RATING',
      'online': 'ONLINE',
      'offline': 'OFFLINE',
      'waiting': 'Waiting for ride requests...',
      'startDuty': 'Press the button to go online',
      'history': 'Ride History',
      'ratings': 'Ratings & Feedback',
      'notifications': 'Notifications',
      'settings': 'Settings',
      'help': 'Help & Support',
      'wallet': 'Wallet',
      'logout': 'Logout',
      'logoutQ': 'Logout?',
      'logoutConfirm': 'Are you sure you want to logout?',
      'yes': 'Yes, Logout',
      'cancel': 'Cancel',
      'newRide': 'NEW REQUEST!',
      'viewRide': 'VIEW',
      'darkMode': 'Dark Mode',
      'totalEarnings': 'Total Earnings',
    };
  }

  // ── POPUP HELPERS ─────────────────────────────────────────
  void _showPopup({required String title, required Widget content}) {
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: Colors.white12),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 10, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 20, color: Colors.white38),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: content,
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Colors.white12)),
          title: Text(_t['logoutQ']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          content: Text(_t['logoutConfirm']!, style: const TextStyle(color: Colors.white60)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t['cancel']!, style: const TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _handleLogout();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(_t['yes']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _isDarkMode ? const Color(0xFF0F0F0F) : Colors.grey.shade100,
      drawer: _buildDrawer(),
      body: _isLoadingData
          ? _buildLoadingState()
          : Stack(
        children: [
          Column(
            children: [
              _buildTopBar(),
              _buildStatsRow(),
              Expanded(child: _buildMapPlaceholder()),
              _buildBottomPanel(),
            ],
          ),
        ],
      ),
    );
  }

  // ── LOADING STATE ─────────────────────────────────────────
  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Color(0xFFE28A2B), strokeWidth: 3),
          SizedBox(height: 16),
          Text('Loading...', style: TextStyle(color: Colors.white54, fontSize: 14)),
        ],
      ),
    );
  }

  // ── TOP BAR ───────────────────────────────────────────────
  Widget _buildTopBar() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        left: 16,
        right: 16,
        bottom: 12,
      ),
      color: _isDarkMode ? const Color(0xFF0F0F0F) : Colors.white,
      child: Row(
        children: [
          // Menu Button
          Builder(
            builder: (context) => GestureDetector(
              onTap: () => Scaffold.of(context).openDrawer(),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white12),
                ),
                child: const Icon(Icons.menu_rounded, color: Colors.white, size: 22),
              ),
            ),
          ),

          const SizedBox(width: 14),

          // Driver Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _driverName.isEmpty ? 'Driver' : _driverName,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Icon(
                      isOnline ? Icons.circle : Icons.circle,
                      color: isOnline ? Colors.greenAccent : Colors.redAccent,
                      size: 8,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isOnline ? _t['online']! : _t['offline']!,
                      style: TextStyle(
                        color: isOnline ? Colors.greenAccent : Colors.redAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _vehicleType,
                        style: const TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Rating Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE28A2B).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, color: Color(0xFFE28A2B), size: 14),
                const SizedBox(width: 4),
                Text(
                  _rating.toStringAsFixed(1),
                  style: const TextStyle(color: Color(0xFFE28A2B), fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Notifications
          GestureDetector(
            onTap: () => _showPopup(
              title: _t['notifications']!,
              content: _buildNotificationsContent(),
            ),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white12),
              ),
              child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  // ── STATS ROW ─────────────────────────────────────────────
  Widget _buildStatsRow() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStat(
            label: _t['earningsLabel']!,
            value: 'Rs. ${_todayEarnings.toStringAsFixed(0)}',
            color: const Color(0xFFE28A2B),
            icon: Icons.account_balance_wallet_outlined,
          ),
          Container(width: 1, height: 36, color: Colors.white10),
          _buildStat(
            label: _t['ridesLabel']!,
            value: '$_totalRides',
            color: const Color(0xFF4A90E2),
            icon: Icons.route_rounded,
          ),
          Container(width: 1, height: 36, color: Colors.white10),
          _buildStat(
            label: _t['totalEarnings']!,
            value: 'Rs. ${_totalEarnings.toStringAsFixed(0)}',
            color: const Color(0xFF27AE60),
            icon: Icons.trending_up_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildStat({required String label, required String value, required Color color, required IconData icon}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white38, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }

  // ── MAP PLACEHOLDER ───────────────────────────────────────
  Widget _buildMapPlaceholder() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Stack(
        children: [
          // Map grid overlay
          CustomPaint(
            painter: _MapGridPainter(),
            child: Container(),
          ),
          // Map label
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE28A2B).withOpacity(0.4)),
                  ),
                  child: const Icon(Icons.location_on_rounded, color: Color(0xFFE28A2B), size: 32),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Text(
                    'Lahore, Pakistan',
                    style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── BOTTOM PANEL ──────────────────────────────────────────
  Widget _buildBottomPanel() {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF141414) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 30, offset: const Offset(0, -5))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),

          // Ride request (only when online)
          if (isOnline) ...[
            _buildRideRequest(),
            const SizedBox(height: 14),
          ],

          // Status Text
          Text(
            isOnline ? _t['online']! : _t['offline']!,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: isOnline ? Colors.greenAccent : Colors.redAccent,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isOnline ? _t['waiting']! : _t['startDuty']!,
            style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w300),
          ),
          const SizedBox(height: 20),

          // Power Button
          GestureDetector(
            onTap: _toggleOnlineStatus,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
              height: 78,
              width: 78,
              decoration: BoxDecoration(
                color: isOnline ? Colors.redAccent : Colors.greenAccent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (isOnline ? Colors.redAccent : Colors.greenAccent).withOpacity(0.45),
                    blurRadius: 28,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Icon(
                isOnline ? Icons.power_settings_new_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildRideRequest() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE28A2B).withOpacity(0.1),
            border: Border.all(color: const Color(0xFFE28A2B).withOpacity(0.3)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE28A2B).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.flash_on_rounded, color: Color(0xFFE28A2B), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t['newRide']!,
                      style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 13),
                    ),
                    Text(
                      '2.5 km • Model Town → DHA',
                      style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.55)),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE28A2B),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                child: Text(
                  _t['viewRide']!,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── DRAWER ────────────────────────────────────────────────
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: const Color(0xFF111111),
      width: MediaQuery.of(context).size.width * 0.78,
      child: SafeArea(
        child: Column(
          children: [
            // Driver Profile Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  // Profile Photo
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE28A2B), width: 2),
                    ),
                    child: ClipOval(
                      child: _profileUrl.isNotEmpty
                          ? Image.network(
                        _profileUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _defaultAvatar(),
                      )
                          : _defaultAvatar(),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _driverName.isEmpty ? 'Driver' : _driverName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _driverEmail,
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isOnline ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isOnline ? _t['online']! : _t['offline']!,
                            style: TextStyle(
                              color: isOnline ? Colors.greenAccent : Colors.redAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Mini Stats in Drawer
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.06)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMiniStat('RIDES', '$_totalRides'),
                  Container(width: 1, height: 28, color: Colors.white10),
                  _buildMiniStat('RATING', _rating.toStringAsFixed(1)),
                  Container(width: 1, height: 28, color: Colors.white10),
                  _buildMiniStat('EARNINGS', 'Rs.${_totalEarnings.toStringAsFixed(0)}'),
                ],
              ),
            ),

            const SizedBox(height: 16),
            const Divider(color: Colors.white10),

            // Menu Items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(Icons.history_rounded, _t['history']!, onTap: () {
                    Navigator.pop(context);
                    _showPopup(title: _t['history']!, content: _buildHistoryContent());
                  }),
                  _buildDrawerItem(Icons.star_rounded, _t['ratings']!, onTap: () {
                    Navigator.pop(context);
                    _showPopup(title: _t['ratings']!, content: _buildRatingsContent());
                  }),
                  _buildDrawerItem(Icons.account_balance_wallet_outlined, _t['wallet']!, onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => WalletScreen(language: widget.language)));
                  }),
                  _buildDrawerItem(Icons.settings_outlined, _t['settings']!, onTap: () {
                    Navigator.pop(context);
                    _showPopup(title: _t['settings']!, content: _buildSettingsContent());
                  }),
                  _buildDrawerItem(Icons.help_outline_rounded, _t['help']!, onTap: () {
                    Navigator.pop(context);
                    _showPopup(title: _t['help']!, content: _buildHelpContent());
                  }),
                  _buildDrawerItem(
                    Icons.brightness_2_outlined,
                    _t['darkMode']!,
                    isSwitch: true,
                    switchValue: _isDarkMode,
                    onSwitch: (v) => setState(() => _isDarkMode = v),
                  ),
                ],
              ),
            ),

            const Divider(color: Colors.white10),

            // Logout
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              title: Text(_t['logout']!, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(context);
                _showLogoutDialog();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _defaultAvatar() {
    return Container(
      color: Colors.white10,
      child: const Icon(Icons.person, color: Colors.white38, size: 30),
    );
  }

  // ── POPUP CONTENT BUILDERS ────────────────────────────────
  Widget _buildHistoryContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildPopupRideItem('Model Town → UCP', 'Rs. 450', '12:30 PM', true),
        _buildPopupRideItem('Gulberg → Liberty', 'Rs. 200', 'Yesterday', true),
        _buildPopupRideItem('DHA → Johar Town', 'Rs. 350', '2 days ago', true),
      ],
    );
  }

  Widget _buildRatingsContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildRatingItem('Hassan', '⭐⭐⭐⭐⭐', 'Great driver!'),
        _buildRatingItem('Zainab', '⭐⭐⭐⭐', 'Good service.'),
        _buildRatingItem('Ahmad', '⭐⭐⭐⭐⭐', 'Very professional.'),
      ],
    );
  }

  Widget _buildNotificationsContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildNotifItem(Icons.local_offer_rounded, 'Bonus Alert!', 'Complete 5 rides to earn Rs. 200 bonus', Colors.orange),
        const SizedBox(height: 8),
        _buildNotifItem(Icons.verified_user_rounded, 'Account Approved', 'Your account has been approved', Colors.green),
      ],
    );
  }

  Widget _buildSettingsContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.person_outline, color: Color(0xFFE28A2B)),
          title: const Text('Edit Profile', style: TextStyle(color: Colors.white, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white24),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.language_rounded, color: Color(0xFFE28A2B)),
          title: const Text('Language', style: TextStyle(color: Colors.white, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white24),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.notifications_outlined, color: Color(0xFFE28A2B)),
          title: const Text('Notifications', style: TextStyle(color: Colors.white, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white24),
          onTap: () {},
        ),
      ],
    );
  }

  Widget _buildHelpContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.call_rounded, color: Color(0xFFE28A2B)),
          title: const Text('Call Helpline', style: TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: const Text('0300-0000000', style: TextStyle(color: Colors.white38, fontSize: 12)),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFFE28A2B)),
          title: const Text('Chat Support', style: TextStyle(color: Colors.white, fontSize: 14)),
          subtitle: const Text('Available 24/7', style: TextStyle(color: Colors.white38, fontSize: 12)),
          onTap: () {},
        ),
      ],
    );
  }

  // ── REUSABLE POPUP ITEMS ──────────────────────────────────
  Widget _buildPopupRideItem(String route, String amount, String time, bool completed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.route_rounded, color: Color(0xFFE28A2B), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(route, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                Text(time, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Text(amount, style: const TextStyle(color: Color(0xFFE28A2B), fontWeight: FontWeight.w900, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildRatingItem(String name, String stars, String comment) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.white10,
            child: Text(name[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                Text(comment, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Text(stars, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildNotifItem(IconData icon, String title, String body, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
                Text(body, style: const TextStyle(color: Colors.white54, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── REUSABLE COMPONENTS ───────────────────────────────────
  Widget _buildMiniStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
      ],
    );
  }

  Widget _buildDrawerItem(
      IconData icon,
      String title, {
        bool isSwitch = false,
        bool switchValue = false,
        Function(bool)? onSwitch,
        VoidCallback? onTap,
      }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white54, size: 20),
      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 14)),
      trailing: isSwitch
          ? Switch(value: switchValue, onChanged: onSwitch, activeColor: const Color(0xFFE28A2B))
          : const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white12),
      onTap: isSwitch ? null : onTap,
      dense: true,
    );
  }
}

// ── MAP GRID PAINTER ──────────────────────────────────────
class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1;

    const spacing = 40.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =========================================================
// WALLET SCREEN
// =========================================================
class WalletScreen extends StatelessWidget {
  final String language;
  const WalletScreen({super.key, required this.language});

  @override
  Widget build(BuildContext context) {
    // Load real wallet data from Firestore
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(
          language == 'Urdu' ? 'والٹ' : language == 'Roman Urdu' ? 'Wallet' : 'Wallet',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('drivers').doc(uid).snapshots(),
        builder: (context, snapshot) {
          double balance = 0;
          double todayEarnings = 0;
          double totalEarnings = 0;

          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            balance       = ((data['walletBalance']   ?? 0) as num).toDouble();
            todayEarnings = ((data['todayEarnings']   ?? 0) as num).toDouble();
            totalEarnings = ((data['totalEarnings']   ?? 0) as num).toDouble();
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                _buildBalanceCard(balance, language),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(child: _buildQuickStat(language == 'Urdu' ? 'آج کی آمدن' : "Today's Earnings", 'Rs. ${todayEarnings.toStringAsFixed(0)}', const Color(0xFFE28A2B))),
                      const SizedBox(width: 12),
                      Expanded(child: _buildQuickStat(language == 'Urdu' ? 'کل آمدن' : 'Total Earned', 'Rs. ${totalEarnings.toStringAsFixed(0)}', const Color(0xFF27AE60))),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: language == "Urdu" ? Alignment.centerRight : Alignment.centerLeft,
                    child: Text(
                      language == 'Urdu' ? 'حالیہ لین دین' : 'RECENT TRANSACTIONS',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white54, letterSpacing: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTransaction('Ride Completed', 'Rs. 450', '12:30 PM', true),
                _buildTransaction('Bonus Earned', 'Rs. 200', 'Today', true),
                _buildTransaction('Withdrawal', '-Rs. 2,000', 'Yesterday', false),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBalanceCard(double balance, String language) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFE67E22), Color(0xFFD35400)]),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: const Color(0xFFE67E22).withOpacity(0.35), blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: Column(
        crossAxisAlignment: language == "Urdu" ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            language == 'Urdu' ? 'موجودہ بیلنس' : 'TOTAL BALANCE',
            style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2),
          ),
          const SizedBox(height: 8),
          Text(
            'Rs. ${balance.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white.withOpacity(0.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text(
                language == 'Urdu' ? 'رقم نکالیں' : 'WITHDRAW',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildTransaction(String title, String amount, String time, bool isIncome) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: isIncome ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
            child: Icon(
              isIncome ? Icons.add_rounded : Icons.remove_rounded,
              color: isIncome ? Colors.greenAccent : Colors.redAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                Text(time, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              color: isIncome ? Colors.greenAccent : Colors.redAccent,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}