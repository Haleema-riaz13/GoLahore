import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/transitions.dart';
import 'login_screen.dart';

class SignUpScreen extends StatefulWidget {
  final String language;
  const SignUpScreen({super.key, this.language = "English"});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final TextEditingController _nameController        = TextEditingController();
  final TextEditingController _emailController       = TextEditingController();
  final TextEditingController _phoneController       = TextEditingController();
  final TextEditingController _passController        = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _isPasswordHidden        = true;
  bool _isConfirmPasswordHidden = true;
  bool _isLoading               = false;
  bool _isSuccess               = false;

  // -------------------------------------------------------
  //  SIGNUP LOGIC
  // -------------------------------------------------------
  Future<void> _handleSignUp() async {
    if (!_isFormValid) return;
    setState(() { _isLoading = true; _isSuccess = false; });

    try {
      // 1. Firebase account create karein
      final UserCredential cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email:    _emailController.text.trim(),
        password: _passController.text.trim(),
      )
          .timeout(const Duration(seconds: 20));

      // 2. Send verification email immediately
      await cred.user!.sendEmailVerification();

      // 3. Firestore mein data save karein
      await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'name':      _nameController.text.trim(),
        'email':     _emailController.text.trim(),
        'phone':     _phoneController.text.trim(),
        'role':      'public_user',
        'createdAt': FieldValue.serverTimestamp(),
        'uid':       cred.user!.uid,
        'isVerified': false, // Initial state
      })
          .timeout(const Duration(seconds: 20));

      // 4. LOGOUT KARDEIN (Bohat zaroori hai)
      // Firebase signup ke baad auto-login kar deta hai, humein ise rokna hai
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;
      setState(() { _isLoading = false; _isSuccess = true; });

      // Success Message dikhayein
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              widget.language == "Urdu"
                  ? "اکاؤنٹ بن گیا! براہ کرم اپنا ای میل (Inbox) چیک کریں اور لنک پر کلک کریں۔"
                  : widget.language == "Roman Urdu"
                  ? "Account ban gaya! Inbox check karein aur email verify karein."
                  : "Account created! Please check your gmail inbox and verify.",
              style: const TextStyle(fontFamily: 'UrduFont')
          ),
          backgroundColor: Colors.blueAccent,
          duration: const Duration(seconds: 6),
          behavior: SnackBarBehavior.floating,
        ),
      );

      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return;

      // Login screen par wapas bhej dein
      Navigator.of(context).pushReplacement(
        createSmoothRoute(LoginScreen(language: widget.language)),
      );

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_getAuthError(e.code), style: const TextStyle(fontFamily: 'UrduFont')),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t['genericError']!),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // -------------------------------------------------------
  //  AUTH ERROR MESSAGES — All 3 languages
  // -------------------------------------------------------
  String _getAuthError(String code) {
    final lang = widget.language;
    switch (code) {
      case 'email-already-in-use':
        if (lang == "Urdu")       return "یہ ای میل پہلے سے رجسٹرڈ ہے";
        if (lang == "Roman Urdu") return "Ye email pehle se registered hai";
        return "This email is already in use.";
      case 'weak-password':
        if (lang == "Urdu")       return "پاس ورڈ بہت کمزور ہے";
        if (lang == "Roman Urdu") return "Password bahut kamzor hai";
        return "Password is too weak.";
      case 'invalid-email':
        if (lang == "Urdu")       return "ای میل کا فارمیٹ درست نہیں";
        if (lang == "Roman Urdu") return "Email ka format durust nahi";
        return "Invalid email format.";
      case 'network-request-failed':
        if (lang == "Urdu")       return "انٹرنیٹ کا مسئلہ ہے";
        if (lang == "Roman Urdu") return "Internet ka masla hai";
        return "Network error. Check your internet.";
      default:
        if (lang == "Urdu")       return "اکاؤنٹ نہیں بن سکا، دوبارہ کوشش کریں";
        if (lang == "Roman Urdu") return "Account nahi ban saka, dobara koshish karein";
        return "Signup failed. Please try again.";
    }
  }

  // -------------------------------------------------------
  //  VALIDATION — All 3 languages
  // -------------------------------------------------------
  String? get _nameError {
    final t = _nameController.text.trim();
    if (t.isEmpty) return null;
    if (t.length < 3) {
      if (widget.language == "Urdu")       return "نام کم از کم 3 حروف کا ہو";
      if (widget.language == "Roman Urdu") return "Naam kam az kam 3 characters ka ho";
      return "Name must be at least 3 characters";
    }
    return null;
  }

  String? get _emailError {
    final t = _emailController.text.trim().toLowerCase();
    if (t.isEmpty) return null;

    // Basic Email Format Check
    if (!RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$').hasMatch(t)) {
      if (widget.language == "Urdu")       return "درست ای میل درج کریں";
      if (widget.language == "Roman Urdu") return "Durust email darj karein";
      return "Invalid email address";
    }

    // Gmail Specific Check (Strictly Gmail)
  //  if (!t.endsWith('@gmail.com')) {
    //  if (widget.language == "Urdu")       return "صرف Gmail اکاؤنٹ استعمال کریں";
      //if (widget.language == "Roman Urdu") return "Sirf Gmail account istemal karein";
     // return "Only Gmail accounts are allowed";
   // }

    return null;
  }

  String? get _phoneError {
    final t = _phoneController.text.trim();
    if (t.isEmpty) return null;
    if (t.length != 11 || !t.startsWith("03")) {
      if (widget.language == "Urdu")       return "03 سے شروع کریں (11 ہندسے)";
      if (widget.language == "Roman Urdu") return "03 se shuru karein (11 digits)";
      return "Must start with 03 (11 digits)";
    }
    return null;
  }

  String? get _passError {
    final t = _passController.text;
    if (t.isEmpty) return null;
    if (t.length < 8) {
      if (widget.language == "Urdu")       return "کم از کم 8 حروف درکار ہیں";
      if (widget.language == "Roman Urdu") return "Kam az kam 8 characters chahiye";
      return "Minimum 8 characters required";
    }
    return null;
  }

  String? get _confirmPassError {
    final t = _confirmPassController.text;
    if (t.isEmpty) return null;
    if (t != _passController.text) {
      if (widget.language == "Urdu")       return "پاس ورڈ مطابقت نہیں رکھتے";
      if (widget.language == "Roman Urdu") return "Passwords match nahi kar rahe";
      return "Passwords do not match";
    }
    return null;
  }

  bool get _isFormValid =>
      _nameController.text.trim().isNotEmpty  && _nameError == null &&
          _emailController.text.trim().isNotEmpty && _emailError == null &&
          _phoneController.text.trim().isNotEmpty && _phoneError == null &&
          _passController.text.isNotEmpty         && _passError == null &&
          _confirmPassController.text.isNotEmpty  && _confirmPassError == null;

  // -------------------------------------------------------
  //  LOCALIZATION
  // -------------------------------------------------------
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title':        'نیا اکاؤنٹ',
        'subtitle':     'GoLahore میں خوش آمدید',
        'nameLbl':      'پورا نام',
        'emailLbl':     'ای میل ایڈریس',
        'phoneLbl':     'فون نمبر',
        'passLbl':      'پاس ورڈ',
        'confirmLbl':   'پاس ورڈ تصدیق',
        'btnText':      'پروفائل بنائیں',
        'alreadyText':  'پہلے سے اکاؤنٹ ہے؟ ',
        'loginLink':    'لاگ ان',
        'successMsg':   'اکاؤنٹ بن گیا! لاگ ان ہو رہے ہیں...',
        'genericError': 'کچھ غلط ہو گیا، دوبارہ کوشش کریں',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title':        'Naya Account',
        'subtitle':     'GoLahore mein khush amdeed',
        'nameLbl':      'Poora Naam',
        'emailLbl':     'Email Address',
        'phoneLbl':     'Phone Number',
        'passLbl':      'Password',
        'confirmLbl':   'Password Confirm',
        'btnText':      'PROFILE BANAYEIN',
        'alreadyText':  'Pehle se account hai? ',
        'loginLink':    'Login',
        'successMsg':   'Account ban gaya! Login ho raha hai...',
        'genericError': 'Kuch galat ho gaya, dobara koshish karein',
      };
    }
    return {
      'title':        'Create Account',
      'subtitle':     'Welcome to GoLahore',
      'nameLbl':      'Full Name',
      'emailLbl':     'Email Address',
      'phoneLbl':     'Phone Number',
      'passLbl':      'Password',
      'confirmLbl':   'Confirm Password',
      'btnText':      'CREATE PROFILE',
      'alreadyText':  'Already have an account? ',
      'loginLink':    'Login',
      'successMsg':   'Account created! Redirecting to login...',
      'genericError': 'Something went wrong, please try again',
    };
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

  // -------------------------------------------------------
  //  BUILD
  // -------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final t = _t;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background
          Positioned.fill(
            child: Image.asset(
              'assets/mosque.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0A0A0A)),
            ),
          ),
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

          // Content
          SafeArea(
            child: Column(
              children: [
                // Back button row
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, top: 8),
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
                        const SizedBox(height: 4),

                        // Badge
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
                              Icon(Icons.directions_bus_rounded, color: Color(0xFFE28A2B), size: 14),
                              SizedBox(width: 6),
                              Text(
                                "GoLahore · Public Mode",
                                style: TextStyle(color: Color(0xFFE28A2B), fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        Text(
                          t['title']!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t['subtitle']!,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15),
                        ),

                        const SizedBox(height: 32),

                        _buildInput(t['nameLbl']!,    "e.g. Ali Ahmed",    _nameController,        Icons.person_outline,       error: _nameError),
                        _buildInput(t['emailLbl']!,   "example@gmail.com", _emailController,       Icons.email_outlined,       error: _emailError, type: TextInputType.emailAddress),
                        _buildInput(t['phoneLbl']!,   "03xxxxxxxxx",       _phoneController,       Icons.phone_android_outlined, error: _phoneError, type: TextInputType.phone),
                        _buildInput(t['passLbl']!,    "••••••••",          _passController,        Icons.lock_outline,
                          isPass: true, isHidden: _isPasswordHidden,
                          onToggle: () => setState(() => _isPasswordHidden = !_isPasswordHidden),
                          error: _passError,
                        ),
                        _buildInput(t['confirmLbl']!, "••••••••",          _confirmPassController, Icons.lock_reset_outlined,
                          isPass: true, isHidden: _isConfirmPasswordHidden,
                          onToggle: () => setState(() => _isConfirmPasswordHidden = !_isConfirmPasswordHidden),
                          error: _confirmPassError,
                        ),

                        const SizedBox(height: 8),

                        // Submit Button
                        GestureDetector(
                          onTap: (_isFormValid && !_isLoading && !_isSuccess) ? _handleSignUp : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: double.infinity,
                            height: 58,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                colors: _isSuccess
                                    ? [const Color(0xFF27AE60), const Color(0xFF2ECC71)]
                                    : (_isFormValid
                                    ? [const Color(0xFFF5A623), const Color(0xFFE28A2B)]
                                    : [Colors.white10, Colors.white10]),
                              ),
                              boxShadow: (_isFormValid && !_isLoading && !_isSuccess)
                                  ? [BoxShadow(color: const Color(0xFFE28A2B).withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8))]
                                  : (_isSuccess
                                  ? [BoxShadow(color: const Color(0xFF27AE60).withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8))]
                                  : []),
                            ),
                            alignment: Alignment.center,
                            child: _isLoading
                                ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                : _isSuccess
                                ? const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 28)
                                : Text(
                              t['btnText']!,
                              style: TextStyle(
                                color: _isFormValid ? Colors.white : Colors.white24,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        // Footer
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t['alreadyText']!, style: const TextStyle(color: Colors.white60, fontSize: 14)),
                            GestureDetector(
                              onTap: () => Navigator.of(context).pushReplacement(
                                createSmoothRoute(LoginScreen(language: widget.language)),
                              ),
                              child: Text(
                                t['loginLink']!,
                                style: const TextStyle(
                                  color: Color(0xFFE28A2B),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  decoration: TextDecoration.underline,
                                  decorationColor: Color(0xFFE28A2B),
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
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------
  //  INPUT WIDGET — Matches Login Screen style
  // -------------------------------------------------------
  Widget _buildInput(
      String label,
      String hint,
      TextEditingController controller,
      IconData icon, {
        bool isPass = false,
        bool isHidden = false,
        VoidCallback? onToggle,
        String? error,
        TextInputType type = TextInputType.text,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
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
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 13),
                const SizedBox(width: 4),
                Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}