import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String language;
  const ForgotPasswordScreen({super.key, this.language = "English"});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // ── STEP MANAGEMENT ─────────────────────────────────────
  // Step 1: Enter Email
  // Step 2: Enter OTP code from email
  // Step 3: Enter new password + confirm
  // Step 4: Success
  int _step = 1;

  // ── CONTROLLERS ──────────────────────────────────────────
  final TextEditingController _emailController = TextEditingController();

  // 6 separate OTP digit controllers
  final List<TextEditingController> _otpControllers =
  List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
  List.generate(6, (_) => FocusNode());

  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  bool _isLoading = false;
  bool _isNewPassHidden = true;
  bool _isConfirmPassHidden = true;

  // ── TRANSLATIONS ─────────────────────────────────────────
  Map<String, String> get _t {
    if (widget.language == "Urdu") {
      return {
        'step1Title':       'پاس ورڈ بھول گئے؟',
        'step1Subtitle':    'اپنی ای میل درج کریں — ہم تصدیقی کوڈ بھیجیں گے',
        'emailLabel':       'ای میل ایڈریس',
        'step1Btn':         'کوڈ بھیجیں',
        'step2Title':       'کوڈ درج کریں',
        'step2Subtitle':    'آپ کی ای میل پر 6 ہندسوں کا کوڈ بھیجا گیا ہے',
        'step2Btn':         'تصدیق کریں',
        'resend':           'دوبارہ کوڈ بھیجیں',
        'step3Title':       'نیا پاس ورڈ',
        'step3Subtitle':    'ایک مضبوط نیا پاس ورڈ بنائیں',
        'newPassLabel':     'نیا پاس ورڈ',
        'confirmPassLabel': 'پاس ورڈ تصدیق',
        'step3Btn':         'پاس ورڈ تبدیل کریں',
        'step4Title':       'پاس ورڈ بدل گیا!',
        'step4Subtitle':    'آپ کا پاس ورڈ کامیابی سے تبدیل ہو گیا ہے',
        'backToLogin':      'لاگ ان پر واپس جائیں',
        'emailHint':        'example@email.com',
        'passHint':         '••••••••',
        'badEmailErr':      'درست ای میل درج کریں',
        'emailNotFound':    'یہ ای میل رجسٹرڈ نہیں ہے',
        'invalidCode':      'کوڈ غلط یا میعاد ختم ہو گئی',
        'weakPass':         'کم از کم 8 حروف (A, a, 1, @)',
        'passMismatch':     'پاس ورڈ مطابقت نہیں رکھتے',
        'networkErr':       'انٹرنیٹ کنکشن چیک کریں',
        'genericErr':       'کچھ غلط ہوا، دوبارہ کوشش کریں',
        'tooMany':          'بہت زیادہ کوششیں، بعد میں آزمائیں',
        'codeSent':         'کوڈ دوبارہ بھیج دیا گیا',
      };
    } else if (widget.language == "Roman Urdu") {
      return {
        'step1Title':       'Password Bhool Gaye?',
        'step1Subtitle':    'Email darj karein — hum code bhejenge',
        'emailLabel':       'Email Address',
        'step1Btn':         'CODE BHEJEIN',
        'step2Title':       'Code Darj Karein',
        'step2Subtitle':    'Aapki email par 6-digit code bheja gaya hai',
        'step2Btn':         'TASDEEQ KAREIN',
        'resend':           'Dobara Code Bhejein',
        'step3Title':       'Naya Password',
        'step3Subtitle':    'Ek mazboot naya password banayein',
        'newPassLabel':     'Naya Password',
        'confirmPassLabel': 'Password Confirm',
        'step3Btn':         'PASSWORD BADLEIN',
        'step4Title':       'Password Badal Gaya!',
        'step4Subtitle':    'Aapka password kamyabi se badal gaya hai',
        'backToLogin':      'Login par wapis jayein',
        'emailHint':        'example@email.com',
        'passHint':         '••••••••',
        'badEmailErr':      'Durust email darj karein',
        'emailNotFound':    'Yeh email registered nahi hai',
        'invalidCode':      'Code galat ya expired hai',
        'weakPass':         'Kam az kam 8 haroof (A, a, 1, @)',
        'passMismatch':     'Password match nahi kar rahe',
        'networkErr':       'Internet connection check karein',
        'genericErr':       'Kuch galat hua, dobara koshish karein',
        'tooMany':          'Bahut koshishein, baad mein azmayen',
        'codeSent':         'Code dobara bhej diya gaya',
      };
    }
    return {
      'step1Title':       'Forgot Password?',
      'step1Subtitle':    'Enter your email — we\'ll send a verification code',
      'emailLabel':       'Email Address',
      'step1Btn':         'SEND CODE',
      'step2Title':       'Enter Code',
      'step2Subtitle':    'A 6-digit code has been sent to your email',
      'step2Btn':         'VERIFY CODE',
      'resend':           'Resend Code',
      'step3Title':       'New Password',
      'step3Subtitle':    'Create a strong new password',
      'newPassLabel':     'New Password',
      'confirmPassLabel': 'Confirm Password',
      'step3Btn':         'CHANGE PASSWORD',
      'step4Title':       'Password Changed!',
      'step4Subtitle':    'Your password has been successfully updated',
      'backToLogin':      'Back to Login',
      'emailHint':        'example@email.com',
      'passHint':         '••••••••',
      'badEmailErr':      'Enter a valid email address',
      'emailNotFound':    'No account found for this email',
      'invalidCode':      'Invalid or expired code',
      'weakPass':         'Min 8 chars: A, a, 1, @ required',
      'passMismatch':     'Passwords do not match',
      'networkErr':       'Check your internet connection',
      'genericErr':       'Something went wrong. Try again',
      'tooMany':          'Too many attempts. Try later',
      'codeSent':         'Code resent successfully',
    };
  }

  // ── VALIDATION ───────────────────────────────────────────
  String? get _emailError {
    final t = _emailController.text.trim();
    if (t.isEmpty) return null;
    if (!RegExp(r'^[\w\.\-]+@[\w\-]+\.\w{2,}$').hasMatch(t)) return _t['badEmailErr'];
    return null;
  }

  String get _otpValue =>
      _otpControllers.map((c) => c.text).join();

  bool get _isOtpComplete => _otpValue.length == 6;

  String? get _newPassError {
    final t = _newPassController.text;
    if (t.isEmpty) return null;
    if (!RegExp(r'^(?=.*[A-Z])(?=.*[a-z])(?=.*[0-9])(?=.*[!@#\$&*~]).{8,}$').hasMatch(t)) {
      return _t['weakPass'];
    }
    return null;
  }

  String? get _confirmPassError {
    if (_confirmPassController.text.isEmpty) return null;
    if (_newPassController.text != _confirmPassController.text) return _t['passMismatch'];
    return null;
  }

  bool get _isStep1Valid =>
      _emailController.text.trim().isNotEmpty && _emailError == null;

  bool get _isStep3Valid =>
      _newPassError == null &&
          _newPassController.text.isNotEmpty &&
          _confirmPassError == null &&
          _confirmPassController.text.isNotEmpty;

  // ── FIREBASE STEP 1: SEND RESET EMAIL ────────────────────
  Future<void> _sendCode() async {
    if (!_isStep1Valid) return;
    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: _emailController.text.trim())
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;
      setState(() { _isLoading = false; _step = 2; });

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_mapFirebaseError(e.code));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_t['genericErr']!);
    }
  }

  // ── FIREBASE STEP 2: VERIFY OTP / RESET CODE ─────────────
  // Firebase sends a reset code in the email. User enters it here.
  // We use confirmPasswordReset with a placeholder first to validate the code,
  // then proceed to step 3 where they set the new password.
  // Actually: we store the oobCode and use it in step 3.
  // Firebase's reset link contains ?oobCode=XXXXXX — but when we send
  // sendPasswordResetEmail, the code in the email IS the oobCode.
  // We validate it using verifyPasswordResetCode().
  Future<void> _verifyCode() async {
    if (!_isOtpComplete) return;
    setState(() => _isLoading = true);

    try {
      // verifyPasswordResetCode checks if the code is valid & not expired
      final email = await FirebaseAuth.instance
          .verifyPasswordResetCode(_otpValue.trim())
          .timeout(const Duration(seconds: 15));

      // Extra safety: confirm code belongs to the entered email
      if (email.toLowerCase() != _emailController.text.trim().toLowerCase()) {
        setState(() => _isLoading = false);
        _showError(_t['invalidCode']!);
        return;
      }

      if (!mounted) return;
      setState(() { _isLoading = false; _step = 3; });

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_mapFirebaseError(e.code));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_t['genericErr']!);
    }
  }

  // ── FIREBASE STEP 3: SET NEW PASSWORD ────────────────────
  Future<void> _resetPassword() async {
    if (!_isStep3Valid) return;
    setState(() => _isLoading = true);

    try {
      // confirmPasswordReset uses the oobCode + new password
      await FirebaseAuth.instance
          .confirmPasswordReset(
        code: _otpValue.trim(),
        newPassword: _newPassController.text.trim(),
      )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;
      setState(() { _isLoading = false; _step = 4; });

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_mapFirebaseError(e.code));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError(_t['genericErr']!);
    }
  }

  // ── RESEND CODE ──────────────────────────────────────────
  Future<void> _resendCode() async {
    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: _emailController.text.trim());
      // Clear old OTP
      for (final c in _otpControllers) { c.clear(); }
      _otpFocusNodes[0].requestFocus();
      _showSuccess(_t['codeSent']!);
    } catch (_) {
      _showError(_t['genericErr']!);
    }
  }

  // ── ERROR MAPPING ────────────────────────────────────────
  String _mapFirebaseError(String code) {
    switch (code) {
      case 'user-not-found':        return _t['emailNotFound']!;
      case 'invalid-oob-code':
      case 'expired-action-code':
      case 'invalid-action-code':   return _t['invalidCode']!;
      case 'network-request-failed':return _t['networkErr']!;
      case 'too-many-requests':     return _t['tooMany']!;
      case 'weak-password':         return _t['weakPass']!;
      default:                      return _t['genericErr']!;
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.redAccent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
    ));
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.green.shade700,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(16),
    ));
  }

  @override
  void dispose() {
    _emailController.dispose();
    for (final c in _otpControllers) { c.dispose(); }
    for (final f in _otpFocusNodes)  { f.dispose(); }
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  // ── BUILD ────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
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
                    onPressed: () {
                      if (_step > 1 && _step < 4) {
                        setState(() => _step--);
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    padding: EdgeInsets.zero,
                  ),

                  const SizedBox(height: 24),

                  // ── STEP INDICATOR ───────────────────────
                  if (_step < 4) _buildStepIndicator(),

                  const SizedBox(height: 20),

                  // ── STEP CONTENT ─────────────────────────
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.05, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_step),
                      child: _buildCurrentStep(),
                    ),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── STEP INDICATOR ───────────────────────────────────────
  Widget _buildStepIndicator() {
    return Row(
      children: List.generate(3, (i) {
        final stepNum = i + 1;
        final isActive = stepNum == _step;
        final isDone   = stepNum < _step;
        return Expanded(
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: isActive ? 32 : 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isDone
                      ? const Color(0xFF27AE60)
                      : isActive
                      ? const Color(0xFFE28A2B)
                      : Colors.white12,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: isDone
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 13)
                    : Text(
                  '$stepNum',
                  style: TextStyle(
                    color: isActive ? Colors.white : Colors.white38,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (i < 2)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    color: isDone ? const Color(0xFF27AE60) : Colors.white12,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  // ── CURRENT STEP BUILDER ─────────────────────────────────
  Widget _buildCurrentStep() {
    switch (_step) {
      case 1:  return _buildStep1();
      case 2:  return _buildStep2();
      case 3:  return _buildStep3();
      default: return _buildStep4();
    }
  }

  // ── STEP 1: EMAIL ────────────────────────────────────────
  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t['step1Title']!,
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1.1)),
        const SizedBox(height: 8),
        Text(_t['step1Subtitle']!,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15)),
        const SizedBox(height: 44),

        _buildLabel(_t['emailLabel']!),
        const SizedBox(height: 10),
        _buildGlassField(
          controller: _emailController,
          hint: _t['emailHint']!,
          icon: Icons.email_rounded,
          type: TextInputType.emailAddress,
          error: _emailError,
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: 40),
        _buildPrimaryButton(
          label: _t['step1Btn']!,
          enabled: _isStep1Valid,
          onTap: _sendCode,
        ),
      ],
    );
  }

  // ── STEP 2: OTP ───────────────────────────────────────────
  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t['step2Title']!,
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1.1)),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15),
            children: [
              TextSpan(text: _t['step2Subtitle']!),
              const TextSpan(text: '\n'),
              TextSpan(
                text: _emailController.text.trim(),
                style: const TextStyle(color: Color(0xFFE28A2B), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 48),

        // 6-digit OTP boxes
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (i) => _buildOtpBox(i)),
        ),

        const SizedBox(height: 32),

        // Resend
        Center(
          child: GestureDetector(
            onTap: _resendCode,
            child: Text(
              _t['resend']!,
              style: const TextStyle(
                color: Color(0xFFE28A2B),
                fontWeight: FontWeight.w600,
                fontSize: 13,
                decoration: TextDecoration.underline,
                decorationColor: Color(0xFFE28A2B),
              ),
            ),
          ),
        ),

        const SizedBox(height: 40),
        _buildPrimaryButton(
          label: _t['step2Btn']!,
          enabled: _isOtpComplete,
          onTap: _verifyCode,
        ),
      ],
    );
  }

  // ── OTP BOX ───────────────────────────────────────────────
  Widget _buildOtpBox(int index) {
    return SizedBox(
      width: 46,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _otpControllers[index].text.isNotEmpty
                    ? const Color(0xFFE28A2B).withValues(alpha: 0.7)
                    : Colors.white.withValues(alpha: 0.12),
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: TextField(
              controller: _otpControllers[index],
              focusNode: _otpFocusNodes[index],
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 1,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (val) {
                setState(() {});
                if (val.isNotEmpty && index < 5) {
                  _otpFocusNodes[index + 1].requestFocus();
                } else if (val.isEmpty && index > 0) {
                  _otpFocusNodes[index - 1].requestFocus();
                }
              },
            ),
          ),
        ),
      ),
    );
  }

  // ── STEP 3: NEW PASSWORD ──────────────────────────────────
  Widget _buildStep3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t['step3Title']!,
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1.1)),
        const SizedBox(height: 8),
        Text(_t['step3Subtitle']!,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 15)),
        const SizedBox(height: 44),

        _buildLabel(_t['newPassLabel']!),
        const SizedBox(height: 10),
        _buildGlassField(
          controller: _newPassController,
          hint: _t['passHint']!,
          icon: Icons.lock_outline_rounded,
          isPass: true,
          isHidden: _isNewPassHidden,
          onToggle: () => setState(() => _isNewPassHidden = !_isNewPassHidden),
          error: _newPassError,
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: 20),

        _buildLabel(_t['confirmPassLabel']!),
        const SizedBox(height: 10),
        _buildGlassField(
          controller: _confirmPassController,
          hint: _t['passHint']!,
          icon: Icons.lock_reset_outlined,
          isPass: true,
          isHidden: _isConfirmPassHidden,
          onToggle: () => setState(() => _isConfirmPassHidden = !_isConfirmPassHidden),
          error: _confirmPassError,
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: 10),
        Text(
          widget.language == "Urdu"
              ? "*بڑے حروف سے شروع کریں، 1 نمبر اور 1 علامت شامل کریں"
              : widget.language == "Roman Urdu"
              ? "*Bara harf, 1 number aur 1 symbol (@, !, #…) zaroori"
              : "*Min 8 chars, Capital letter, number & symbol (@, !, #…)",
          style: const TextStyle(color: Color(0xFFE28A2B), fontSize: 11, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 40),
        _buildPrimaryButton(
          label: _t['step3Btn']!,
          enabled: _isStep3Valid,
          onTap: _resetPassword,
        ),
      ],
    );
  }

  // ── STEP 4: SUCCESS ───────────────────────────────────────
  Widget _buildStep4() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF27AE60).withValues(alpha: 0.15),
              border: Border.all(color: const Color(0xFF27AE60).withValues(alpha: 0.4), width: 2),
            ),
            child: const Icon(Icons.lock_open_rounded, color: Color(0xFF27AE60), size: 42),
          ),
          const SizedBox(height: 24),
          Text(
            _t['step4Title']!,
            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Text(
            _t['step4Subtitle']!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 48),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: double.infinity,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [Color(0xFFF5A623), Color(0xFFE28A2B)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE28A2B).withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                _t['backToLogin']!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── REUSABLE WIDGETS ──────────────────────────────────────
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.3),
    );
  }

  Widget _buildGlassField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool isPass = false,
    bool isHidden = false,
    VoidCallback? onToggle,
    String? error,
    TextInputType type = TextInputType.text,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                onChanged: onChanged,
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
      ],
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: (enabled && !_isLoading) ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: enabled
                ? [const Color(0xFFF5A623), const Color(0xFFE28A2B)]
                : [Colors.white10, Colors.white10],
          ),
          boxShadow: enabled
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
          label,
          style: TextStyle(
            color: enabled ? Colors.white : Colors.white24,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }
}