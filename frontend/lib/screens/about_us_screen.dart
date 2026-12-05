import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/bottom_fade_scroll.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  static const Color primaryNavy = Color(0xFF0F172A);
  static const Color surfaceBg = Color(0xFFF8FAFC);

  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // 1. TOP BAR
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: primaryNavy, size: 18),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Text(
                    'About Us',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primaryNavy,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),

            // 2. SCROLLABLE BODY
            Expanded(
              child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ---- SECTION: App identity ----
                    Center(
                      child: Column(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0EA5E9), Color(0xFF0891B2)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0891B2).withValues(alpha: 0.35),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/about_us_icon.png',
                              width: 42,
                              height: 42,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.favorite_rounded, color: Colors.white, size: 42),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'CardioCare AI',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: primaryNavy,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'AI-Powered Cardiovascular Risk Assessment',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: Colors.blueGrey.shade500),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF0082FB).withValues(alpha: 0.2)),
                            ),
                            child: const Text(
                              'Version 1.0.0',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0082FB),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ---- SECTION: Mission ----
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.flag_rounded, color: Colors.blueGrey.shade700, size: 18),
                              const SizedBox(width: 8),
                              const Text(
                                'Our Mission',
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: primaryNavy),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'CardioCare AI uses machine learning to give people early, '
                            'personalized awareness of their cardiovascular risk -- helping '
                            'them make timely lifestyle changes or seek medical consultation '
                            'before a serious issue develops.',
                            style: TextStyle(fontSize: 12.5, height: 1.55, color: Colors.blueGrey.shade600),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ---- SECTION: Meet the developers ----
                    const Text(
                      'Meet the Developers',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryNavy),
                    ),
                    const SizedBox(height: 12),

                    _developerCard(
                      name: 'Ghulam Qadir',
                      initials: 'GQ',
                      color: const Color(0xFF0EA5E9),
                    ),
                    const SizedBox(height: 10),
                    _developerCard(
                      name: 'Noor Malik',
                      initials: 'NM',
                      color: const Color(0xFF8B5CF6),
                    ),

                    const SizedBox(height: 10),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.school_rounded, size: 18, color: Colors.blueGrey.shade400),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Air University, Islamabad (E-9 Campus)\n'
                              'BS Information Technology -- Final Year Project',
                              style: TextStyle(fontSize: 11.5, height: 1.5, color: Colors.blueGrey.shade600),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ---- SECTION: Tech stack ----
                    const Text(
                      'Built With',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryNavy),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _techChip('Flutter', Icons.phone_iphone_rounded, const Color(0xFF0EA5E9)),
                        _techChip('FastAPI', Icons.api_rounded, const Color(0xFF10B981)),
                        _techChip('scikit-learn', Icons.model_training_rounded, const Color(0xFFF59E0B)),
                        _techChip('Firebase', Icons.local_fire_department_rounded, const Color(0xFFEF4444)),
                        _techChip('Gemini AI', Icons.auto_awesome_rounded, const Color(0xFF8B5CF6)),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ---- SECTION: Disclaimer ----
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_rounded, color: Color(0xFFD97706), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'This app is a Final Year Project research tool for '
                              'cardiovascular wellness awareness -- it does not provide '
                              'medical diagnosis. Always consult a qualified doctor for '
                              'health decisions.',
                              style: TextStyle(fontSize: 12, height: 1.4, color: Colors.brown.shade800),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ---- SECTION: Follow Us ----
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF164E63)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '📣 Follow Us for More Cool Projects & Tech Content',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Built by the CoreIT Tech team',
                            style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.65)),
                          ),
                          const SizedBox(height: 16),
                          _socialTile(
                            context: context,
                            icon: Icons.camera_alt_rounded,
                            label: 'Instagram',
                            handle: '@coreit.tech',
                            color: const Color(0xFFE1306C),
                            url: 'https://www.instagram.com/coreit.tech',
                          ),
                          const SizedBox(height: 10),
                          _socialTile(
                            context: context,
                            icon: Icons.facebook_rounded,
                            label: 'Facebook',
                            handle: 'CoreIT Tech',
                            color: const Color(0xFF1877F2),
                            url: 'https://www.facebook.com/share/1AmgLDUnc9/',
                          ),
                          const SizedBox(height: 10),
                          _socialTile(
                            context: context,
                            icon: Icons.play_circle_fill_rounded,
                            label: 'YouTube',
                            handle: 'CoreIT Tech',
                            color: const Color(0xFFFF0000),
                            url: 'https://www.youtube.com/channel/UCMzACb-lwCjc7GGw6vsYUdQ',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),
                    Center(
                      child: Text(
                        '© 2026 CoreIT Tech. All rights reserved.',
                        style: TextStyle(fontSize: 10.5, color: Colors.grey.shade400),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
          ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // 🧱 HELPERS
  // -------------------------------------------------------------
  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _developerCard({
    required String name,
    required String initials,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: primaryNavy),
                ),
                const SizedBox(height: 2),
                Text(
                  'Co-Developer, FYP',
                  style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade400),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _techChip(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _socialTile({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String handle,
    required Color color,
    required String url,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openLink(context, url),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  Text(
                    handle,
                    style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_outward_rounded, size: 15, color: Colors.white.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}
