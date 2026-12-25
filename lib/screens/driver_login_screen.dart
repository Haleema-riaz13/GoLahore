import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/transitions.dart';
import 'driver_dashboard.dart';
import 'driver_registration_screen.dart';
import 'registration_pending_screen.dart';
import 'choose_vehicle_screen.dart';
import 'forgot_password_screen.dart';

// =========================================================
// SCREEN 4: DRIVER LOGIN with Remember Me
// =========================================================
class DriverLoginScreen extends StatefulWidget {
  final String language;
  const DriverLoginScreen({super.key, this.language = "English"});

  @override
  State<DriverLoginScreen> createState() => _DriverLoginScreenState();
}

class _DriverLoginScreenState extends State<DriverLoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  bool _isPassHidden = true;
  bool _isLoading = false;
  bool _rememberMe = false;          // ← new

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  // ── Load saved credentials ─────────────────────────────
  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('driver_remember_email');
    final savedPass = prefs.getString('driver_remember_password');
    final savedFlag = prefs.getBool('driver_remember_me') ?? false;

    setState(() {
      _rememberMe = savedFlag;
      if (savedFlag && savedEmail != null) {
        _emailController.text = savedEmail;
        _passController.text = savedPass ?? '';
      }
    });
  }

  // ── Save or clear credentials ─────────────────────────
  Future<void> _saveCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      await prefs.setString('driver_remember_email', _emailController.text.trim());
      await prefs.setString('driver_remember_password', _passController.text.trim());
      await prefs.setBool('driver_remember_me', true);
    } else {
      await prefs.remove('driver_remember_email');
      await prefs.remove('driver_remember_password');
      await prefs.setBool('driver_remember_me', false);
    }
  }

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'title': 'ڈرائیور لاگ ان',
        'subtitle': 'اپنے گو لاہور ڈرائیور اکاؤنٹ میں داخل ہوں',
        'emailLabel': 'ای میل ایڈریس',
        'passLabel': 'پاس ورڈ',
        'btnText': 'لاگ ان',
        'noAccount': 'نیا ڈرائیور؟ ',
        'register': 'رجسٹر کریں',
        'emailErr': 'درست ای میل درج کریں',
        'notDriver': 'یہ ڈرائیور اکاؤنٹ نہیں ہے',
        'notFound': 'اکاؤنٹ موجود نہیں',
        'wrongPass': 'پاس ورڈ غلط ہے',
        'genericErr': 'کچھ غلط ہوا، دوبارہ کوشش کریں',
        'forgotPass': 'پاس ورڈ بھول گئے؟',
        'resetSent': 'ری سیٹ لنک بھیج دیا گیا',
        'rememberMe': 'مجھے یاد رکھیں',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'title': 'Driver Login',
        'subtitle': 'Apne GoLahore driver account mein dakhil hon',
        'emailLabel': 'Email Address',
        'passLabel': 'Password',
        'btnText': 'LOGIN',
        'noAccount': 'Naya driver? ',
        'register': 'Register karein',
        'emailErr': 'Durust email darj karein',
        'notDriver': 'Yeh driver account nahi hai',
        'notFound': 'Account mojood nahi',
        'wrongPass': 'Password galat hai',
        'genericErr': 'Kuch galat hua, dobara koshish karein',
        'forgotPass': 'Password bhool gaye?',
        'resetSent': 'Reset link bhej diya gaya',
        'rememberMe': 'Mujhe yaad rakhein',
      };
    }
    return {
      'title': 'Driver Login',
      'subtitle': 'Sign in to your GoLahore driver account',
      'emailLabel': 'Email Address',
      'passLabel': 'Password',
      'btnText': 'SIGN IN',
      'noAccount': 'New driver? ',
      'register': 'Register here',
      'emailErr': 'Enter a valid email address',
      'notDriver': 'This is not a driver account',
      'notFound': 'No account found for this email',
      'wrongPass': 'Incorrect password',
      'genericErr': 'Something went wrong. Please try again',
      'forgotPass': 'Forgot password?',
      'resetSent': 'Password reset link sent',
      'rememberMe': 'Remember Me',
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

  bool get _isFormValid =>
      _emailError == null &&
          _emailController.text.trim().isNotEmpty &&
          _passController.text.isNotEmpty;

  // ── FORGOT PASSWORD ───────────────────────────────────────
  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showError(_t['emailErr']!);
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_t['resetSent']!),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    } catch (_) {
      _showError(_t['genericErr']!);
    }
  }

  // ── FIREBASE LOGIN LOGIC (with save) ─────────────────────
  Future<void> _handleLogin() async {
    if (!_isFormValid) return;
    setState(() => _isLoading = true);

    try {
      final UserCredential cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );

      final User? user = cred.user;

      // ✅ Active/verified email check — same as the other login screens
      if (user != null && !user.emailVerified) {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        _showError(
          widget.language == "Urdu"
              ? "آپ کا ای میل ویریفائیڈ نہیں ہے۔ براہ کرم اپنا ان باکس چیک کریں۔"
              : widget.language == "Roman Urdu"
              ? "Aapka email verified nahi hai. Inbox check karein."
              : "Your email is not verified. Please check your inbox.",
        );
        setState(() => _isLoading = false);
        return;
      }

      final DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('drivers')
          .doc(cred.user!.uid)
          .get();

      if (!mounted) return;

      if (!doc.exists) {
        await FirebaseAuth.instance.signOut();
        _showError(_t['notDriver']!);
        return;
      }

      final Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      final String role = (data['role'] ?? '').toString();
      final String status = (data['status'] ?? 'pending').toString();
      final String vehicleType = (data['vehicleType'] ?? 'Car').toString();

      if (role != 'driver') {
        await FirebaseAuth.instance.signOut();
        _showError(_t['notDriver']!);
        return;
      }

      // ✅ Save credentials if Remember Me is checked
      await _saveCredentials();

      switch (status) {
        case 'approved':
          Navigator.pushReplacement(
            context,
            createSmoothRoute(DriverDashboard(language: widget.language)),
          );
          break;
        case 'incomplete':
          Navigator.pushReplacement(
            context,
            createSmoothRoute(DriverRegistrationFormScreen(
              language: widget.language,
              vehicleType: vehicleType,
              driverUid: cred.user!.uid,
            )),
          );
          break;
        case 'pending':
        default:
          Navigator.pushReplacement(
            context,
            createSmoothRoute(RegistrationPendingScreen(language: widget.language)),
          );
          break;
      }
    } on FirebaseAuthException catch (e) {
      _showError(_mapFirebaseError(e.code));
    } catch (e) {
      _showError(_t['genericErr']!);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _mapFirebaseError(String code) {
    switch (code) {
      case 'user-not-found':      return _t['notFound']!;
      case 'wrong-password':
      case 'invalid-credential':  return _t['wrongPass']!;
      case 'too-many-requests':   return 'Too many attempts. Please try later.';
      case 'user-disabled':       return 'This account has been disabled.';
      default:                    return _t['genericErr']!;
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
                  const SizedBox(height: 8),
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 36),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE28A2B).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE28A2B).withOpacity(0.35)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions_car_rounded, color: Color(0xFFE28A2B), size: 14),
                        SizedBox(width: 6),
                        Text(
                          'GO LAHORE DRIVER',
                          style: TextStyle(
                            color: Color(0xFFE28A2B),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _t['title']!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _t['subtitle']!,
                    style: const TextStyle(color: Colors.white54, fontSize: 14),
                  ),
                  const SizedBox(height: 48),
                  _buildLabel(_t['emailLabel']!),
                  const SizedBox(height: 10),
                  _buildGlassField(
                    controller: _emailController,
                    hint: 'driver@gmail.com',
                    icon: Icons.email_outlined,
                    error: _emailError,
                  ),
                  const SizedBox(height: 22),
                  _buildLabel(_t['passLabel']!),
                  const SizedBox(height: 10),
                  _buildGlassField(
                    controller: _passController,
                    hint: '••••••••',
                    icon: Icons.lock_outline,
                    isPass: true,
                  ),
                  // ── Remember Me Checkbox ─────────────────────────
                  Row(
                    children: [
                      Checkbox(
                        value: _rememberMe,
                        onChanged: (bool? value) {
                          setState(() {
                            _rememberMe = value ?? false;
                          });
                          if (!_rememberMe) {
                            // Clear saved data immediately
                            _saveCredentials();
                          }
                        },
                        activeColor: const Color(0xFFE28A2B),
                        checkColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _rememberMe = !_rememberMe;
                            });
                            if (!_rememberMe) _saveCredentials();
                          },
                          child: Text(
                            _t['rememberMe']!,
                            style: const TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        createSmoothRoute(ForgotPasswordScreen(
                          language: widget.language,
                          initialEmail: _emailController.text.trim(),
                          accountType: 'Driver',
                        )),
                      ),
                      child: Text(
                        _t['forgotPass']!,
                        style: const TextStyle(
                          color: Color(0xFFE28A2B),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  GestureDetector(
                    onTap: !_isLoading && _isFormValid ? _handleLogin : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: double.infinity,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: _isFormValid
                            ? const LinearGradient(colors: [Color(0xFFF5A623), Color(0xFFD4781A)])
                            : null,
                        color: _isFormValid ? null : Colors.white10,
                        boxShadow: _isFormValid
                            ? [BoxShadow(color: const Color(0xFFE28A2B).withOpacity(0.35), blurRadius: 20, offset: const Offset(0, 8))]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: _isLoading
                          ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                      )
                          : Text(
                        _t['btnText']!,
                        style: TextStyle(
                          color: _isFormValid ? Colors.white : Colors.white38,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_t['noAccount']!, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                        GestureDetector(
                          onTap: () => Navigator.pushReplacement(
                            context,
                            createSmoothRoute(ChooseVehicleScreen(language: widget.language)),
                          ),
                          child: Text(
                            _t['register']!,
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

  Widget _buildLabel(String text) => Text(
    text,
    style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
  );

  Widget _buildGlassField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool isPass = false,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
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
            obscureText: isPass ? _isPassHidden : false,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            keyboardType: isPass ? TextInputType.visiblePassword : TextInputType.emailAddress,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: const Color(0xFFE28A2B), size: 20),
              suffixIcon: isPass
                  ? IconButton(
                icon: Icon(
                  _isPassHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Colors.white38,
                  size: 20,
                ),
                onPressed: () => setState(() => _isPassHidden = !_isPassHidden),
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
}