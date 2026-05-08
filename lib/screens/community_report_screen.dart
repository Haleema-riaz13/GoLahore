import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CommunityReportScreen extends StatefulWidget {
  final String language;
  const CommunityReportScreen({super.key, this.language = "English"});

  @override
  State<CommunityReportScreen> createState() => _CommunityReportScreenState();
}

class _CommunityReportScreenState extends State<CommunityReportScreen>
    with SingleTickerProviderStateMixin {

  String  _selectedIssue = '';
  bool    _isSubmitting   = false;
  late TabController _tabCtrl;

  // ── Colors ──────────────────────────────────────────────────
  static const Color _orange  = Color(0xFFE28A2B);
  static const Color _darkBg  = Color(0xFF0D0D0D);
  static const Color _darkCard = Color(0xFF1A1A1A);

  // ── Issue categories ────────────────────────────────────────
  static const List<Map<String, dynamic>> _categories = [
    {'emoji': '⚠️', 'en': 'Road Blocked',    'ur': 'راستہ بند ہے',      'ro': 'Rasta band hai',      'icon': Icons.block_rounded,              'color': Color(0xFFE74C3C)},
    {'emoji': '🚗', 'en': 'Traffic Jam',      'ur': 'ٹریفک جام',         'ro': 'Traffic jam hai',     'icon': Icons.traffic_rounded,            'color': Color(0xFFE67E22)},
    {'emoji': '☁️', 'en': 'Bad Weather',      'ur': 'خراب موسم',          'ro': 'Mausam kharab hai',   'icon': Icons.cloud_rounded,              'color': Color(0xFF3498DB)},
    {'emoji': '⚙️', 'en': 'Service Issue',    'ur': 'سروس کا مسئلہ',     'ro': 'Service ka masla',    'icon': Icons.settings_rounded,           'color': Color(0xFF9B59B6)},
    {'emoji': '📍', 'en': 'New Bus Stop',      'ur': 'نیا بس سٹاپ',       'ro': 'Naya bus stop',       'icon': Icons.add_location_alt_rounded,   'color': Color(0xFF27AE60)},
    {'emoji': '🚌', 'en': 'Bus Not Running',   'ur': 'بس نہیں آ رہی',     'ro': 'Bus nahi aa rahi',    'icon': Icons.directions_bus_rounded,     'color': Color(0xFFE74C3C)},
    {'emoji': '💡', 'en': 'Safety Concern',    'ur': 'حفاظتی مسئلہ',      'ro': 'Safety ka masla',     'icon': Icons.security_rounded,           'color': Color(0xFFF39C12)},
    {'emoji': '🛣️', 'en': 'Road Damage',       'ur': 'سڑک خراب ہے',       'ro': 'Sadak kharab hai',    'icon': Icons.construction_rounded,       'color': Color(0xFF95A5A6)},
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  // ── Translation helper ──────────────────────────────────────
  String _t(String ur, String ro, String en) {
    final lang = widget.language.trim().toLowerCase();
    if (lang == 'urdu')       return ur;
    if (lang == 'roman urdu') return ro;
    return en;
  }

  String _catLabel(Map<String, dynamic> cat) =>
      _t(cat['ur'], cat['ro'], cat['en']);

  // ── Submit report to Firestore ──────────────────────────────
  Future<void> _submitReport() async {
    if (_selectedIssue.isEmpty) {
      _showSnack(_t('پہلے مسئلہ منتخب کریں', 'Pehle masla select karein', 'Please select an issue first'),
          Colors.orangeAccent);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;

      await FirebaseFirestore.instance.collection('community_reports').add({
        'issue':       _selectedIssue,
        'timestamp':   FieldValue.serverTimestamp(),
        'userId':      user?.uid ?? 'anonymous',
        'userName':    user?.displayName ?? 'Anonymous User',
        'userEmail':   user?.email ?? '',
        'language':    widget.language,
        'status':      'active',   // active | resolved
        'upvotes':     0,
        'verified':    false,
      });

      if (!mounted) return;
      _showSnack(
          _t('رپورٹ جمع ہوگئی! شکریہ ✅', 'Report jama ho gayi! Shukriya ✅',
              'Report submitted! Thank you ✅'),
          Colors.green);

      setState(() {
        _selectedIssue = '';
        _isSubmitting  = false;
      });

      // Switch to "All Reports" tab
      _tabCtrl.animateTo(1);

    } catch (e) {
      debugPrint('Submit error: $e');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showSnack(
          _t('خرابی ہوئی، دوبارہ کوشش کریں', 'Kharabi, dobara koshish karein',
              'Something went wrong. Try again.'),
          Colors.redAccent);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
    ));
  }

  // ── Upvote a report ─────────────────────────────────────────
  Future<void> _upvote(String docId, int currentCount) async {
    try {
      await FirebaseFirestore.instance
          .collection('community_reports').doc(docId)
          .update({'upvotes': currentCount + 1});
    } catch (e) {
      debugPrint('Upvote error: $e');
    }
  }

  // ==========================================================
  //  BUILD
  // ==========================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _darkBg,
      body: Stack(children: [
        // Background
        Positioned.fill(child: Opacity(
          opacity: 0.08,
          child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
        )),

        SafeArea(child: Column(children: [
          _buildHeader(),
          // Tabs
          Container(
            color: _darkCard,
            child: TabBar(
              controller: _tabCtrl,
              labelColor: _orange,
              unselectedLabelColor: Colors.white38,
              indicatorColor: _orange,
              indicatorWeight: 2.5,
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              tabs: [
                Tab(text: _t('رپورٹ کریں', 'Report Karein', 'Submit Report')),
                Tab(text: _t('تمام رپورٹس', 'Sab Reports', 'All Reports')),
              ],
            ),
          ),
          Expanded(child: TabBarView(
            controller: _tabCtrl,
            children: [
              _buildSubmitTab(),
              _buildAllReportsTab(),
            ],
          )),
        ])),
      ]),
    );
  }

  // ── Header ──────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFF141414),
        border: Border(bottom: BorderSide(color: Color(0xFF242424))),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2E2E2E)),
            ),
            child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t('کمیونٹی رپورٹس', 'Community Reports', 'Community Reports'),
              style: const TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          Text(_t('مسائل رپورٹ کریں اور دیکھیں', 'Masail report aur dekhein',
              'Report & view community issues'),
              style: const TextStyle(color: Color(0xFF555555), fontSize: 11)),
        ])),
        // Live indicator
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.green.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 6, height: 6,
              decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            const Text('LIVE', style: TextStyle(
                color: Colors.green, fontSize: 10, fontWeight: FontWeight.w800)),
          ]),
        ),
      ]),
    );
  }

  // ── TAB 1: Submit Report ────────────────────────────────────
  Widget _buildSubmitTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Instruction
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _orange.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _orange.withValues(alpha: 0.2)),
          ),
          child: Row(children: [
            const Icon(Icons.info_outline_rounded, color: _orange, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(
              _t('مسئلہ منتخب کریں اور جمع کریں تاکہ دوسرے مسافر فائدہ اٹھائیں',
                  'Masla select karein aur submit karein',
                  'Select an issue to help fellow commuters'),
              style: const TextStyle(color: _orange, fontSize: 12, height: 1.4),
            )),
          ]),
        ),
        const SizedBox(height: 20),

        // Category grid
        Text(_t('مسئلہ منتخب کریں', 'Masla Munthakhib Karein', 'Select Issue Type'),
            style: const TextStyle(
                color: Colors.white70, fontSize: 12,
                fontWeight: FontWeight.w600, letterSpacing: 0.5)),
        const SizedBox(height: 12),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.2,
          children: _categories.map((cat) {
            final label    = _catLabel(cat);
            final isSelected = _selectedIssue == label;
            final color    = cat['color'] as Color;
            return GestureDetector(
              onTap: () => setState(() => _selectedIssue = label),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? color.withValues(alpha: 0.2) : const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? color : const Color(0xFF2A2A2A),
                    width: isSelected ? 1.5 : 1,
                  ),
                  boxShadow: isSelected ? [BoxShadow(
                      color: color.withValues(alpha: 0.25),
                      blurRadius: 8)] : [],
                ),
                child: Row(children: [
                  Text(cat['emoji'] as String, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(label,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: isSelected ? color : Colors.white60,
                          fontSize: 11, fontWeight: FontWeight.w600))),
                  if (isSelected)
                    Icon(Icons.check_circle_rounded, color: color, size: 16),
                ]),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // Submit button
        SizedBox(
          width: double.infinity, height: 54,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _selectedIssue.isNotEmpty ? _orange : const Color(0xFF2A2A2A),
              foregroundColor: Colors.white,
              elevation: _selectedIssue.isNotEmpty ? 6 : 0,
              shadowColor: _orange.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: (_selectedIssue.isEmpty || _isSubmitting) ? null : _submitReport,
            child: _isSubmitting
                ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.send_rounded, size: 18),
              const SizedBox(width: 8),
              Text(_t('رپورٹ جمع کریں', 'Report Jama Karein', 'SUBMIT REPORT'),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ── TAB 2: All Reports (live from Firestore) ────────────────
  Widget _buildAllReportsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('community_reports')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        // Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 36, height: 36,
                child: CircularProgressIndicator(color: _orange, strokeWidth: 3)),
            SizedBox(height: 12),
            Text('Loading reports...', style: TextStyle(color: Color(0xFF555555))),
          ]));
        }

        // Error
        if (snapshot.hasError) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
            const SizedBox(height: 12),
            Text(_t('ڈیٹا لوڈ نہیں ہو سکا', 'Data load nahi hua', 'Could not load reports'),
                style: const TextStyle(color: Colors.redAccent)),
          ]));
        }

        final docs = snapshot.data?.docs ?? [];

        // Empty
        if (docs.isEmpty) {
          return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.campaign_rounded, color: Color(0xFF333333), size: 52),
            const SizedBox(height: 14),
            Text(_t('ابھی کوئی رپورٹ نہیں', 'Abhi koi report nahi',
                'No reports yet. Be the first!'),
                style: const TextStyle(color: Color(0xFF555555), fontSize: 14)),
          ]));
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final doc  = docs[i];
            final data = doc.data() as Map<String, dynamic>;
            return _buildReportCard(doc.id, data);
          },
        );
      },
    );
  }

  // ── Report card ─────────────────────────────────────────────
  Widget _buildReportCard(String docId, Map<String, dynamic> data) {
    final issue     = data['issue']    as String? ?? '';
    final userName  = data['userName'] as String? ?? 'Anonymous';
    final upvotes   = (data['upvotes'] as num?)?.toInt() ?? 0;
    final status    = data['status']   as String? ?? 'active';
    final timestamp = data['timestamp'] as Timestamp?;
    final isResolved = status == 'resolved';

    // Match category for color/icon
    final cat = _categories.firstWhere(
          (c) => (c['en'] as String) == issue ||
          (c['ur'] as String) == issue ||
          (c['ro'] as String) == issue,
      orElse: () => _categories[0],
    );
    final color = cat['color'] as Color;

    // Format time
    String timeStr = '';
    if (timestamp != null) {
      final dt   = timestamp.toDate();
      final now  = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1)       timeStr = 'Just now';
      else if (diff.inMinutes < 60) timeStr = '${diff.inMinutes}m ago';
      else if (diff.inHours < 24)   timeStr = '${diff.inHours}h ago';
      else                          timeStr = '${diff.inDays}d ago';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isResolved ? Colors.green.withValues(alpha: 0.3) : color.withValues(alpha: 0.25),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Top row
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(cat['icon'] as IconData, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(issue, style: TextStyle(
                color: color, fontSize: 13, fontWeight: FontWeight.w700)),
            Text(userName, style: const TextStyle(
                color: Color(0xFF555555), fontSize: 11)),
          ])),
          if (isResolved)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(_t('حل ہو گیا', 'Hal ho gaya', 'Resolved'),
                  style: const TextStyle(
                      color: Colors.green, fontSize: 9, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: 10),

        // Bottom row
        Row(children: [
          Icon(Icons.access_time_rounded, color: const Color(0xFF444444), size: 12),
          const SizedBox(width: 4),
          Text(timeStr, style: const TextStyle(color: Color(0xFF444444), fontSize: 11)),
          const Spacer(),
          // Upvote button
          GestureDetector(
            onTap: () => _upvote(docId, upvotes),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _orange.withValues(alpha: 0.25)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.thumb_up_rounded, color: _orange, size: 12),
                const SizedBox(width: 5),
                Text('$upvotes', style: const TextStyle(
                    color: _orange, fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}