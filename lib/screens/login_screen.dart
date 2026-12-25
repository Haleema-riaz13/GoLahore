import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/transitions.dart';
import 'signup_screen.dart';
import 'search_routes_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  final String language;
  const LoginScreen({super.key, this.language = "English"});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  bool _isPasswordHidden = true;
  bool _isLoading        = false;
  bool _rememberMe       = false;

  static const String _prefEmail    = 'saved_email';
  static const String _prefPassword = 'saved_password';
  static const String _prefRemember = 'remember_me';

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool(_prefRemember) ?? false;
    if (remember) {
      final email = prefs.getString(_prefEmail) ?? '';
      final pass  = prefs.getString(_prefPassword) ?? '';
      if (email.isNotEmpty) {
        setState(() {
          _rememberMe = true;
          _userController.text = email;
          _passController.text = pass;
        });
      }
    }
  }

  Future<void> _saveOrClearCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setString(_prefEmail,    _userController.text.trim());
      await prefs.setString(_prefPassword, _passController.text.trim());
      await prefs.setBool(_prefRemember,   true);
    } else {
      await prefs.remove(_prefEmail);
      await prefs.remove(_prefPassword);
      await prefs.setBool(_prefRemember, false);
    }
  }

  // ── LOGIN (Strict Verification) ───────────────────────────
  Future<void> _handleLogin() async {
    if (!_isFormValid) return;
    setState(() => _isLoading = true);

    try {
      // 1. Firebase se login ki koshish karein
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email:    _userController.text.trim(),
        password: _passController.text.trim(),
      );

      User? user = userCredential.user;

      
      if (user != null && !user.emailVerified) {
        await FirebaseAuth.instance.signOut();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            widget.language == "Urdu"
                ? "آپ کا ای میل ویریفائیڈ نہیں ہے۔ براہ کرم اپنے ان باکس میں لنک چیک کریں۔"
                : "Your email is not verified. Please check your inbox.",
            style: const TextStyle(fontFamily: 'UrduFont'),
          ),
          backgroundColor: Colors.orange.shade900,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ));

        setState(() => _isLoading = false);
        return; // ❗ Ye line ensure karti hai ke dashboard par navigation na ho
      }
      // 3. Agar Verified hai, tab hi aage jayega
      await _saveOrClearCredentials();
      _navigateToHome();

    } on FirebaseAuthException catch (e) {
      debugPrint("Auth Error: ${e.code}");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_getErrorMessage(e.code),
            style: const TextStyle(fontFamily: 'UrduFont')),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── ERROR MESSAGES ─────────────────────────────────────────
  String _getErrorMessage(String code) {
    final lang = widget.language;
    switch (code) {
      case 'user-not-found':
        if (lang == "Urdu")       return "اس ای میل کا کوئی اکاؤنٹ نہیں ہے";
        if (lang == "Roman Urdu") return "Is email ka koi account nahi hai";
        return "No account found for this email.";
      case 'wrong-password':
      case 'invalid-credential':
        if (lang == "Urdu")       return "پاس ورڈ غلط ہے";
        if (lang == "Roman Urdu") return "Password galat hai";
        return "Incorrect password.";
      case 'user-disabled':
        if (lang == "Urdu")       return "یہ اکاؤنٹ بند کر دیا گیا ہے";
        if (lang == "Roman Urdu") return "Ye account band kar diya gaya hai";
        return "This account has been disabled.";
      case 'too-many-requests':
        if (lang == "Urdu")       return "بہت زیادہ کوششیں، تھوڑی دیر بعد آزمائیں";
        if (lang == "Roman Urdu") return "Bahut zyada koshishein, thodi der baad azmayen";
        return "Too many attempts. Try again later.";
      case 'network-request-failed':
        if (lang == "Urdu")       return "انٹرنیٹ کا مسئلہ ہے";
        if (lang == "Roman Urdu") return "Internet ka masla hai";
        return "Network error. Check your internet.";
      default:
        if (lang == "Urdu")       return "لاگ ان ناکام رہا، دوبارہ کوشش کریں";
        if (lang == "Roman Urdu") return "Login nakaam raha, dobara koshish karein";
        return "Login failed. Please try again.";
    }
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      createSmoothRoute(SearchRoutesScreen(language: widget.language)),
    );
  }

  // ── VALIDATION ─────────────────────────────────────────────
  String? get _userError {    final text = _userController.text.trim().toLowerCase(); // trim aur lowercase zaroori hai
  if (text.isEmpty) return null;

  // 1. Basic Format Check
  final emailRegex = RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$');
  if (!emailRegex.hasMatch(text)) {
    if (widget.language == "Urdu")       return "ای میل درست نہیں ہے";
    if (widget.language == "Roman Urdu") return "Email durust nahi hai";
    return "Invalid email address";
  }

  // 2. ⭐ Gmail Only Check (Ye line add karein)
  if (!text.endsWith('@gmail.com')) {
    if (widget.language == "Urdu")       return "صرف Gmail اکاؤنٹ استعمال کریں";
    if (widget.language == "Roman Urdu") return "Sirf Gmail account istemal karein";
    return "Only @gmail.com is allowed";
  }

  return null;
  }

  String? get _passError {
    final text = _passController.text;
    if (text.isEmpty) return null;
    if (text.length < 8) {
      if (widget.language == "Urdu")       return "کم از کم 8 حروف درکار ہیں";
      if (widget.language == "Roman Urdu") return "Kam az kam 8 characters chahiye";
      return "Minimum 8 characters required";
    }
    return null;
  }

  bool get _isFormValid =>
      _userError == null &&
          _passError == null &&
          _userController.text.isNotEmpty &&
          _passController.text.isNotEmpty;

  // ── LOCALIZATION ───────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title':      'خوش آمدید!',
        'subtitle':   'اپنا اکاؤنٹ لاگ ان کریں',
        'emailLabel': 'ای میل ایڈریس',
        'passLabel':  'محفوظ پاس ورڈ',
        'forgotPass': 'پاس ورڈ بھول گئے؟',
        'rememberMe': 'مجھے یاد رکھیں',
        'signIn':     'لاگ ان',
        'footerText': 'نیا اکاؤنٹ نہیں ہے؟ ',
        'createAcc':  'اکاؤنٹ بنائیں',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title':      'Khush Amdeed!',
        'subtitle':   'Apna account login karein',
        'emailLabel': 'Email Address',
        'passLabel':  'Mehfooz Password',
        'forgotPass': 'Password bhool gaye?',
        'rememberMe': 'Mujhe yaad rakhein',
        'signIn':     'LOGIN KAREIN',
        'footerText': 'Naye hain? ',
        'createAcc':  'Account banayein',
      };
    }
    return {
      'title':      'Welcome Back!',
      'subtitle':   'Login to continue your journey',
      'emailLabel': 'Email Address',
      'passLabel':  'Password',
      'forgotPass': 'Forgot Password?',
      'rememberMe': 'Remember Me',
      'signIn':     'SIGN IN',
      'footerText': 'New to GoLahore? ',
      'createAcc':  'Create Account',
    };
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  // ── BUILD ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        // Background image
        Positioned.fill(child: Image.asset(
          'assets/mosque.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(color: const Color(0xFF0A0A0A)),
        )),

        // Gradient overlay  ← ✅ withOpacity → withValues
        Positioned.fill(child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end:   Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.35),
                Colors.black.withValues(alpha: 0.75),
                Colors.black.withValues(alpha: 0.97),
              ],
            ),
          ),
        )),

        // Content
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),

                // Back button
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                ),

                const SizedBox(height: 24),

                // GoLahore badge  ← ✅ withOpacity → withValues
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color:  const Color(0xFFE28A2B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE28A2B).withValues(alpha: 0.3)),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.directions_bus_rounded, color: Color(0xFFE28A2B), size: 14),
                    SizedBox(width: 6),
                    Text("GoLahore · Public Mode",
                        style: TextStyle(color: Color(0xFFE28A2B), fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),

                const SizedBox(height: 16),

                // Title
                Text(t['title']!,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 38,
                        fontWeight: FontWeight.w900, height: 1.1)),
                const SizedBox(height: 8),

                // Subtitle  ← ✅ withOpacity → withValues
                Text(t['subtitle']!,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55), fontSize: 15)),

                const SizedBox(height: 44),

                // Email field
                _labeledInput(
                  label:      t['emailLabel']!,
                  hint:       "example@email.com",
                  controller: _userController,
                  icon:       Icons.email_rounded,
                  error:      _userError,
                  type:       TextInputType.emailAddress,
                ),

                const SizedBox(height: 20),

                // Password field
                _labeledInput(
                  label:      t['passLabel']!,
                  hint:       "••••••••",
                  controller: _passController,
                  icon:       Icons.lock_person_rounded,
                  isPass:     true,
                  isHidden:   _isPasswordHidden,
                  onToggle:   () => setState(() => _isPasswordHidden = !_isPasswordHidden),
                  error:      _passError,
                ),

                const SizedBox(height: 8),

                // Remember Me + Forgot password row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Remember Me checkbox
                    GestureDetector(
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 20, height: 20,
                          decoration: BoxDecoration(
                            color: _rememberMe
                                ? const Color(0xFFE28A2B)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: _rememberMe
                                  ? const Color(0xFFE28A2B)
                                  : Colors.white30,
                              width: 1.5,
                            ),
                          ),
                          child: _rememberMe
                              ? const Icon(Icons.check_rounded,
                              color: Colors.white, size: 13)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          t['rememberMe']!,
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 13),
                        ),
                      ]),
                    ),
                    // Forgot password
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                          createSmoothRoute(ForgotPasswordScreen(language: widget.language))),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text(t['forgotPass']!,
                          style: const TextStyle(
                              color: Color(0xFFE28A2B),
                              fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Sign In button  ← ✅ withOpacity → withValues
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
                          ? [BoxShadow(
                          color:  const Color(0xFFE28A2B).withValues(alpha: 0.4),
                          blurRadius: 24, offset: const Offset(0, 8))]
                          : [],
                    ),
                    alignment: Alignment.center,
                    child: _isLoading
                        ? const SizedBox(width: 24, height: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                        : Text(t['signIn']!,
                        style: TextStyle(
                            color: _isFormValid ? Colors.white : Colors.white24,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5)),
                  ),
                ),

                const SizedBox(height: 48),

                // Footer
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(t['footerText']!,
                      style: const TextStyle(color: Colors.white60, fontSize: 14)),
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                        createSmoothRoute(SignUpScreen(language: widget.language))),
                    child: Text(t['createAcc']!,
                        style: const TextStyle(
                            color: Color(0xFFE28A2B),
                            fontWeight: FontWeight.bold, fontSize: 14,
                            decoration: TextDecoration.underline,
                            decorationColor: Color(0xFFE28A2B))),
                  ),
                ]),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  // ── INPUT FIELD WIDGET  ← ✅ all withOpacity replaced ──────
  Widget _labeledInput({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    bool isPass       = false,
    bool isHidden     = false,
    VoidCallback? onToggle,
    String? error,
    TextInputType type = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white70, fontSize: 13,
                fontWeight: FontWeight.w600, letterSpacing: 0.3)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color:  Colors.white.withValues(alpha: 0.07),   // ✅
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: error != null
                      ? Colors.redAccent.withValues(alpha: 0.6)   // ✅
                      : Colors.white.withValues(alpha: 0.1),      // ✅
                ),
              ),
              child: TextField(
                controller:    controller,
                obscureText:   isPass ? isHidden : false,
                keyboardType:  type,
                onChanged:     (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  prefixIcon: Icon(icon, color: const Color(0xFFE28A2B), size: 20),
                  hintText:   hint,
                  hintStyle:  const TextStyle(color: Colors.white24, fontSize: 14),
                  border:     InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  suffixIcon: isPass
                      ? IconButton(
                    icon: Icon(
                      isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      color: Colors.white38, size: 20,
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
            child: Row(children: [
              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 13),
              const SizedBox(width: 4),
              Text(error, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ]),
          ),
      ],
    );
  }
}