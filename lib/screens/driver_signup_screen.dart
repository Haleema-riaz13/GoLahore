import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/transitions.dart';
import 'driver_login_screen.dart';

// =========================================================
// SCREEN 2: DRIVER SIGNUP
// Flow: → Creates Firebase Auth user → Saves initial Firestore doc
//       → Shows verification email success message
//       → Navigates to DriverLoginScreen (driver login karega
//         aur uske baad registration form complete karega)
// =========================================================
class DriverSignupScreen extends StatefulWidget {
  final String language;
  final String vehicleType;
  const DriverSignupScreen({
    super.key,
    required this.language,
    required this.vehicleType,
  });

  @override
  State<DriverSignupScreen> createState() => _DriverSignupScreenState();
}

class _DriverSignupScreenState extends State<DriverSignupScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _isPassHidden = true;
  bool _isConfirmPassHidden = true;
  bool _isLoading = false;
  bool _isSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title': 'نیا اکاؤنٹ',
        'subtitle': 'گو لاہور ڈرائیور پارٹنر بنیں',
        'emailLabel': 'ای میل ایڈریس',
        'passLabel': 'پاس ورڈ',
        'confirmLabel': 'پاس ورڈ کی تصدیق',
        'btnText': 'اگلا مرحلہ',
        'loginText': 'پہلے سے اکاؤنٹ ہے؟ ',
        'loginLink': 'لاگ ان کریں',
        'hint': '*کم از کم 8 حروف، بڑا حرف اور نمبر ضروری ہے',
        'emailErr': 'درست ای میل درج کریں',
        'passErr': 'پاس ورڈ کم از کم 8 حروف کا ہو',
        'matchErr': 'پاس ورڈ مطابقت نہیں رکھتے',
        'existsErr': 'یہ ای میل پہلے سے موجود ہے',
        'genericErr': 'کچھ غلط ہوا، دوبارہ کوشش کریں',
        'step': 'مرحلہ 1 از 2',
        'successMsg': 'اکاؤنٹ بن گیا! براہ کرم اپنا ای میل (Inbox) چیک کریں اور لنک پر کلک کریں۔',
        'mailFailMsg': 'اکاؤنٹ بن گیا، لیکن تصدیقی ای میل بھیجنے میں مسئلہ ہوا۔ لاگ ان کرکے دوبارہ بھیجیں۔',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title': 'NAYA ACCOUNT',
        'subtitle': 'GoLahore driver partner banayein',
        'emailLabel': 'Email Address',
        'passLabel': 'Password',
        'confirmLabel': 'Password Confirm',
        'btnText': 'AGLA MARHALA',
        'loginText': 'Pehle se account hai? ',
        'loginLink': 'Login karein',
        'hint': '*8 haroof, Capital aur number zaroori hai',
        'emailErr': 'Durust email darj karein',
        'passErr': 'Password kam az kam 8 haroof ka ho',
        'matchErr': 'Password match nahi kar rahe',
        'existsErr': 'Email pehle se registered hai',
        'genericErr': 'Kuch galat hua, dobara koshish karein',
        'step': 'Step 1 of 2',
        'successMsg': 'Account ban gaya! Inbox check karein aur email verify karein.',
        'mailFailMsg': 'Account ban gaya, lekin verification email bhejne mein masla hua. Login karke dobara bhejein.',
      };
    }
    return {
      'title': 'Create Account',
      'subtitle': 'Become a GoLahore driver partner',
      'emailLabel': 'Email Address',
      'passLabel': 'Password',
      'confirmLabel': 'Confirm Password',
      'btnText': 'NEXT STEP',
      'loginText': 'Already have an account? ',
      'loginLink': 'Login here',
      'hint': '*Min 8 chars with capital letter & number',
      'emailErr': 'Enter a valid email address',
      'passErr': 'Password must be at least 8 characters',
      'matchErr': 'Passwords do not match',
      'existsErr': 'Email already in use',
      'genericErr': 'Something went wrong. Please try again',
      'step': 'Step 1 of 2',
      'successMsg': 'Account created! Please check your gmail inbox and verify.',
      'mailFailMsg': 'Account created, but the verification email failed to send. Please login and resend it.',
    };
  }

  // ── VALIDATION ───────────────────────────────────────────
  String? get _emailError {
    final t = _emailController.text.trim().toLowerCase();
    if (t.isEmpty) return null;
    if (!RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$').hasMatch(t)) return _t['emailErr'];
    if (!t.endsWith('@gmail.com')) {
      if (widget.language == "Urdu") return "صرف Gmail اکاؤنٹ استعمال کریں";
      if (widget.language == "Roman Urdu") return "Sirf Gmail account istemal karein";
      return "Only @gmail.com is allowed";
    }
    return null;
  }

  String? get _passError {
    final p = _passController.text;
    if (p.isEmpty) return null;
    if (p.length < 8) return _t['passErr'];
    return null;
  }

  String? get _confirmError {
    final c = _confirmPassController.text;
    if (c.isEmpty) return null;
    if (c != _passController.text) return _t['matchErr'];
    return null;
  }

  bool get _isFormValid =>
      _emailError == null &&
          _passError == null &&
          _confirmError == null &&
          _emailController.text.isNotEmpty &&
          _passController.text.length >= 8 &&
          _passController.text == _confirmPassController.text;

  // ── FIREBASE SIGNUP HANDLER ──────────────────────────────
  Future<void> _handleSignup() async {
    if (!_isFormValid) return;
    setState(() { _isLoading = true; _isSuccess = false; });

    try {
      // 1. Firebase Auth – create user
      final UserCredential cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );

      final String uid = cred.user!.uid;

      // 1b. Verification email bhejein — taake account ki email active/verified ho
      // Isay alag try-catch mein rakha hai taake agar Firebase email bhejne mein
      // fail ho (rate-limit / network) to hamein pata chal jaye, warna pehle
      // ye chup chaap fail ho jata tha aur success msg phir bhi show ho jata tha.
      bool emailSent = true;
      try {
        await cred.user!.sendEmailVerification();
      } catch (e) {
        emailSent = false;
        debugPrint('⚠️ sendEmailVerification FAILED for $uid: $e');
      }

      // 2. Firestore – initial doc with 'incomplete' status
      // Status 'incomplete' = account bana gaya, registration baaki hai
      await FirebaseFirestore.instance.collection('drivers').doc(uid).set({
        'uid': uid,
        'email': _emailController.text.trim(),
        'role': 'driver',
        'vehicleType': widget.vehicleType,
        'status': 'incomplete',  // Will change to 'pending' after full registration
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      // 3. LOGOUT KARDEIN — taake driver pehle apna email verify kare
      // aur phir khud login kare (auto-login se bachne ke liye)
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;
      setState(() { _isLoading = false; _isSuccess = true; });

      // Success message dikhayein — agar mail fail hui to alag warning dein
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            emailSent ? _t['successMsg']! : _t['mailFailMsg']!,
            style: const TextStyle(fontFamily: 'UrduFont'),
          ),
          backgroundColor: emailSent ? Colors.blueAccent : Colors.orangeAccent,
          duration: const Duration(seconds: 6),
          behavior: SnackBarBehavior.floating,
        ),
      );

      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return;

      // 4. ✅ CORRECT FLOW: Signup → Driver Login Screen (registration screen par direct NAHI jana)
      Navigator.pushReplacement(
        context,
        createSmoothRoute(DriverLoginScreen(language: widget.language)),
      );

    } on FirebaseAuthException catch (e) {
      _showError(e.code == 'email-already-in-use' ? _t['existsErr']! : _t['genericErr']!);
    } catch (e) {
      _showError(_t['genericErr']!);
    } finally {
      if (mounted && !_isSuccess) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.redAccent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background
          Positioned.fill(
            child: Opacity(
              opacity: 0.12,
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

                  // Back button
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                  ),

                  const SizedBox(height: 16),

                  // Step indicator
                  _buildStepIndicator(),

                  const SizedBox(height: 24),

                  // Title
                  Text(
                    _t['title']!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _t['subtitle']!,
                    style: const TextStyle(color: Colors.white54, fontSize: 15),
                  ),

                  // Vehicle type badge
                  const SizedBox(height: 12),
                  _buildVehicleBadge(),

                  const SizedBox(height: 36),

                  // Email Field
                  _buildLabel(_t['emailLabel']!),
                  _buildField(
                    controller: _emailController,
                    hint: 'driver@gmail.com',
                    icon: Icons.email_outlined,
                    error: _emailError,
                  ),

                  const SizedBox(height: 20),

                  // Password Field
                  _buildLabel(_t['passLabel']!),
                  _buildField(
                    controller: _passController,
                    hint: '••••••••',
                    icon: Icons.lock_outline,
                    isPass: true,
                    isHidden: _isPassHidden,
                    onToggle: () => setState(() => _isPassHidden = !_isPassHidden),
                    error: _passError,
                  ),

                  const SizedBox(height: 20),

                  // Confirm Password Field
                  _buildLabel(_t['confirmLabel']!),
                  _buildField(
                    controller: _confirmPassController,
                    hint: '••••••••',
                    icon: Icons.lock_reset,
                    isPass: true,
                    isHidden: _isConfirmPassHidden,
                    onToggle: () => setState(() => _isConfirmPassHidden = !_isConfirmPassHidden),
                    error: _confirmError,
                  ),

                  const SizedBox(height: 12),
                  Text(
                    _t['hint']!,
                    style: const TextStyle(
                      color: Color(0xFFE28A2B),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 36),

                  // Signup Button
                  _buildSignupButton(),

                  const SizedBox(height: 28),

                  // Login Link
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_t['loginText']!, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                        GestureDetector(
                          onTap: () => Navigator.pushReplacement(
                            context,
                            createSmoothRoute(DriverLoginScreen(language: widget.language)),
                          ),
                          child: Text(
                            _t['loginLink']!,
                            style: const TextStyle(
                              color: Color(0xFFE28A2B),
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── UI COMPONENTS ────────────────────────────────────────

  Widget _buildStepIndicator() {
    return Row(
      children: [
        _buildStepDot(1, true),
        _buildStepLine(false),
        _buildStepDot(2, false),
        const SizedBox(width: 12),
        Text(
          _t['step']!,
          style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildStepDot(int step, bool active) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? const Color(0xFFE28A2B) : Colors.white12,
        border: Border.all(
          color: active ? const Color(0xFFE28A2B) : Colors.white24,
        ),
      ),
      child: Center(
        child: Text(
          '$step',
          style: TextStyle(
            color: active ? Colors.white : Colors.white38,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildStepLine(bool active) {
    return Container(
      width: 30,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: active ? const Color(0xFFE28A2B) : Colors.white12,
    );
  }

  Widget _buildVehicleBadge() {
    final Map<String, IconData> icons = {
      'Car': Icons.directions_car_filled_rounded,
      'Motorcycle': Icons.motorcycle_rounded,
      'Rickshaw': Icons.electric_rickshaw_rounded,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icons[widget.vehicleType] ?? Icons.directions_car_filled_rounded,
            color: const Color(0xFFE28A2B),
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            widget.vehicleType,
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool isPass = false,
    bool isHidden = false,
    VoidCallback? onToggle,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: error != null ? Colors.redAccent.withOpacity(0.7) : Colors.white12,
              width: error != null ? 1.5 : 1,
            ),
          ),
          child: TextField(
            controller: controller,
            obscureText: isPass ? isHidden : false,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFFE28A2B), size: 20),
              suffixIcon: isPass
                  ? IconButton(
                icon: Icon(
                  isHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Colors.white38,
                  size: 20,
                ),
                onPressed: onToggle,
              )
                  : null,
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 14),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 8),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent, size: 13),
                const SizedBox(width: 4),
                Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSignupButton() {
    final bool enabled = _isFormValid && !_isLoading && !_isSuccess;
    return GestureDetector(
      onTap: enabled ? _handleSignup : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: _isSuccess
              ? const LinearGradient(colors: [Color(0xFF27AE60), Color(0xFF2ECC71)])
              : (enabled
              ? const LinearGradient(colors: [Color(0xFFF5A623), Color(0xFFD4781A)])
              : null),
          color: (enabled || _isSuccess) ? null : Colors.white10,
          boxShadow: enabled
              ? [BoxShadow(color: const Color(0xFFE28A2B).withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 8))]
              : (_isSuccess
              ? [BoxShadow(color: const Color(0xFF27AE60).withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 8))]
              : null),
        ),
        alignment: Alignment.center,
        child: _isLoading
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
        )
            : _isSuccess
            ? const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 28)
            : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _t['btnText']!,
              style: TextStyle(
                color: enabled ? Colors.white : Colors.white38,
                fontWeight: FontWeight.bold,
                fontSize: 15,
                letterSpacing: 1.2,
              ),
            ),
            if (enabled) ...[
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
  );
}