import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ══════════════════════════════════════════════════════════════════════
//  ROUTES SAVE SERVICE
//  Alag class — search_routes_screen.dart aur kisi bhi screen se
//  RoutesSaveService.saveRoute() call kar sakte hain
// ══════════════════════════════════════════════════════════════════════

class RoutesSaveService {
  static Future<void> saveRoute({
    required String source,
    required String destination,
    required String type,
    String fare = '',
    String time = '',
    String ratingLabel = '',
    int rating = 0,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Duplicate check
      final existing = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('saved_routes')
          .where('source',      isEqualTo: source)
          .where('destination', isEqualTo: destination)
          .limit(1)
          .get();

      final routeData = {
        'source':      source,
        'destination': destination,
        'from':        source,
        'to':          destination,
        'type':        type,
        'route_type':  type,
        'fare':        fare,
        'time':        time,
        'rating':      rating,
        'ratingLabel': ratingLabel,
        'saved_at':    FieldValue.serverTimestamp(),
      };

      if (existing.docs.isNotEmpty) {
        // Already saved: update it so rating/fare/time are not lost.
        await existing.docs.first.reference.update(routeData);
        return;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('saved_routes')
          .add(routeData);
    } catch (e) {
      debugPrint('RoutesSaveService.saveRoute error: $e');
    }
  }

  static Future<void> deleteRoute({
    required String source,
    required String destination,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('saved_routes')
          .where('source',      isEqualTo: source)
          .where('destination', isEqualTo: destination)
          .limit(1)
          .get();

      for (final doc in snap.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('RoutesSaveService.deleteRoute error: $e');
    }
  }
}

// ══════════════════════════════════════════════════════════════════════
//  SAVED ROUTES SCREEN
// ══════════════════════════════════════════════════════════════════════

class SavedRoutesScreen extends StatefulWidget {
  final String language;
  const SavedRoutesScreen({super.key, this.language = "English"});

  @override
  State<SavedRoutesScreen> createState() => _SavedRoutesScreenState();
}

class _SavedRoutesScreenState extends State<SavedRoutesScreen>
    with SingleTickerProviderStateMixin {
  bool _themeDarkMode = false;


  late AnimationController _animCtrl;
  bool _isLoading = true;
  List<Map<String, dynamic>> _savedRoutes = [];
  String? _errorMsg;

  static const Color _orange    = Color(0xFFE28A2B);
  Color get _darkBg => _screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4);
  Color get _darkCard2 => _screenDark ? const Color(0xFF1E1E1E) : Colors.white;
  Color get _border => _screenDark ? const Color(0xFF2A2A2A) : _orange.withOpacity(0.35);

  static const Map<String, Color> _typeColors = {
    'Public':  Color(0xFF27AE60),
    'Private': Color(0xFFE74C3C),
    'Hybrid':  Color(0xFF8E44AD),
  };
  static const Map<String, IconData> _typeIcons = {
    'Public':  Icons.directions_bus_rounded,
    'Private': Icons.directions_car_rounded,
    'Hybrid':  Icons.shuffle_rounded,
  };


  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  Color get _screenSoftSurface => _screenDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);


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
    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _loadSavedRoutes();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedRoutes() async {
    setState(() { _isLoading = true; _errorMsg = null; });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
          _errorMsg  = _t('notLoggedIn');
        });
        return;
      }

      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('saved_routes')
          .orderBy('saved_at', descending: true)
          .get();

      final routes = snap.docs.map((doc) {
        final d = doc.data();
        return {
          'id':          doc.id,
          'from':        d['source']      ?? d['from']       ?? '',
          'to':          d['destination'] ?? d['to']         ?? '',
          'type':        d['type']        ?? d['route_type'] ?? 'Public',
          'fare':        d['fare']        ?? '',
          'time':        d['time']        ?? '',
          'rating':      d['rating']      ?? 0,
          'ratingLabel': d['ratingLabel'] ?? '',
          'saved_at':    d['saved_at'],
        };
      }).toList();

      if (!mounted) return;
      setState(() {
        _savedRoutes = routes;
        _isLoading   = false;
      });
      _animCtrl.forward();

    } catch (e) {
      debugPrint('SavedRoutes load error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMsg  = _t('loadError');
      });
    }
  }

  Future<void> _removeRoute(String docId, int index) async {
    HapticFeedback.mediumImpact();

    final removed = _savedRoutes[index];
    setState(() => _savedRoutes.removeAt(index));
    _showSnack(_t('removed'), _orange);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('saved_routes')
          .doc(docId)
          .delete();
    } catch (e) {
      if (!mounted) return;
      setState(() => _savedRoutes.insert(index, removed));
      _showSnack(_t('removeError'), Colors.redAccent);
    }
  }

  String _t(String key) {
    const Map<String, Map<String, String>> s = {
      'title':       {'English': 'Saved Routes',                                            'Urdu': 'محفوظ راستے',                    'Roman Urdu': 'Saved Routes'},
      'subtitle':    {'English': 'Your Favorite Journeys',                                  'Urdu': 'آپ کے پسندیدہ سفر',             'Roman Urdu': 'Aap ke pasandida safar'},
      'empty':       {'English': 'No saved routes yet',                                     'Urdu': 'کوئی محفوظ راستہ نہیں',         'Roman Urdu': 'Koi saved route nahi'},
      'emptyHint':   {'English': 'Tap the bookmark icon while\nsearching to save a route', 'Urdu': 'راستہ محفوظ کرنے کے لیے\nبک مارک آئیکن دبائیں', 'Roman Urdu': 'Route save karne ke liye\nbookmark icon dabayein'},
      'removed':     {'English': 'Route removed',                                           'Urdu': 'راستہ ہٹا دیا گیا',             'Roman Urdu': 'Route hata diya gaya'},
      'removeError': {'English': 'Could not remove. Try again.',                            'Urdu': 'نہیں ہٹا سکے۔',                  'Roman Urdu': 'Nahi hata saka.'},
      'loadError':   {'English': 'Could not load routes.',                                  'Urdu': 'راستے لوڈ نہیں ہو سکے۔',        'Roman Urdu': 'Routes load nahi hue.'},
      'notLoggedIn': {'English': 'Please log in to see saved routes.',                      'Urdu': 'لاگ ان کریں',                   'Roman Urdu': 'Log in karein'},
      'retry':       {'English': 'Try Again',                                               'Urdu': 'دوبارہ کوشش',                   'Roman Urdu': 'Dobara Try Karein'},
      'public':      {'English': 'Public Transport',                                        'Urdu': 'عوامی ٹرانسپورٹ',               'Roman Urdu': 'Public Transport'},
      'private':     {'English': 'Private Transport',                                       'Urdu': 'پرائیویٹ ٹرانسپورٹ',            'Roman Urdu': 'Private Transport'},
      'hybrid':      {'English': 'Hybrid Transport',                                        'Urdu': 'ہائبرڈ ٹرانسپورٹ',              'Roman Urdu': 'Hybrid Transport'},
      'routes':      {'English': 'routes',                                                  'Urdu': 'راستے',                         'Roman Urdu': 'routes'},
    };
    return s[key]?[widget.language] ?? s[key]?['English'] ?? key;
  }

  String _typeLabel(String type) {
    if (type.toLowerCase().contains('public'))  return _t('public');
    if (type.toLowerCase().contains('private')) return _t('private');
    if (type.toLowerCase().contains('hybrid'))  return _t('hybrid');
    return type;
  }

  String _normalizeType(String type) {
    if (type.toLowerCase().contains('public'))  return 'Public';
    if (type.toLowerCase().contains('private')) return 'Private';
    if (type.toLowerCase().contains('hybrid'))  return 'Hybrid';
    return 'Public';
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: TextStyle(
              color: _screenTextPrimary, fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: (_screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4)),
      body: Stack(children: [
        Positioned.fill(child: Opacity(
          opacity: 0.06,
          child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
        )),
        SafeArea(child: Column(children: [
          _buildHeader(),
          Expanded(child: _buildBody()),
        ])),
      ]),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _darkCard2,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: (_screenDark ? const Color(0xFF252525) : Colors.white),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Icon(Icons.arrow_back_ios_new,
                color: _screenDark ? Colors.white : const Color(0xFF111111), size: 16),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t('title'),
              style: TextStyle(color: _screenTextPrimary,
                  fontSize: 18, fontWeight: FontWeight.w800)),
          Text(_t('subtitle'),
              style: const TextStyle(
                  color: Color(0xFF666666), fontSize: 11)),
        ])),
        if (!_isLoading && _savedRoutes.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _orange.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _orange.withOpacity(0.4)),
            ),
            child: Text('${_savedRoutes.length} ${_t('routes')}',
                style: const TextStyle(color: _orange,
                    fontSize: 11, fontWeight: FontWeight.bold)),
          ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () { _animCtrl.reset(); _loadSavedRoutes(); },
          child: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: (_screenDark ? const Color(0xFF252525) : Colors.white),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Icon(Icons.refresh_rounded,
                color: _isLoading ? _orange : _screenTextSecondary, size: 18),
          ),
        ),
      ]),
    );
  }

  Widget _buildBody() {
    if (_isLoading)       return _buildLoadingState();
    if (_errorMsg != null) return _buildErrorState();
    if (_savedRoutes.isEmpty) return _buildEmptyState();
    return _buildRoutesList();
  }

  Widget _buildLoadingState() {
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 64, height: 64,
        decoration: BoxDecoration(
          color: _orange.withOpacity(0.1),
          shape: BoxShape.circle,
          border: Border.all(color: _orange.withOpacity(0.3), width: 2),
        ),
        child: const Center(child: CircularProgressIndicator(
            color: _orange, strokeWidth: 2.5)),
      ),
      const SizedBox(height: 16),
      Text(_t('title'),
          style: const TextStyle(color: Color(0xFF888888), fontSize: 14)),
    ]));
  }

  Widget _buildErrorState() {
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.error_outline_rounded,
          color: Color(0xFF555555), size: 56),
      const SizedBox(height: 16),
      Text(_errorMsg!,
          style: const TextStyle(color: Color(0xFF888888), fontSize: 14),
          textAlign: TextAlign.center),
      const SizedBox(height: 24),
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
            backgroundColor: _orange,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12))),
        onPressed: _loadSavedRoutes,
        icon: const Icon(Icons.refresh, size: 18),
        label: Text(_t('retry')),
      ),
    ]));
  }

  Widget _buildEmptyState() {
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 80, height: 80,
        decoration: BoxDecoration(
          color: _orange.withOpacity(0.08),
          shape: BoxShape.circle,
          border: Border.all(color: _orange.withOpacity(0.2), width: 1.5),
        ),
        child: Icon(Icons.bookmark_border_rounded,
            color: _orange.withOpacity(0.5), size: 36),
      ),
      const SizedBox(height: 20),
      Text(_t('empty'),
          style: TextStyle(color: _screenTextPrimary,
              fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text(_t('emptyHint'),
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Color(0xFF666666), fontSize: 13, height: 1.6)),
    ]));
  }

  Widget _buildRoutesList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      physics: const BouncingScrollPhysics(),
      itemCount: _savedRoutes.length,
      itemBuilder: (ctx, i) {
        final delay = i * 0.12;
        return AnimatedBuilder(
          animation: _animCtrl,
          builder: (_, child) {
            final p = ((_animCtrl.value - delay).clamp(0.0, 1.0) /
                (1.0 - delay.clamp(0.0, 0.8))).clamp(0.0, 1.0);
            return Transform.translate(
              offset: Offset(0, 24 * (1 - p)),
              child: Opacity(opacity: p, child: child),
            );
          },
          child: _buildRouteCard(_savedRoutes[i], i),
        );
      },
    );
  }

  Widget _buildRouteCard(Map<String, dynamic> route, int index) {
    final from        = route['from']?.toString()        ?? '';
    final to          = route['to']?.toString()          ?? '';
    final typeRaw     = route['type']?.toString()        ?? 'Public';
    final type        = _normalizeType(typeRaw);
    final fare        = route['fare']?.toString()        ?? '';
    final time        = route['time']?.toString()        ?? '';
    final storedRatingLabel = route['ratingLabel']?.toString() ?? '';
    final rating      = (route['rating'] as num?)?.toInt() ?? 0;
    final ratingLabel = storedRatingLabel.isNotEmpty
        ? storedRatingLabel
        : (rating > 0
        ? ['', 'Very Poor', 'Poor', 'OK', 'Good', 'Excellent'][rating.clamp(0, 5)]
        : '');
    final color   = _typeColors[type] ?? const Color(0xFF27AE60);
    final icon    = _typeIcons[type]  ?? Icons.directions_bus_rounded;

    return Dismissible(
      key: Key(route['id']?.toString() ?? '$index'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        // Ask user for confirmation before deleting
        final lang = widget.language.trim().toLowerCase();
        final bool? confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: (_screenDark ? const Color(0xFF1E1E1E) : Colors.white),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
            title: Text(
              lang == 'urdu'
                  ? 'روٹ ہٹائیں؟'
                  : lang == 'roman urdu'
                  ? 'Route hatayein?'
                  : 'Remove Route?',
              style: TextStyle(
                  color: _screenTextPrimary, fontWeight: FontWeight.w800),
            ),
            content: Text(
              lang == 'urdu'
                  ? 'کیا آپ واقعی اس روٹ کو محفوظ فہرست سے ہٹانا چاہتے ہیں؟'
                  : lang == 'roman urdu'
                  ? 'Kya aap sach mein is route ko saved list se hatana chahte hain?'
                  : 'Are you sure you want to remove this route from your saved list?',
              style: TextStyle(color: _screenTextSecondary, fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  lang == 'urdu' ? 'نہیں' : lang == 'roman urdu' ? 'Nahi' : 'Cancel',
                  style: TextStyle(color: _screenTextSecondary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10))),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  lang == 'urdu' ? 'ہٹائیں' : lang == 'roman urdu' ? 'Hatayein' : 'Remove',
                  style: TextStyle(
                      color: _screenTextPrimary, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
        return confirmed ?? false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.15),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: Colors.redAccent, size: 24),
      ),
      onDismissed: (_) =>
          _removeRoute(route['id']?.toString() ?? '', index),
      child: GestureDetector(
        onTap: () => Navigator.pop(context, {'from': from, 'to': to}),
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: _darkCard2,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
            boxShadow: [BoxShadow(
                color: color.withOpacity(0.06),
                blurRadius: 16, offset: const Offset(0, 4))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.06),
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18)),
                    border: Border(
                        bottom: BorderSide(color: color.withOpacity(0.12))),
                  ),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: color, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_typeLabel(type),
                        style: TextStyle(color: color,
                            fontSize: 12, fontWeight: FontWeight.w700))),
                    // Use Route button
                    GestureDetector(
                      onTap: () => Navigator.pop(context, {'from': from, 'to': to}),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: _orange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _orange.withOpacity(0.3)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.directions_rounded, color: _orange, size: 13),
                          const SizedBox(width: 3),
                          Text(
                            widget.language == 'Urdu' ? 'چلائیں' :
                            widget.language == 'Roman Urdu' ? 'Use' : 'Use',
                            style: const TextStyle(color: _orange, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () =>
                          _removeRoute(route['id']?.toString() ?? '', index),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.bookmark_remove_rounded,
                            color: Colors.redAccent, size: 16),
                      ),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.my_location_rounded,
                          color: Color(0xFF27AE60), size: 14),
                      const SizedBox(width: 8),
                      Expanded(child: Text(from,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _screenTextPrimary,
                              fontSize: 14, fontWeight: FontWeight.w600))),
                    ]),
                    Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: Container(
                        width: 1, height: 16,
                        color: _screenDark ? const Color(0xFF333333) : _orange.withOpacity(0.45),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                      ),
                    ),
                    Row(children: [
                      const Icon(Icons.location_on_rounded,
                          color: Colors.redAccent, size: 14),
                      const SizedBox(width: 8),
                      Expanded(child: Text(to,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _screenTextPrimary,
                              fontSize: 14, fontWeight: FontWeight.w600))),
                    ]),
                    if (fare.isNotEmpty || time.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        if (fare.isNotEmpty)
                          _infoChip(Icons.receipt_long_outlined, fare, color),
                        if (fare.isNotEmpty && time.isNotEmpty)
                          const SizedBox(width: 8),
                        if (time.isNotEmpty)
                          _infoChip(Icons.access_time_outlined, time,
                              const Color(0xFF3498DB)),
                      ]),
                    ],
                    // ── Rating badge ─────────────────────────────────────────
                    if (ratingLabel.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        // Stars
                        ...List.generate(5, (i) => Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: i < rating ? Colors.amber : (_screenDark ? Colors.white24 : Colors.black26),
                          size: 13,
                        )),
                        const SizedBox(width: 6),
                        Text(
                          ratingLabel,
                          style: TextStyle(
                            color: rating >= 4
                                ? (_screenDark ? Colors.greenAccent : const Color(0xFF1B8F3A))
                                : rating >= 3
                                ? Colors.amber.shade800
                                : Colors.redAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      widget.language == 'Urdu' ? 'استعمال کرنے کے لیے ٹیپ کریں' :
                      widget.language == 'Roman Urdu' ? 'Use karne ke liye tap karein' :
                      'Tap to use this route',
                      style: const TextStyle(color: Color(0xFF444444), fontSize: 10),
                    ),
                  ]),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 12),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}