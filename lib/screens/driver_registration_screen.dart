import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/transitions.dart';
import 'registration_pending_screen.dart';

// =========================================================
// SCREEN 3: DRIVER REGISTRATION FORM
// Flow: → Uploads photos to Firebase Storage
//       → Updates Firestore doc (status: 'pending')
//       → Navigates to RegistrationPendingScreen
//
// FIREBASE STORAGE STRUCTURE:
//   drivers/{uid}/profile.jpg
//   drivers/{uid}/cnic.jpg
//   drivers/{uid}/license.jpg
//
// FIRESTORE: collection('drivers').doc(uid)
//   name, phone, licenseNo, profileUrl, cnicUrl,
//   licenseUrl, status: 'pending', updatedAt
// =========================================================
class DriverRegistrationFormScreen extends StatefulWidget {
  final String language;
  final String vehicleType;
  final String driverUid;

  const DriverRegistrationFormScreen({
    super.key,
    required this.language,
    required this.vehicleType,
    required this.driverUid,
  });

  @override
  State<DriverRegistrationFormScreen> createState() => _DriverRegistrationFormScreenState();
}

class _DriverRegistrationFormScreenState extends State<DriverRegistrationFormScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _licenseController = TextEditingController();

  File? _profilePhoto;
  File? _cnicPhoto;
  File? _licensePhoto;

  bool _isLoading = false;
  String _uploadStatus = '';
  double _uploadProgress = 0;
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title': 'ذاتی معلومات',
        'subtitle': 'مرحلہ 2 از 2 — اپنی تفصیلات درج کریں',
        'nameLabel': 'پورا نام',
        'phoneLabel': 'فون نمبر',
        'licenseLabel': 'لائسنس نمبر',
        'profilePhoto': 'پروفائل فوٹو',
        'cnicPhoto': 'شناختی کارڈ کی تصویر',
        'licensePhoto': 'ڈرائیونگ لائسنس',
        'btnNext': 'رجسٹریشن مکمل کریں',
        'fieldsErr': 'تمام خانے پُر کریں',
        'photoErr': 'تمام تصاویر ضروری ہیں',
        'genericErr': 'کچھ غلط ہوا، دوبارہ کوشش کریں',
        'uploadingProfile': 'پروفائل فوٹو اپلوڈ ہو رہی ہے...',
        'uploadingCnic': 'شناختی کارڈ اپلوڈ ہو رہا ہے...',
        'uploadingLicense': 'لائسنس اپلوڈ ہو رہا ہے...',
        'saving': 'معلومات محفوظ ہو رہی ہیں...',
        'tapToUpload': 'اپلوڈ کریں',
        'uploaded': 'اپلوڈ ہو گیا ✓',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title': 'Zati Malumat',
        'subtitle': 'Step 2 of 2 — Apni details darj karein',
        'nameLabel': 'Poora Naam',
        'phoneLabel': 'Phone Number',
        'licenseLabel': 'License Number',
        'profilePhoto': 'Profile Photo',
        'cnicPhoto': 'CNIC ki Photo',
        'licensePhoto': 'Driving License',
        'btnNext': 'REGISTRATION MUKAMMAL KAREIN',
        'fieldsErr': 'Tamam khaane bhar dein',
        'photoErr': 'Tamam photos zaroori hain',
        'genericErr': 'Kuch galat hua, dobara koshish karein',
        'uploadingProfile': 'Profile photo upload ho rahi hai...',
        'uploadingCnic': 'CNIC upload ho raha hai...',
        'uploadingLicense': 'License upload ho raha hai...',
        'saving': 'Malumat save ho rahi hai...',
        'tapToUpload': 'Upload karein',
        'uploaded': 'Upload ho gaya ✓',
      };
    }
    return {
      'title': 'Personal Details',
      'subtitle': 'Step 2 of 2 — Tell us about yourself',
      'nameLabel': 'Full Name',
      'phoneLabel': 'Phone Number',
      'licenseLabel': 'License Number',
      'profilePhoto': 'Profile Photo',
      'cnicPhoto': 'CNIC Photo',
      'licensePhoto': 'Driving License Photo',
      'btnNext': 'COMPLETE REGISTRATION',
      'fieldsErr': 'Please fill in all fields',
      'photoErr': 'All photos are required',
      'genericErr': 'Something went wrong. Please try again',
      'uploadingProfile': 'Uploading profile photo...',
      'uploadingCnic': 'Uploading CNIC...',
      'uploadingLicense': 'Uploading license...',
      'saving': 'Saving your details...',
      'tapToUpload': 'Tap to upload',
      'uploaded': 'Uploaded ✓',
    };
  }

  // ── VALIDATION ───────────────────────────────────────────
  bool get _isFormValid =>
      _nameController.text.trim().isNotEmpty &&
          _phoneController.text.trim().isNotEmpty &&
          _licenseController.text.trim().isNotEmpty &&
          _profilePhoto != null &&
          _cnicPhoto != null &&
          _licensePhoto != null;

  // ── IMAGE PICKER ──────────────────────────────────────────
  Future<void> _pickImage(String type) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (picked == null) return;

      setState(() {
        switch (type) {
          case 'profile': _profilePhoto = File(picked.path); break;
          case 'cnic':    _cnicPhoto = File(picked.path);    break;
          case 'license': _licensePhoto = File(picked.path); break;
        }
      });
    } catch (e) {
      _showError(_t['genericErr']!);
    }
  }

  // ── FIREBASE UPLOAD + SAVE ────────────────────────────────
  Future<void> _handleSubmit() async {
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _licenseController.text.trim().isEmpty) {
      _showError(_t['fieldsErr']!);
      return;
    }
    if (_profilePhoto == null || _cnicPhoto == null || _licensePhoto == null) {
      _showError(_t['photoErr']!);
      return;
    }

    setState(() {
      _isLoading = true;
      _uploadProgress = 0;
      _uploadStatus = _t['uploadingProfile']!;
    });

    try {
      // ── STEP 1: Upload Profile Photo ──────────────────────
      final String profileUrl = await _uploadToStorage(
        file: _profilePhoto!,
        fileName: 'profile.jpg',
      );
      setState(() { _uploadProgress = 0.33; _uploadStatus = _t['uploadingCnic']!; });

      // ── STEP 2: Upload CNIC Photo ─────────────────────────
      final String cnicUrl = await _uploadToStorage(
        file: _cnicPhoto!,
        fileName: 'cnic.jpg',
      );
      setState(() { _uploadProgress = 0.66; _uploadStatus = _t['uploadingLicense']!; });

      // ── STEP 3: Upload License Photo ──────────────────────
      final String licenseUrl = await _uploadToStorage(
        file: _licensePhoto!,
        fileName: 'license.jpg',
      );
      setState(() { _uploadProgress = 0.85; _uploadStatus = _t['saving']!; });

      // ── STEP 4: Firestore Update ──────────────────────────
      // Structure: drivers/{uid} — complete profile data
      await FirebaseFirestore.instance
          .collection('drivers')
          .doc(widget.driverUid)
          .update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'licenseNo': _licenseController.text.trim(),
        'profileUrl': profileUrl,     // Firebase Storage URL
        'cnicUrl': cnicUrl,           // Firebase Storage URL
        'licenseUrl': licenseUrl,     // Firebase Storage URL
        'status': 'pending',          // ✅ Admin approval baaki hai
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      setState(() => _uploadProgress = 1.0);
      await Future.delayed(const Duration(milliseconds: 300));

      if (!mounted) return;

      // ── STEP 5: Navigate to Pending Screen ───────────────
      Navigator.pushReplacement(
        context,
        createSmoothRoute(RegistrationPendingScreen(language: widget.language)),
      );

    } on FirebaseException catch (e) {
      _showError('${_t['genericErr']!}: ${e.message ?? ''}');
    } catch (e) {
      _showError(_t['genericErr']!);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── STORAGE UPLOAD HELPER ─────────────────────────────────
  // Path: drivers/{driverUid}/{fileName}
  Future<String> _uploadToStorage({
    required File file,
    required String fileName,
  }) async {
    final Reference ref = FirebaseStorage.instance
        .ref()
        .child('drivers')
        .child(widget.driverUid)
        .child(fileName);

    final UploadTask task = ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    // Optional: Track upload progress
    task.snapshotEvents.listen((TaskSnapshot snapshot) {
      // Progress tracking (0.0 to 1.0)
      // final progress = snapshot.bytesTransferred / snapshot.totalBytes;
    });

    await task;
    return await ref.getDownloadURL();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.redAccent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── BUILD ─────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background
          Positioned.fill(
            child: Opacity(
              opacity: 0.15,
              child: Image.asset(
                'assets/mosque.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0D0D0D)),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _buildHeader(),
                  const SizedBox(height: 28),

                  // Profile Photo (center)
                  Center(child: _buildProfilePhotoWidget()),
                  const SizedBox(height: 30),

                  // Form Fields
                  _buildLabel(_t['nameLabel']!),
                  _buildTextField(
                    controller: _nameController,
                    hint: 'Ali Ahmed',
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 18),

                  _buildLabel(_t['phoneLabel']!),
                  _buildTextField(
                    controller: _phoneController,
                    hint: '03xxxxxxxxx',
                    icon: Icons.phone_android,
                    type: TextInputType.phone,
                  ),
                  const SizedBox(height: 18),

                  _buildLabel(_t['licenseLabel']!),
                  _buildTextField(
                    controller: _licenseController,
                    hint: 'XYZ-12345',
                    icon: Icons.badge_outlined,
                  ),

                  const SizedBox(height: 28),

                  // Document Upload Section
                  _buildSectionTitle('Documents'),
                  const SizedBox(height: 14),
                  _buildUploadTile(
                    label: _t['cnicPhoto']!,
                    icon: Icons.assignment_ind_outlined,
                    file: _cnicPhoto,
                    onTap: () => _pickImage('cnic'),
                    accentColor: const Color(0xFF4A90E2),
                  ),
                  const SizedBox(height: 12),
                  _buildUploadTile(
                    label: _t['licensePhoto']!,
                    icon: Icons.drive_eta_outlined,
                    file: _licensePhoto,
                    onTap: () => _pickImage('license'),
                    accentColor: const Color(0xFF27AE60),
                  ),

                  const SizedBox(height: 36),
                  _buildSubmitButton(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),

          // Loading Overlay
          if (_isLoading) _buildLoadingOverlay(),
        ],
      ),
    );
  }

  // ── UI COMPONENTS ────────────────────────────────────────

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Step indicator dots
            _buildStepDot(1, false),
            Container(width: 30, height: 2, margin: const EdgeInsets.symmetric(horizontal: 4), color: const Color(0xFFE28A2B)),
            _buildStepDot(2, true),
            const SizedBox(width: 12),
            Text(
              '${_t['title']!.contains('Step') ? '' : 'Step 2 of 2'}',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          _t['title']!,
          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(_t['subtitle']!, style: const TextStyle(color: Colors.white54, fontSize: 13)),
      ],
    );
  }

  Widget _buildStepDot(int step, bool active) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? const Color(0xFFE28A2B) : Colors.white12,
        border: Border.all(color: active ? const Color(0xFFE28A2B) : Colors.white24),
      ),
      child: Center(
        child: Text('$step', style: TextStyle(color: active ? Colors.white : Colors.white38, fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(width: 12),
        Expanded(child: Container(height: 1, color: Colors.white12)),
      ],
    );
  }

  Widget _buildProfilePhotoWidget() {
    return GestureDetector(
      onTap: () => _pickImage('profile'),
      child: Stack(
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.08),
              border: Border.all(
                color: _profilePhoto != null
                    ? const Color(0xFFE28A2B)
                    : Colors.white24,
                width: _profilePhoto != null ? 2.5 : 1.5,
              ),
            ),
            child: ClipOval(
              child: _profilePhoto != null
                  ? Image.file(_profilePhoto!, fit: BoxFit.cover)
                  : const Icon(Icons.person, size: 50, color: Colors.white24),
            ),
          ),
          Positioned(
            bottom: 2,
            right: 2,
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFE28A2B),
              ),
              child: const Icon(Icons.camera_alt_rounded, size: 17, color: Colors.white),
            ),
          ),
          if (_profilePhoto != null)
            Positioned(
              top: 2,
              right: 2,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.green),
                child: const Icon(Icons.check, size: 12, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUploadTile({
    required String label,
    required IconData icon,
    required File? file,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    final bool isDone = file != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDone ? accentColor.withOpacity(0.08) : Colors.white.withOpacity(0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDone ? accentColor.withOpacity(0.5) : Colors.white12,
            width: isDone ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDone ? accentColor.withOpacity(0.15) : Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: isDone ? accentColor : Colors.white38, size: 22),
            ),
            const SizedBox(width: 14),

            // Labels
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: isDone ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isDone ? _t['uploaded']! : _t['tapToUpload']!,
                    style: TextStyle(
                      color: isDone ? accentColor : Colors.white30,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Status icon
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: isDone
                  ? Icon(Icons.check_circle_rounded, color: accentColor, size: 26, key: const ValueKey('done'))
                  : Icon(Icons.cloud_upload_outlined, color: Colors.white24, size: 24, key: const ValueKey('upload')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    final bool enabled = _isFormValid && !_isLoading;
    return GestureDetector(
      onTap: enabled ? _handleSubmit : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: enabled
              ? const LinearGradient(colors: [Color(0xFFF5A623), Color(0xFFD4781A)])
              : null,
          color: enabled ? null : Colors.white10,
          boxShadow: enabled
              ? [BoxShadow(color: const Color(0xFFE28A2B).withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 8))]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          _t['btnNext']!,
          style: TextStyle(
            color: enabled ? Colors.white : Colors.white38,
            fontWeight: FontWeight.bold,
            fontSize: 14,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.85),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 40),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white12),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 30)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Progress Circle
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        value: _uploadProgress > 0 ? _uploadProgress : null,
                        color: const Color(0xFFE28A2B),
                        backgroundColor: Colors.white12,
                        strokeWidth: 4,
                      ),
                    ),
                    if (_uploadProgress > 0)
                      Text(
                        '${(_uploadProgress * 100).toInt()}%',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  _uploadStatus,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  'Please don\'t close the app',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
  );

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType type = TextInputType.text,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: TextField(
        controller: controller,
        keyboardType: type,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: const Color(0xFFE28A2B), size: 20),
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        ),
      ),
    );
  }
}