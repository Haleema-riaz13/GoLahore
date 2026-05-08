import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/transitions.dart';
import 'private_transport_booking_screen.dart';
import 'signup_screen_booking.dart';
import 'forgot_password_screen.dart';

class LoginScreenBooking extends StatefulWidget {
  final String language;
  const LoginScreenBooking({super.key, required this.language});

  @override
  State<LoginScreenBooking> createState() => _LoginScreenBookingState();
}

class _LoginScreenBookingState extends State<LoginScreenBooking> {
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isLoading = false;

  // ── VALIDATION ───────────────────────────────────────────
  String? get _emailError {
    final text = _userController.text;
    if (text.isEmpty) return null;
    if (!RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$').hasMatch(text)) {
      return widget.language == "Urdu"
          ? "ای میل درست نہیں ہے"
          : widget.language == "Roman Urdu"
          ? "Email sahi nahi hai"
          : "Invalid email address";
    }
    return null;
  }

  bool get _isFormValid =>
      _emailError == null &&
          _userController.text.isNotEmpty &&
          _passController.text.isNotEmpty;

  // ── FIREBASE LOGIN LOGIC ─────────────────────────────────
  Future<void> _handleLogin() async {
    if (!_isFormValid) return;
    setState(() => _isLoading = true);

    try {
      // 1. Firebase Auth se sign in
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _userController.text.trim(),
        password: _passController.text.trim(),
      );

      // 2. Firestore se user ka role check karna
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .get();

      if (!mounted) return;

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>?;
        final String role = data?['role'] ?? '';

        if (role == 'public_user') {
          // ✅ Sahi role — Private Transport Booking Screen par bhejna
          Navigator.pushReplacement(
            context,
            createSmoothRoute(PrivateTransportBookingScreen(language: widget.language)),
          );
        } else {
          // ❌ Role match nahi kiya — sign out aur error dikhana
          await FirebaseAuth.instance.signOut();
          _showError(
            widget.language == "Urdu"
                ? "آپ اس موڈ کے لیے رجسٹرڈ نہیں ہیں"
                : widget.language == "Roman Urdu"
                ? "Aap is mode ke liye registered nahi hain"
                : "You are not registered for this mode.",
          );
        }
      } else {
        // Firestore doc nahi mila — safety fallback: sign out
        await FirebaseAuth.instance.signOut();
        _showError(
          widget.language == "Urdu"
              ? "اکاؤنٹ ڈیٹا نہیں ملا، دوبارہ سائن اپ کریں"
              : "Account data not found. Please sign up again.",
        );
      }
    } on FirebaseAuthException catch (e) {
      _showError(_getErrorMessage(e.code));
    } on FirebaseException catch (e) {
      // Firestore specific error (e.g. permission-denied, unavailable)
      debugPrint('🔴 Firestore Error: ${e.code} — ${e.message}');
      if (e.code == 'permission-denied') {
        _showError(
          widget.language == "Urdu"
              ? "ڈیٹا تک رسائی نہیں — Firestore Rules چیک کریں"
              : "Data access denied. Check Firestore Rules.",
        );
      } else if (e.code == 'unavailable') {
        _showError(
          widget.language == "Urdu"
              ? "انٹرنیٹ کنکشن چیک کریں"
              : "No internet connection.",
        );
      } else {
        _showError("Firestore error: ${e.code}");
      }
    } catch (e) {
      // Show exact error in debug — remove this in production
      debugPrint('🔴 Unknown Login Error: $e');
      _showError("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── ALL FIREBASE ERROR CODES ─────────────────────────────
  String _getErrorMessage(String code) {
    final isUrdu = widget.language == "Urdu";
    final isRoman = widget.language == "Roman Urdu";

    switch (code) {
      case 'user-not-found':
        if (isUrdu) return "یہ اکاؤنٹ موجود نہیں ہے";
        if (isRoman) return "Yeh account mojood nahi hai";
        return "No account found with this email.";

      case 'wrong-password':
        if (isUrdu) return "پاس ورڈ غلط ہے";
        if (isRoman) return "Password galat hai";
        return "Incorrect password.";

    // Firebase v9+ combined error code
      case 'invalid-credential':
        if (isUrdu) return "ای میل یا پاس ورڈ غلط ہے";
        if (isRoman) return "Email ya password galat hai";
        return "Invalid email or password.";

      case 'invalid-email':
        if (isUrdu) return "ای میل درست نہیں ہے";
        if (isRoman) return "Email sahi nahi hai";
        return "Invalid email address.";

      case 'user-disabled':
        if (isUrdu) return "یہ اکاؤنٹ بند کر دیا گیا ہے";
        if (isRoman) return "Yeh account band kar diya gaya hai";
        return "This account has been disabled.";

      case 'too-many-requests':
        if (isUrdu) return "بہت زیادہ کوششیں، کچھ دیر بعد کوشش کریں";
        if (isRoman) return "Bohat zyada koshishein, thodi dair baad try karein";
        return "Too many attempts. Please try again later.";

      case 'network-request-failed':
        if (isUrdu) return "انٹرنیٹ کنکشن چیک کریں";
        if (isRoman) return "Internet connection check karein";
        return "No internet connection.";

      default:
        if (isUrdu) return "لاگ ان ناکام رہا";
        if (isRoman) return "Login nakaam raha";
        return "Login failed. Please try again.";
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Image
          Positioned.fill(
            child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover),
          ),

          // Gradient Overlay
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.black.withValues(alpha: 0.75),
                    Colors.black.withValues(alpha: 0.97),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(height: 24),

                  // Private Mode Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE28A2B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE28A2B).withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_person_rounded, color: Color(0xFFE28A2B), size: 14),
                        SizedBox(width: 6),
                        Text(
                          "GoLahore · Private Mode",
                          style: TextStyle(color: Color(0xFFE28A2B), fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Heading
                  Text(
                    widget.language == "Urdu"
                        ? "خوش آمدید!"
                        : widget.language == "Roman Urdu"
                        ? "Khush Amdeed!"
                        : "Welcome Back!",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.language == "Urdu"
                        ? "اپنا بکنگ پروفائل لاگ ان کریں"
                        : widget.language == "Roman Urdu"
                        ? "Apna booking profile login karein"
                        : "Login to manage your private bookings.",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15),
                  ),

                  const SizedBox(height: 44),

                  // Email Input
                  _buildInput(
                    label: widget.language == "Urdu"
                        ? "ای میل ایڈریس"
                        : widget.language == "Roman Urdu"
                        ? "Email Address"
                        : "Email Address",
                    hint: "example@email.com",
                    controller: _userController,
                    icon: Icons.email_rounded,
                    error: _emailError,
                    type: TextInputType.emailAddress,
                  ),

                  const SizedBox(height: 20),

                  // Password Input
                  _buildInput(
                    label: widget.language == "Urdu"
                        ? "پاس ورڈ"
                        : widget.language == "Roman Urdu"
                        ? "Password"
                        : "Password",
                    hint: "••••••••",
                    controller: _passController,
                    icon: Icons.lock_person_rounded,
                    isPass: true,
                    isHidden: _isPasswordHidden,
                    onToggle: () => setState(() => _isPasswordHidden = !_isPasswordHidden),
                  ),

                  // Forgot Password
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        createSmoothRoute(ForgotPasswordScreen(language: widget.language)),
                      ),
                      child: Text(
                        widget.language == "Urdu"
                            ? "پاس ورڈ بھول گئے؟"
                            : widget.language == "Roman Urdu"
                            ? "Password bhool gaye?"
                            : "Forgot Password?",
                        style: const TextStyle(
                          color: Color(0xFFE28A2B),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // SIGN IN Button
                  GestureDetector(
                    onTap: (_isFormValid && !_isLoading) ? _handleLogin : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: double.infinity,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          colors: _isFormValid
                              ? [const Color(0xFFF5A623), const Color(0xFFE28A2B)]
                              : [Colors.white10, Colors.white10],
                        ),
                        boxShadow: _isFormValid
                            ? [
                          BoxShadow(
                            color: const Color(0xFFE28A2B).withValues(alpha: 0.4),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          )
                        ]
                            : [],
                      ),
                      alignment: Alignment.center,
                      child: _isLoading
                          ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                      )
                          : Text(
                        widget.language == "Urdu"
                            ? "لاگ ان"
                            : widget.language == "Roman Urdu"
                            ? "LOGIN"
                            : "SIGN IN",
                        style: TextStyle(
                          color: _isFormValid ? Colors.white : Colors.white24,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Sign Up Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.language == "Urdu"
                            ? "نیا اکاؤنٹ نہیں ہے؟ "
                            : widget.language == "Roman Urdu"
                            ? "Naya account nahi hai? "
                            : "New to GoLahore? ",
                        style: const TextStyle(color: Colors.white60, fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          createSmoothRoute(SignupScreenBooking(language: widget.language)),
                        ),
                        child: Text(
                          widget.language == "Urdu"
                              ? "اکاؤنٹ بنائیں"
                              : widget.language == "Roman Urdu"
                              ? "Account banayein"
                              : "Create Account",
                          style: const TextStyle(
                            color: Color(0xFFE28A2B),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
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

  Widget _buildInput({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool isPass = false,
    bool isHidden = false,
    VoidCallback? onToggle,
    String? error,
    TextInputType type = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: error != null
                      ? Colors.redAccent.withValues(alpha: 0.6)
                      : Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: TextField(
                controller: controller,
                obscureText: isPass ? isHidden : false,
                keyboardType: type,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  prefixIcon: Icon(icon, color: const Color(0xFFE28A2B), size: 20),
                  hintText: hint,
                  hintStyle: const TextStyle(color: Colors.white24, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  suffixIcon: isPass
                      ? IconButton(
                    icon: Icon(
                      isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      color: Colors.white38,
                      size: 20,
                    ),
                    onPressed: onToggle,
                  )
                      : null,
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ),
      ],
    );
  }
}