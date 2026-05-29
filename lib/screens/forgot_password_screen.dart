import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String language;
  final String initialEmail;
  final String accountType;

  const ForgotPasswordScreen({
    super.key,
    this.language = "English",
    this.initialEmail = "",
    this.accountType = "User",
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with TickerProviderStateMixin {
  int _step = 1;
  final TextEditingController _emailController = TextEditingController();
  bool _isLoading = false;
  bool _emailFocused = false;
  late final AnimationController _fadeController;
  late final AnimationController _successController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _slideAnim;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail.trim().isNotEmpty) {
      _emailController.text = widget.initialEmail.trim();
    }

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    _successController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _successController, curve: Curves.elasticOut),
    );
    _slideAnim = Tween<double>(begin: 40, end: 0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _successController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetLink() async {
    if (_emailController.text.trim().isEmpty) {
      _showError("Please enter your email address.");
      return;
    }
    setState(() => _isLoading = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _step = 2;
      });
      _successController.forward();
    } on FirebaseAuthException catch (e) {
      setState(() => _isLoading = false);
      _showError(e.message ?? "Something went wrong. Check your internet.");
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(msg,
                  style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'Georgia',
                      fontSize: 13)),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1A0A00),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE28A2B), width: 0.5),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }


  String get _accountRecoveryLabel {
    final type = widget.accountType.trim().isEmpty ? 'User' : widget.accountType.trim();
    return '${type.toUpperCase()} ACCOUNT RECOVERY';
  }

  String get _instructionText {
    final type = widget.accountType.trim().toLowerCase() == 'driver'
        ? 'driver'
        : 'registered';
    return "Enter your $type email address and we'll send you a secure link to reset your password.";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // --- Ambient geometric pattern ---
          Positioned.fill(child: _AmbientBackground()),

          // --- Mosque image with heavy blend ---
          Positioned.fill(
            child: Image.asset(
              'assets/mosque.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox(),
              opacity: const AlwaysStoppedAnimation(0.07),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints:
                    BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          // --- Top bar ---
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 8),
                            child: Row(
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => Navigator.pop(context),
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        borderRadius:
                                        BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white
                                              .withOpacity(0.08),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // --- Main content ---
                          Expanded(
                            child: Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 28),
                              child: AnimatedBuilder(
                                animation: _fadeAnim,
                                builder: (context, child) {
                                  return Opacity(
                                    opacity: _fadeAnim.value,
                                    child: Transform.translate(
                                      offset: Offset(0, _slideAnim.value),
                                      child: child,
                                    ),
                                  );
                                },
                                child: _step == 1
                                    ? _buildEmailStep()
                                    : _buildSuccessStep(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),

        // Ornament line
        Row(
          children: [
            Container(
              width: 32,
              height: 1.5,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFE28A2B), Colors.transparent],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _accountRecoveryLabel,
              style: const TextStyle(
                color: Color(0xFFE28A2B),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 3,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Title
        const Text(
          "Forgot\nPassword?",
          style: TextStyle(
            color: Colors.white,
            fontSize: 40,
            fontWeight: FontWeight.w300,
            height: 1.15,
            letterSpacing: -0.5,
            fontFamily: 'Georgia',
          ),
        ),

        const SizedBox(height: 16),

        Text(
          _instructionText,
          style: TextStyle(
            color: Colors.white.withOpacity(0.45),
            fontSize: 14,
            height: 1.65,
            letterSpacing: 0.1,
          ),
        ),

        const SizedBox(height: 48),

        // Email field label
        const Text(
          "EMAIL ADDRESS",
          style: TextStyle(
            color: Color(0xFFE28A2B),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.5,
          ),
        ),
        const SizedBox(height: 10),

        // Email field
        Focus(
          onFocusChange: (focused) =>
              setState(() => _emailFocused = focused),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _emailFocused
                    ? const Color(0xFFE28A2B)
                    : Colors.white.withOpacity(0.08),
                width: _emailFocused ? 1.2 : 1,
              ),
              color: Colors.white.withOpacity(0.04),
            ),
            child: TextField(
              controller: _emailController,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                letterSpacing: 0.3,
              ),
              keyboardType: TextInputType.emailAddress,
              cursorColor: const Color(0xFFE28A2B),
              decoration: InputDecoration(
                hintText: "you@example.com",
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.2),
                  fontSize: 15,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: Icon(
                    Icons.alternate_email_rounded,
                    color: _emailFocused
                        ? const Color(0xFFE28A2B)
                        : Colors.white.withOpacity(0.3),
                    size: 20,
                  ),
                ),
                prefixIconConstraints:
                const BoxConstraints(minWidth: 0, minHeight: 0),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 18, horizontal: 0),
              ),
            ),
          ),
        ),

        const SizedBox(height: 36),

        // Send button
        _GoldButton(
          label: "SEND RESET LINK",
          isLoading: _isLoading,
          onTap: _sendResetLink,
        ),

        const SizedBox(height: 32),

        // Divider hint
        Center(
          child: Text(
            "We'll only send one email. No spam.",
            style: TextStyle(
              color: Colors.white.withOpacity(0.2),
              fontSize: 12,
              letterSpacing: 0.3,
            ),
          ),
        ),

        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildSuccessStep() {
    return Column(
      children: [
        const SizedBox(height: 40),

        // Animated icon ring
        AnimatedBuilder(
          animation: _scaleAnim,
          builder: (context, child) => Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          ),
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFE28A2B).withOpacity(0.25),
                width: 1,
              ),
            ),
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE28A2B).withOpacity(0.1),
                border: Border.all(
                  color: const Color(0xFFE28A2B).withOpacity(0.4),
                  width: 1,
                ),
              ),
              child: const Icon(
                Icons.mark_email_read_outlined,
                color: Color(0xFFE28A2B),
                size: 40,
              ),
            ),
          ),
        ),

        const SizedBox(height: 36),

        const Text(
          "Check Your\nInbox",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 36,
            fontWeight: FontWeight.w300,
            height: 1.2,
            fontFamily: 'Georgia',
            letterSpacing: -0.3,
          ),
        ),

        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFFE28A2B).withOpacity(0.07),
            border: Border.all(
              color: const Color(0xFFE28A2B).withOpacity(0.15),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  color: Color(0xFFE28A2B), size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _emailController.text.trim(),
                  style: const TextStyle(
                    color: Color(0xFFE28A2B),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Text(
          "A password reset link has been sent. Click the link in the email, then return here to login.",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withOpacity(0.4),
            fontSize: 14,
            height: 1.65,
          ),
        ),

        const SizedBox(height: 48),

        _GoldButton(
          label: "BACK TO LOGIN",
          isLoading: false,
          onTap: () => Navigator.pop(context),
          outlined: true,
        ),

        const SizedBox(height: 40),
      ],
    );
  }
}

// ──────────────────────────────────────────────
// Gold CTA Button
// ──────────────────────────────────────────────
class _GoldButton extends StatefulWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onTap;
  final bool outlined;

  const _GoldButton({
    required this.label,
    required this.isLoading,
    required this.onTap,
    this.outlined = false,
  });

  @override
  State<_GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<_GoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.96,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _press.reverse(),
      onTapUp: (_) {
        _press.forward();
        if (!widget.isLoading) widget.onTap();
      },
      onTapCancel: () => _press.forward(),
      child: AnimatedBuilder(
        animation: _press,
        builder: (_, child) => Transform.scale(scale: _press.value, child: child),
        child: Container(
          width: double.infinity,
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: widget.outlined
                ? null
                : const LinearGradient(
              colors: [Color(0xFFE8962F), Color(0xFFD4771A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: const Color(0xFFE28A2B),
              width: widget.outlined ? 1 : 0,
            ),
            color: widget.outlined ? Colors.transparent : null,
          ),
          child: Center(
            child: widget.isLoading
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
                : Text(
              widget.label,
              style: TextStyle(
                color: widget.outlined
                    ? const Color(0xFFE28A2B)
                    : Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                letterSpacing: 2.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// Subtle ambient geometric background
// ──────────────────────────────────────────────
class _AmbientBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _AmbientPainter());
  }
}

class _AmbientPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.4
      ..color = const Color(0xFFE28A2B).withOpacity(0.06);

    // Large circle top-right
    canvas.drawCircle(
        Offset(size.width * 1.1, size.height * -0.05), size.width * 0.8, paint);
    // Medium circle bottom-left
    canvas.drawCircle(
        Offset(size.width * -0.2, size.height * 0.85), size.width * 0.6, paint);

    // Inner faint arcs
    paint.color = const Color(0xFFE28A2B).withOpacity(0.04);
    final rect1 = Rect.fromCenter(
      center: Offset(size.width * 1.1, size.height * -0.05),
      width: size.width * 1.2,
      height: size.width * 1.2,
    );
    canvas.drawArc(rect1, 0, math.pi * 2, false, paint);

    // Diagonal line accent
    paint
      ..strokeWidth = 0.6
      ..color = const Color(0xFFE28A2B).withOpacity(0.08);
    canvas.drawLine(
      Offset(size.width * 0.7, 0),
      Offset(size.width, size.height * 0.15),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}