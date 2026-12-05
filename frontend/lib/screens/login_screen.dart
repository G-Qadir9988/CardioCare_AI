import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'services/push_notification_service.dart';
import 'widgets/bottom_fade_scroll.dart';

class LoginScreen extends StatefulWidget {
  /// Which portal this login form is for: 'patient' (default -- the
  /// existing login + sign-up flow) or 'doctor' (sign-in only, no sign-up).
  /// The role picker screen opens '/login' for patients and
  /// '/doctor_login' for doctors; both use this same screen.
  final String role;

  const LoginScreen({super.key, this.role = 'patient'});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  bool get _isDoctor => widget.role == 'doctor';

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _rememberMe = true;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

 void _handleLogin() async {
  if (_formKey.currentState?.validate() ?? false) {
    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      User? user = userCredential.user;

      // Reload to fetch the latest emailVerified status from Firebase
      await user?.reload();
      user = FirebaseAuth.instance.currentUser;

      if (user != null && !user.emailVerified) {
        await FirebaseAuth.instance.signOut();
        setState(() => _isLoading = false);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFFEF4444),
              content: const Text("Email not verified! Please check your inbox and verify your email first."),
              action: SnackBarAction(
                label: "Resend",
                textColor: Colors.white,
                onPressed: () async {
                  await userCredential.user?.sendEmailVerification();
                },
              ),
            ),
          );
        }
        return;
      }

      if (mounted) {
        // Look up the logged-in user's role in Firestore. Older accounts
        // with no role field yet are treated as patients.
        String role = 'patient';
        bool roleLookupFailed = false;
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user!.uid)
              .get();
          role = (userDoc.data()?['role'] as String?) ?? 'patient';
        } catch (_) {
          roleLookupFailed = true;
        }

        // The portal the person picked on the role screen must match the
        // account type, otherwise sign them straight back out with a clear
        // message instead of dropping them into the wrong portal.
        // (This is a UX guard -- real data protection is enforced by the
        // backend and Firestore rules, not by this client-side check.)
        String? mismatchMessage;
        if (_isDoctor && roleLookupFailed) {
          mismatchMessage = "Couldn't verify your account type. Check your connection and try again.";
        } else if (_isDoctor && role != 'doctor') {
          mismatchMessage = "This account is not registered as a doctor. Please use Patient login.";
        } else if (!_isDoctor && role == 'doctor') {
          mismatchMessage = "This is a doctor account. Please use Doctor login.";
        }

        if (mismatchMessage != null) {
          await FirebaseAuth.instance.signOut();
          if (!mounted) return;
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFFEF4444),
              content: Text(mismatchMessage),
            ),
          );
          return;
        }

        // Register this device for push notifications now that the login
        // is confirmed for the right portal (High CVD risk alerts push
        // here -- see modules/prediction/routes.py on the backend).
        PushNotificationService.instance.syncTokenWithBackend();

        setState(() => _isLoading = false);

        if (mounted) {
          Navigator.pushReplacementNamed(
            context,
            _isDoctor ? '/doctor_home' : '/home',
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text(_loginErrorMessage(e)),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFEF4444),
            content: Text("Something went wrong. Please try again."),
          ),
        );
      }
    }
  }
}

  // Maps FirebaseAuthException codes to a message a user can actually act
  // on. Wrong-password and user-not-found deliberately share one generic
  // message ("Incorrect email or password") -- this is standard security
  // practice (don't let a login form reveal whether an email is
  // registered), and current Firebase Auth versions already collapse both
  // cases into a single 'invalid-credential' code for the same reason.
  String _loginErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return "Incorrect email or password. Please try again.";
      case 'invalid-email':
        return "That email address looks invalid.";
      case 'user-disabled':
        return "This account has been disabled. Please contact support.";
      case 'too-many-requests':
        return "Too many failed attempts. Please wait a moment and try again.";
      case 'network-request-failed':
        return "Network error. Check your connection and try again.";
      default:
        return e.message ?? "Login failed. Please try again.";
    }
  }

 void _handleForgotPassword() {
  final TextEditingController resetEmailController = TextEditingController(
    text: _emailController.text.trim(),
  );
    final formKey = GlobalKey<FormState>();
    bool isSending = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.lock_reset_rounded, color: Color(0xFF0082FB), size: 26),
                  SizedBox(width: 10),
                  Text(
                    "Reset Password",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Enter your registered email address. We'll send you a secure link to reset your password.",
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: resetEmailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        hintText: "Email address",
                        prefixIcon: const Icon(Icons.email_outlined, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return "Please enter your email";
                        }
                        final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]{3,}@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
                        if (!emailRegex.hasMatch(value.trim())) {
                          return "Enter a valid email address";
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSending ? null : () => Navigator.pop(dialogContext),
                  child: const Text("Cancel", style: TextStyle(color: Color(0xFF64748B))),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0082FB),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: isSending
                      ? null
                      : () async {
                          if (formKey.currentState?.validate() ?? false) {
                            setDialogState(() => isSending = true);

                            try {
                              await FirebaseAuth.instance.sendPasswordResetEmail(
                                email: resetEmailController.text.trim(),
                              );

                              if (mounted) {
                                Navigator.pop(dialogContext);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Color(0xFF10B981),
                                    content: Text("Password reset email sent! Check your inbox."),
                                  ),
                                );
                              }
                            } on FirebaseAuthException catch (e) {
                              setDialogState(() => isSending = false);
                              String errorMsg = "Failed to send email.";
                              if (e.code == 'user-not-found') {
                                errorMsg = "No account found with this email.";
                              } else if (e.code == 'invalid-email') {
                                errorMsg = "Invalid email format.";
                              }

                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: const Color(0xFFEF4444),
                                    content: Text(errorMsg),
                                  ),
                                );
                              }
                            } catch (e) {
                              setDialogState(() => isSending = false);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: const Color(0xFFEF4444),
                                    content: Text("Error: ${e.toString()}"),
                                  ),
                                );
                              }
                            }
                          }
                        },
                  child: isSending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text("Send Link", style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF6FF), Color(0xFFF7FCFF), Color(0xFFE7FAF8)],
          ),
        ),
        child: CustomPaint(
          painter: _LoginBackdropPainter(),
          child: SafeArea(
        child: Center(
          child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Back to the "Login as Doctor / Patient" picker.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => Navigator.pushReplacementNamed(context, '/role_select'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(50, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(Icons.arrow_back_ios_new_rounded, size: 14, color: Colors.blueGrey.shade600),
                      label: Text(
                        'Change role',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey.shade600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // -------------------------------------------------------------
                  // 1. LOCAL LOGO IMAGE (With Ambient Glow & Pulse)
                  // -------------------------------------------------------------
                  ScaleTransition(
                    scale: _pulseAnimation,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2DD4BF).withValues(alpha: 0.25),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            // Fallback if image path is altered
                            return const Icon(
                              Icons.monitor_heart_rounded,
                              color: Color(0xFF0D9488),
                              size: 52,
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // -------------------------------------------------------------
                  // 2. HEADER TYPOGRAPHY
                  // -------------------------------------------------------------
                  Text(
                    _isDoctor ? 'Doctor Login' : 'Patient Login',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: primaryNavy,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: (_isDoctor ? const Color(0xFF0E7490) : primaryBlue).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isDoctor ? Icons.medical_services_rounded : Icons.person_rounded,
                          size: 13,
                          color: _isDoctor ? const Color(0xFF0E7490) : primaryBlue,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _isDoctor ? 'Doctor Portal' : 'Patient Portal',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _isDoctor ? const Color(0xFF0E7490) : primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isDoctor
                        ? 'Sign in to view your patients and appointments'
                        : 'Sign in to track your health and view your AI risk insights',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.blueGrey.shade600,
                      height: 1.3,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // -------------------------------------------------------------
                  // 3. EMAIL TEXTFIELD
                  // -------------------------------------------------------------
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(fontSize: 14, color: primaryNavy, fontWeight: FontWeight.w500),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email address';
                        }
                        if (!value.contains('@') || !value.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: 'Email Address',
                        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
                        prefixIcon: const Icon(Icons.mail_outline_rounded, color: Color(0xFF0082FB), size: 20),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // -------------------------------------------------------------
                  // 4. PASSWORD TEXTFIELD
                  // -------------------------------------------------------------
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: const TextStyle(fontSize: 14, color: primaryNavy, fontWeight: FontWeight.w500),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }
                        if (value.length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: 'Password',
                        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
                        prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF0082FB), size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: Colors.grey.shade500,
                            size: 20,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // -------------------------------------------------------------
                  // 5. REMEMBER ME & FORGOT PASSWORD
                  // -------------------------------------------------------------
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            height: 24,
                            width: 24,
                            child: Checkbox(
                              value: _rememberMe,
                              activeColor: primaryBlue,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                              onChanged: (val) => setState(() => _rememberMe = val ?? true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Remember Me',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blueGrey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _handleForgotPassword,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(50, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // -------------------------------------------------------------
                  // 6. LOGIN CTA BUTTON
                  // -------------------------------------------------------------
                  Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isDoctor
                            ? const [Color(0xFF0DB6AD), Color(0xFF078F91)]
                            : const [Color(0xFF168BFF), Color(0xFF0866DB)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0091EA).withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              "Log In",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // -------------------------------------------------------------
                  // 7. SIGN UP FOOTER
                  // -------------------------------------------------------------
                  if (_isDoctor)
                    Text(
                      'Doctor accounts are created by the administrator.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey.shade500,
                      ),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account? ",
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blueGrey.shade600,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.pushNamed(context, '/signup');
                          },
                          child: const Text(
                            'Sign Up',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
        ),
      ),
    );
  }
}

class _LoginBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.68, 0)
      ..cubicTo(size.width * 0.81, size.height * 0.03,
          size.width * 0.92, size.height * 0.075, size.width, size.height * 0.11)
      ..lineTo(size.width, 0)
      ..close();
    paint.color = const Color(0x3371C7F4);
    canvas.drawPath(top, paint);

    final leftTeal = Path()
      ..moveTo(0, size.height * 0.73)
      ..cubicTo(size.width * 0.16, size.height * 0.76,
          size.width * 0.15, size.height * 0.87, 0, size.height * 0.90)
      ..close();
    paint.color = const Color(0x3355D9CF);
    canvas.drawPath(leftTeal, paint);

    final bottomLeft = Path()
      ..moveTo(0, size.height * 0.92)
      ..cubicTo(size.width * 0.2, size.height * 0.87,
          size.width * 0.35, size.height * 0.98, size.width * 0.58, size.height)
      ..lineTo(0, size.height)
      ..close();
    paint.color = const Color(0x665CB7F2);
    canvas.drawPath(bottomLeft, paint);

    final bottomRight = Path()
      ..moveTo(size.width * 0.47, size.height)
      ..cubicTo(size.width * 0.7, size.height * 0.96,
          size.width * 0.84, size.height * 0.91, size.width, size.height * 0.92)
      ..lineTo(size.width, size.height)
      ..close();
    paint.color = const Color(0x554AE2D1);
    canvas.drawPath(bottomRight, paint);

    final glow = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x44A9ECF2), Color(0x00A9ECF2)],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.55, size.height * 0.34),
          radius: size.width * 0.8,
        ),
      );
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}