import 'package:flutter/material.dart';

/// Portal selection shown immediately after the splash screen.
class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF6FF), Color(0xFFF7FCFF), Color(0xFFE8FBF8)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: _PortalBackground()),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 355;
                  final content = Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _BrandLogo(),
                      const SizedBox(height: 16),
                      const _Tagline(),
                      const SizedBox(height: 13),
                      Text(
                        'Welcome to CardioCare AI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: const Color(0xFF112E63),
                          fontSize: constraints.maxWidth < 370 ? 24 : 27,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                          height: 1.12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose your portal to continue',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: const Color(0xFF526C8C),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (narrow)
                        Column(
                          children: [
                            _PortalCard(
                              title: 'Patient',
                              description:
                                  'Track your health and receive AI risk insights.',
                              action: 'Patient sign in',
                              asset: 'assets/images/patient_icon.png',
                              fallback: Icons.person_rounded,
                              accent: const Color(0xFF087CF0),
                              pale: const Color(0xFFEAF4FF),
                              onTap: () =>
                                  Navigator.pushNamed(context, '/login'),
                            ),
                            const SizedBox(height: 14),
                            _PortalCard(
                              title: 'Doctor',
                              description:
                                  'Review patient requests and manage visits.',
                              action: 'Doctor sign in',
                              asset: 'assets/images/doctor_icon.png',
                              fallback: Icons.medical_services_rounded,
                              accent: const Color(0xFF078D8C),
                              pale: const Color(0xFFE7F9F6),
                              onTap: () =>
                                  Navigator.pushNamed(context, '/doctor_login'),
                            ),
                          ],
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _PortalCard(
                                title: 'Patient',
                                description:
                                    'Track your health and receive AI risk insights.',
                                action: 'Patient sign in',
                                asset: 'assets/images/patient_icon.png',
                                fallback: Icons.person_rounded,
                                accent: const Color(0xFF087CF0),
                                pale: const Color(0xFFEAF4FF),
                                onTap: () =>
                                    Navigator.pushNamed(context, '/login'),
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: _PortalCard(
                                title: 'Doctor',
                                description:
                                    'Review patient requests and manage visits.',
                                action: 'Doctor sign in',
                                asset: 'assets/images/doctor_icon.png',
                                fallback: Icons.medical_services_rounded,
                                accent: const Color(0xFF078D8C),
                                pale: const Color(0xFFE7F9F6),
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  '/doctor_login',
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: Color(0xFF6683A1),
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Your health information stays private',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF6683A1),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 18,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 36,
                      ),
                      child: content,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withOpacity(0.92),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332A9EEA),
            blurRadius: 28,
            spreadRadius: 2,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Icon(
            Icons.monitor_heart_rounded,
            color: Color(0xFF078D9B),
            size: 58,
          ),
        ),
      ),
    );
  }
}

class _Tagline extends StatelessWidget {
  const _Tagline();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFDDF7F7).withOpacity(0.9),
        borderRadius: BorderRadius.circular(30),
      ),
      child: const Text(
        'YOUR HEART, OUR PRIORITY',
        style: TextStyle(
          color: Color(0xFF078A9A),
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.25,
        ),
      ),
    );
  }
}

class _PortalCard extends StatelessWidget {
  const _PortalCard({
    required this.title,
    required this.description,
    required this.action,
    required this.asset,
    required this.fallback,
    required this.accent,
    required this.pale,
    required this.onTap,
  });

  final String title;
  final String description;
  final String action;
  final String asset;
  final IconData fallback;
  final Color accent;
  final Color pale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(27),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(27),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white.withOpacity(0.96), pale.withOpacity(0.82)],
            ),
            borderRadius: BorderRadius.circular(27),
            border: Border.all(color: accent.withOpacity(0.36), width: 1.3),
            boxShadow: [
              BoxShadow(
                color: accent.withOpacity(0.15),
                blurRadius: 18,
                offset: const Offset(0, 9),
              ),
              const BoxShadow(
                color: Color(0x55FFFFFF),
                blurRadius: 5,
                offset: Offset(-3, -3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              children: [
                Positioned(
                  left: -35,
                  top: -48,
                  child: Container(
                    width: 115,
                    height: 95,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(60),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 17, 13, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 66,
                        height: 66,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.68),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withOpacity(0.10),
                              blurRadius: 13,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Image.asset(
                          asset,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            debugPrint('Failed to load $asset: $error');
                            return Icon(fallback, color: accent, size: 34);
                          },
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        title,
                        style: TextStyle(
                          color: accent == const Color(0xFF087CF0)
                              ? const Color(0xFF0866DB)
                              : const Color(0xFF087978),
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF526B87),
                          fontSize: 11.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 13),
                      SizedBox(
                        width: double.infinity,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                accent,
                                accent == const Color(0xFF087CF0)
                                    ? const Color(0xFF25A7FF)
                                    : const Color(0xFF13B8A5),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withOpacity(0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    action,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PortalBackground extends StatelessWidget {
  const _PortalBackground();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _PortalBackgroundPainter());
  }
}

class _PortalBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    paint.shader = const RadialGradient(
      colors: [Color(0x66B9F1F5), Color(0x00B9F1F5)],
    ).createShader(
      Rect.fromCircle(
        center: Offset(size.width * 0.9, size.height * 0.46),
        radius: size.width * 0.68,
      ),
    );
    canvas.drawRect(Offset.zero & size, paint);
    paint.shader = null;

    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.56, 0)
      ..cubicTo(size.width * 0.31, size.height * 0.035,
          size.width * 0.19, size.height * 0.105, 0, size.height * 0.145)
      ..close();
    paint.color = const Color(0x5544B8F4);
    canvas.drawPath(top, paint);

    final topWave = Path()
      ..moveTo(0, size.height * 0.045)
      ..cubicTo(size.width * 0.2, size.height * 0.02,
          size.width * 0.3, size.height * 0.11, size.width * 0.61, 0)
      ..lineTo(size.width, 0)
      ..lineTo(0, 0)
      ..close();
    paint.color = const Color(0x3364D9E4);
    canvas.drawPath(topWave, paint);

    final bottom = Path()
      ..moveTo(0, size.height * 0.91)
      ..cubicTo(size.width * 0.24, size.height * 0.86,
          size.width * 0.34, size.height * 0.99, size.width * 0.66, size.height)
      ..lineTo(0, size.height)
      ..close();
    paint.color = const Color(0x665AB9F2);
    canvas.drawPath(bottom, paint);

    final bottomWave = Path()
      ..moveTo(size.width * 0.43, size.height)
      ..cubicTo(size.width * 0.64, size.height * 0.95,
          size.width * 0.79, size.height * 0.89, size.width, size.height * 0.87)
      ..lineTo(size.width, size.height)
      ..close();
    paint.color = const Color(0x555AE2D1);
    canvas.drawPath(bottomWave, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
