import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/transitions.dart';
import 'login_screen_booking.dart';

class SignupScreenBooking extends StatefulWidget {
  final String language;
  const SignupScreenBooking({super.key, required this.language});

  @override
  State<SignupScreenBooking> createState() => _SignupScreenBookingState();
}

class _SignupScreenBookingState extends State<SignupScreenBooking> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;
  bool _isLoading = false;

  // ── VALIDATION ───────────────────────────────────────────
  String? get _nameError {
    final text = _nameController.text.trim();
    if (text.isEmpty) return null;
    if (text.length < 3) {
      if (widget.language == "Urdu") return "نام کم از کم 3 حروف کا ہو";
      if (widget.language == "Roman Urdu") return "Naam kam az kam 3 characters ka ho";
      return "Name must be at least 3 characters";
    }
    return null;
  }

  String? get _emailError {
    final text = _emailController.text.trim().toLowerCase();
    if (text.isEmpty) return null;

    // Basic format check
    if (!RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$').hasMatch(text)) {
      if (widget.language == "Urdu") return "درست ای میل درج کریں";
      if (widget.language == "Roman Urdu") return "Sahi email darj karein";
      return "Invalid email address";
    }

    // Gmail Specific Check
    if (!text.endsWith('@gmail.com')) {
      if (widget.language == "Urdu") return "صرف Gmail اکاؤنٹ استعمال کریں";
      if (widget.language == "Roman Urdu") return "Sirf Gmail account istemal karein";
      return "Only @gmail.com is allowed";
    }
    return null;
  }

  String? get _phoneError {
    final text = _phoneController.text;
    if (text.isEmpty) return null;
    if (!RegExp(r'^03[0-9]{9}$').hasMatch(text)) {
      if (widget.language == "Urdu") return "درست فون نمبر (03xxxxxxxxx)";
      if (widget.language == "Roman Urdu") return "Sahi phone number (03xxxxxxxxx)";
      return "Invalid Phone (03xxxxxxxxx)";
    }
    return null;
  }

  String? get _passError {
    final text = _passController.text;
    if (text.isEmpty) return null;
    if (!RegExp(r'^(?=.*[A-Z])(?=.*[a-z])(?=.*[0-9])(?=.*[!@#\$&*~]).{8,}$').hasMatch(text)) {
      if (widget.language == "Urdu") return "کم از کم 8 حروف (A, a, 1, @)";
      if (widget.language == "Roman Urdu") return "Kam az kam 8 haroof (A, a, 1, @)";
      return "Min 8 chars: A, a, 1, @";
    }
    return null;
  }

  String? get _confirmPassError {
    if (_confirmPassController.text.isEmpty) return null;
    if (_passController.text != _confirmPassController.text) {
      if (widget.language == "Urdu") return "پاس ورڈ مطابقت نہیں رکھتے";
      if (widget.language == "Roman Urdu") return "Password match nahi kar rahe";
      return "Passwords don't match";
    }
    return null;
  }

  bool get _isFormValid =>
      _nameController.text.trim().isNotEmpty && _nameError == null &&
          _emailError == null && _emailController.text.isNotEmpty &&
          _phoneError == null && _phoneController.text.isNotEmpty &&
          _passError == null && _passController.text.isNotEmpty &&
          _confirmPassError == null && _confirmPassController.text.isNotEmpty;

  // ── FIREBASE SIGNUP LOGIC (Strict Verification) ──────────
  Future<void> _handleSignUp() async {
    if (!_isFormValid) return;
    setState(() => _isLoading = true);

    try {
      // 1. User Create Karein
      UserCredential cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );

      // 2. Verification Email Bhejein
      await cred.user!.sendEmailVerification();

      // 3. Name Update Karein
      await cred.user!.updateDisplayName(_nameController.text.trim());

      // 4. Firestore mein Data Save Karein
      await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'role': 'public_user',
        'uid': cred.user!.uid,
        'createdAt': FieldValue.serverTimestamp(),
        'isVerified': false,
      });

      // 5. Logout (Zaroori hai taake login screen par validation check ho sake)
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      // 6. Success SnackBar dikhayein
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.language == "Urdu"
                ? "✅ اکاؤنٹ بن گیا! براہ کرم اپنا ای میل (Inbox) چیک کریں اور لنک پر کلک کریں۔"
                : widget.language == "Roman Urdu"
                ? "✅ Account ban gaya! Inbox check karein aur link par click karke verify karein."
                : "✅ Account created! Please check your Gmail inbox and click the verification link.",
            style: const TextStyle(fontFamily: 'UrduFont'),
          ),
          backgroundColor: Colors.blue.shade800,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ),
      );

      // <--- YE WAHAN LIKHNA HAI JISKA AAPNE PUCHA HAI --->

      // 7. Login Screen par bhejna (2 seconds wait karne ke baad)
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        createSmoothRoute(LoginScreenBooking(language: widget.language)),
      );

    } on FirebaseAuthException catch (e) {
      _showError(_getSignupError(e.code));
    } catch (e) {
      _showError(
        widget.language == "Urdu"
            ? "کچھ غلط ہوا، دوبارہ کوشش کریں"
            : "Something went wrong. Please try again.",
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  String _getSignupError(String code) {
    final isUrdu = widget.language == "Urdu";
    final isRoman = widget.language == "Roman Urdu";

    switch (code) {
      case 'email-already-in-use':
        if (isUrdu) return "یہ ای میل پہلے سے رجسٹرڈ ہے";
        if (isRoman) return "Yeh email pehle se registered hai";
        return "This email is already registered.";
      case 'weak-password':
        if (isUrdu) return "پاس ورڈ بہت آسان ہے";
        if (isRoman) return "Password bohat aasan hai";
        return "Password is too weak.";
      case 'invalid-email':
        if (isUrdu) return "ای میل درست نہیں ہے";
        if (isRoman) return "Email sahi nahi hai";
        return "Invalid email address.";
      case 'network-request-failed':
        if (isUrdu) return "انٹرنیٹ کنکشن چیک کریں";
        if (isRoman) return "Internet connection check karein";
        return "No internet connection.";
      default:
        if (isUrdu) return "اکاؤنٹ نہیں بنا: $code";
        return "Signup failed: $code";
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ── TRANSLATIONS ─────────────────────────────────────
    String title = "Create Account";
    String subtitle = "Welcome to GoLahore Private Mode";
    String alreadyText = "Already have an account? ";
    String loginLink = "Login";
    String btnText = "CREATE PROFILE";
    String footerHint = "*Min 8 chars, Capital letter, number & special char (@, !, #…)";
    String nameLabel = "Full Name";
    String emailLabel = "Email Address";
    String phoneLabel = "Phone Number";
    String passLabel = "Password";
    String confirmLabel = "Confirm Password";

    if (widget.language == "Urdu") {
      title = "نیا اکاؤنٹ";
      subtitle = "GoLahore پرائیویٹ موڈ میں خوش آمدید";
      alreadyText = "پہلے سے اکاؤنٹ موجود ہے؟ ";
      loginLink = "لاگ ان";
      btnText = "پروفائل بنائیں";
      footerHint = "*کم از کم 8 حروف، بڑا حرف، نمبر اور علامت (@, !, #…)";
      nameLabel = "پورا نام";
      emailLabel = "ای میل ایڈریس";
      phoneLabel = "فون نمبر";
      passLabel = "پاس ورڈ";
      confirmLabel = "پاس ورڈ تصدیق";
    } else if (widget.language == "Roman Urdu") {
      title = "NAYA ACCOUNT";
      subtitle = "GoLahore Private Mode mein khush amdeed";
      alreadyText = "Pehle se account hai? ";
      loginLink = "Login";
      btnText = "PROFILE BANAYEIN";
      footerHint = "*8 haroof, Capital, number aur symbol (@, !, #…) zaroori.";
      nameLabel = "Poora Naam";
      emailLabel = "Email Address";
      phoneLabel = "Phone Number";
      passLabel = "Password";
      confirmLabel = "Password Confirm";
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background
          Positioned.fill(child: Image.asset('assets/mosque.jpg', fit: BoxFit.cover)),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.30),
                    Colors.black.withValues(alpha: 0.80),
                    Colors.black,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, top: 4),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                              Icon(Icons.lock_outline_rounded, color: Color(0xFFE28A2B), size: 14),
                              SizedBox(width: 6),
                              Text(
                                "GoLahore · Private Mode",
                                style: TextStyle(color: Color(0xFFE28A2B), fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(title, style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, height: 1.1)),
                        const SizedBox(height: 6),
                        Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15)),
                        const SizedBox(height: 32),

                        // Form Fields
                        _buildInput(nameLabel, "e.g. Ali Ahmed", _nameController, Icons.person_outline_rounded, false,
                            error: _nameError),
                        _buildInput(emailLabel, "example@gmail.com", _emailController, Icons.email_outlined, false,
                            error: _emailError, type: TextInputType.emailAddress),
                        _buildInput(phoneLabel, "03xxxxxxxxx", _phoneController, Icons.phone_android_outlined, false,
                            error: _phoneError, type: TextInputType.phone),
                        _buildInput(passLabel, "••••••••", _passController, Icons.lock_outline_rounded, true,
                            isHidden: _isPasswordHidden,
                            onToggle: () => setState(() => _isPasswordHidden = !_isPasswordHidden),
                            error: _passError),
                        _buildInput(confirmLabel, "••••••••", _confirmPassController, Icons.lock_reset_outlined, true,
                            isHidden: _isConfirmPasswordHidden,
                            onToggle: () => setState(() => _isConfirmPasswordHidden = !_isConfirmPasswordHidden),
                            error: _confirmPassError),

                        const SizedBox(height: 8),
                        Text(footerHint, style: const TextStyle(color: Color(0xFFE28A2B), fontSize: 11, fontWeight: FontWeight.bold)),

                        const SizedBox(height: 36),

                        // CREATE PROFILE Button
                        GestureDetector(
                          onTap: (_isFormValid && !_isLoading) ? _handleSignUp : null,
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
                                  ? [BoxShadow(color: const Color(0xFFE28A2B).withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8))]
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
                              btnText,
                              style: TextStyle(
                                color: _isFormValid ? Colors.white : Colors.white24,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        // Already have account link
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(alreadyText, style: const TextStyle(color: Colors.white60, fontSize: 14)),
                            GestureDetector(
                              onTap: () => Navigator.of(context).pushReplacement(
                                createSmoothRoute(LoginScreenBooking(language: widget.language)),
                              ),
                              child: Text(
                                loginLink,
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
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInput(
      String label,
      String hint,
      TextEditingController controller,
      IconData icon,
      bool isPass, {
        bool isHidden = false,
        VoidCallback? onToggle,
        String? error,
        TextInputType type = TextInputType.text,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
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
                    color: error != null ? Colors.redAccent.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.1),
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
      ),
    );
  }
}