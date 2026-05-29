import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HelpSupportScreen extends StatefulWidget {
  final String language;

  const HelpSupportScreen({super.key, this.language = "English"});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  bool _themeDarkMode = false;
  bool get _screenDark => _themeDarkMode;
  Color get _screenTextPrimary => _screenDark ? Colors.white : const Color(0xFF111111);
  Color get _screenTextSecondary => _screenDark ? Colors.white70 : Colors.black54;
  Color get _screenTextMuted => _screenDark ? Colors.white38 : Colors.black38;
  Color get _screenBorder => _screenDark ? Colors.white12 : _orange.withOpacity(0.35);
  static const Color _orange = Color(0xFFE28A2B);

  String _t(String ur, String ro, String en) {
    final String lang = widget.language.trim().toLowerCase();
    if (lang == "urdu") return ur;
    if (lang == "roman urdu") return ro;
    return en;
  }

  // ── Launch phone or email ─────────────────────────────────────────────
  Future<void> _launch(BuildContext context, String value) async {
    Uri uri;
    if (value.contains('@')) {
      uri = Uri(scheme: 'mailto', path: value);
    } else if (value.startsWith('http')) {
      uri = Uri.parse(value);
    } else {
      // Phone number — strip spaces/dashes
      final cleaned = value.replaceAll(RegExp(r'[^0-9+]'), '');
      uri = Uri(scheme: 'tel', path: cleaned);
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(
        uri,
        mode: value.contains('@') || value.startsWith('http')
            ? LaunchMode.externalApplication
            : LaunchMode.externalNonBrowserApplication,
      );
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not open: $value'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }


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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: (_screenDark ? const Color(0xFF0D0D0D) : const Color(0xFFF4F4F4)),
      appBar: AppBar(
        backgroundColor: _screenDark ? const Color(0xFF1A1A1A) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: _screenDark ? Colors.white : const Color(0xFF111111), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _t("مدد اور سپورٹ", "Help aur Support", "Help & Support"),
          style: TextStyle(color: (_screenDark ? Colors.white : const Color(0xFF111111)), fontWeight: FontWeight.bold, fontSize: 18),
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
                style: TextStyle(color: (_screenDark ? Colors.white70 : Colors.black54), fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.5),
              ),
              const SizedBox(height: 20),

              // Emergency Tiles — verified Lahore/Punjab helplines
              _buildHelpTile(context, _t("پولیس ایمرجنسی", "Police Emergency", "Police Emergency"), "15", Icons.local_police, Colors.blue),
              _buildHelpTile(context, _t("ریسکیو / ایمبولینس", "Rescue / Ambulance", "Rescue / Ambulance"), "1122", Icons.medical_services, Colors.red),
              _buildHelpTile(context, _t("فائر بریگیڈ", "Fire Brigade", "Fire Brigade"), "16", Icons.local_fire_department_rounded, Colors.deepOrange),
              _buildHelpTile(context, _t("لاہور ٹریفک پولیس", "Lahore Traffic Police", "Lahore Traffic Police"), "15", Icons.traffic, Colors.blueAccent),
              _buildHelpTile(context, _t("اورنج لائن / میٹرو بس / فیڈر", "Orange Line / Metro Bus / Feeder", "Orange Line / Metro Bus / Feeder"), "042-111-222-627", Icons.train, Colors.orange),
              _buildHelpTile(context, _t("ایدھی ایمبولینس", "Edhi Ambulance", "Edhi Ambulance"), "115", Icons.health_and_safety, Colors.redAccent),
              _buildHelpTile(context, _t("موٹروے پولیس", "Motorway Police", "Motorway Police"), "130", Icons.add_road, Colors.grey),
              _buildHelpTile(context, _t("بجلی شکایت / واپڈا", "Bijli Complaint / WAPDA", "Electricity Complaint / WAPDA"), "118", Icons.electric_bolt, Colors.amber),
              _buildHelpTile(context, _t("خواتین ہیلپ لائن", "Women Helpline", "Women Helpline"), "1043", Icons.woman_rounded, Colors.pinkAccent),
              _buildHelpTile(context, _t("چائلڈ پروٹیکشن", "Child Protection", "Child Protection"), "1121", Icons.child_care_rounded, Colors.teal),

              const SizedBox(height: 30),
              Divider(color: _screenDark ? _screenBorder : _orange.withOpacity(0.35)),
              const SizedBox(height: 10),

              // Header for App-specific Support
              Text(
                _t("ایپ سپورٹ سے رابطہ کریں", "App Support se rabta karein", "Contact App Support"),
                style: TextStyle(color: (_screenDark ? Colors.white70 : Colors.black54), fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 15),

              _buildFeedbackTile(context),

              const SizedBox(height: 40),
            ],
          ),
        ],
      ),
    );
  }

  /// Feedback tile — opens an in-app bottom sheet form
  Widget _buildFeedbackTile(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: (_screenDark ? const Color(0xFF1E1E1E) : Colors.white),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _screenBorder),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.purpleAccent.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.bug_report, color: Colors.purpleAccent, size: 22),
        ),
        title: Text(
          _t("ایپ کی خرابی رپورٹ کریں", "App Bug Report Karein", "Report an App Bug"),
          style: TextStyle(
              color: (_screenDark ? Colors.white : const Color(0xFF111111)), fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          _t("اندرونی فیڈ بیک فارم", "Andar se feedback dein", "In-app feedback form"),
          style: TextStyle(color: (_screenDark ? Colors.white70 : Colors.black54), fontSize: 12),
        ),
        trailing: Icon(Icons.arrow_forward_ios_rounded,
            color: _screenDark ? Colors.white24 : _orange, size: 14),
        onTap: () => _showFeedbackSheet(context),
      ),
    );
  }

  void _showFeedbackSheet(BuildContext context) {
    final TextEditingController _desc = TextEditingController();
    String _selectedType = 'Bug';
    bool _submitting = false;
    bool _submitted = false;

    final List<Map<String, dynamic>> types = [
      {'label': _t('بگ / خرابی', 'Bug/Kharabi', 'Bug'), 'value': 'Bug', 'icon': Icons.bug_report, 'color': Colors.redAccent},
      {'label': _t('تجویز', 'Suggestion', 'Suggestion'), 'value': 'Suggestion', 'icon': Icons.lightbulb_outline, 'color': Colors.amberAccent},
      {'label': _t('سوال', 'Question', 'Question'), 'value': 'Question', 'icon': Icons.help_outline, 'color': Colors.blueAccent},
      {'label': _t('دیگر', 'Other', 'Other'), 'value': 'Other', 'icon': Icons.more_horiz, 'color': Colors.grey},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _screenDark ? const Color(0xFF1A1A1A) : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
          ),
          child: _submitted
              ? Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded,
                color: Colors.greenAccent, size: 54),
            const SizedBox(height: 16),
            Text(
              _t('شکریہ! آپ کا فیڈ بیک مل گیا ✅',
                  'Shukriya! Feedback mil gaya ✅',
                  'Thank you! Feedback received ✅'),
              style: TextStyle(color: (_screenDark ? Colors.white : const Color(0xFF111111)),
                  fontSize: 17, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              _t('ہم جلد آپ کا مسئلہ حل کریں گے۔',
                  'Hum jald masla theek karenge.',
                  'We will look into this shortly.'),
              style: TextStyle(color: (_screenDark ? Colors.white70 : Colors.black54), fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
          ])
              : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                    color: _screenDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(2)),
              )),
              const SizedBox(height: 18),
              Text(
                _t('فیڈ بیک / بگ رپورٹ', 'Feedback / Bug Report', 'Feedback / Bug Report'),
                style: TextStyle(color: (_screenDark ? Colors.white : const Color(0xFF111111)),
                    fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              // Type selector
              Wrap(spacing: 8, runSpacing: 8,
                children: types.map((t) {
                  final bool sel = _selectedType == t['value'];
                  final Color col = t['color'] as Color;
                  return GestureDetector(
                    onTap: () => setS(() => _selectedType = t['value']),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel
                            ? col.withValues(alpha: 0.18)
                            : (_screenDark ? const Color(0xFF252525) : Colors.white),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: sel ? col : (_screenDark ? Colors.white12 : _orange.withOpacity(0.35)),
                            width: sel ? 1.5 : 1),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(t['icon'] as IconData,
                            color: sel ? col : _screenTextMuted, size: 16),
                        const SizedBox(width: 6),
                        Text(t['label'],
                            style: TextStyle(
                                color: sel ? col : _screenTextSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              // Description field
              Container(
                decoration: BoxDecoration(
                  color: (_screenDark ? const Color(0xFF252525) : Colors.white),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.3)),
                ),
                child: TextField(
                  controller: _desc,
                  style: TextStyle(color: (_screenDark ? Colors.white : const Color(0xFF111111)), fontSize: 14),
                  maxLines: 4,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: _t(
                      'مسئلہ تفصیل سے بیان کریں...',
                      'Masla tafseel se bayan karein...',
                      'Describe the issue in detail...',
                    ),
                    hintStyle: TextStyle(
                        color: (_screenDark ? Colors.white38 : Colors.black38), fontSize: 13),
                    counterStyle: TextStyle(
                        color: (_screenDark ? Colors.white38 : Colors.black38), fontSize: 10),
                    contentPadding: const EdgeInsets.all(14),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setS(() {}),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity, height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _desc.text.trim().isNotEmpty
                        ? Colors.purpleAccent
                        : (_screenDark ? const Color(0xFF2A2A2A) : const Color(0xFFE0E0E0)),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: (_desc.text.trim().isEmpty || _submitting)
                      ? null
                      : () async {
                    setS(() => _submitting = true);
                    try {
                      final user = FirebaseAuth.instance.currentUser;
                      await FirebaseFirestore.instance
                          .collection('app_feedback')
                          .add({
                        'type': _selectedType,
                        'description': _desc.text.trim(),
                        'userId': user?.uid ?? 'anonymous',
                        'userEmail': user?.email ?? '',
                        'language': widget.language,
                        'timestamp': FieldValue.serverTimestamp(),
                        'status': 'new',
                      });
                      setS(() { _submitting = false; _submitted = true; });
                    } catch (e) {
                      setS(() => _submitting = false);
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                          content: Text(_t(
                            'خرابی ہوئی، دوبارہ کوشش کریں',
                            'Kharabi, dobara koshish karein',
                            'Something went wrong. Try again.',
                          )),
                          backgroundColor: Colors.redAccent,
                          behavior: SnackBarBehavior.floating,
                        ));
                      }
                    }
                  },
                  child: _submitting
                      ? const SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                      : Text(
                    _t('جمع کریں', 'Jama Karein', 'Submit Feedback'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Helper widget to build standard support tiles
  Widget _buildHelpTile(BuildContext context, String title, String subtitle, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: (_screenDark ? const Color(0xFF1E1E1E) : Colors.white),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _screenBorder),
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
          style: TextStyle(color: (_screenDark ? Colors.white : const Color(0xFF111111)), fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: (_screenDark ? Colors.white70 : Colors.black54), fontSize: 12),
        ),
        trailing: Icon(Icons.call_rounded, color: _screenDark ? Colors.white38 : _orange, size: 18),
        onTap: () => _launch(context, subtitle),
      ),
    );
  }
}