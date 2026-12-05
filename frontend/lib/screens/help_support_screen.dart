import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/bottom_fade_scroll.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  int? _expandedGuideIndex;
  int? _expandedFaqIndex;

  static const Color primaryNavy = Color(0xFF0F172A);
  static const Color primaryBlue = Color(0xFF0082FB);
  static const Color surfaceBg = Color(0xFFF8FAFC);

  // -------------------------------------------------------------
  // Content: "How CardioCare AI Works" -- user manual entries
  // -------------------------------------------------------------
  final List<Map<String, dynamic>> _guideItems = [
    {
      'icon': Icons.favorite_rounded,
      'iconAsset': 'assets/images/health_overview_icon.png',
      'color': const Color(0xFF0EA5E9),
      'title': 'Health Overview (Home)',
      'body':
          'Your Home dashboard shows a 7-day rolling average of your blood '
          'pressure, glucose, and cardiovascular risk score -- calculated from '
          'your recent prediction records, so a single unusual reading doesn\'t '
          'skew your overall picture.',
    },
    {
      'icon': Icons.auto_awesome_rounded,
      'iconAsset': 'assets/images/ai_prediction_icon.png',
      'color': const Color(0xFF8B5CF6),
      'title': 'AI Prediction',
      'body':
          'On the "Add Health Data" screen, enter your current vitals (blood '
          'pressure, cholesterol, glucose, lifestyle habits). A trained ML model '
          'analyzes these and returns your Cardiovascular Disease (CVD) risk as a '
          'probability percentage and a risk band: Low, Moderate, or High.',
    },
    {
      'icon': Icons.insights_rounded,
      'iconAsset': 'assets/images/average_trends_icon.png',
      'color': const Color(0xFF10B981),
      'title': 'Average Prediction & Trends',
      'body':
          'The risk shown on your Home screen is not just your latest result -- '
          'it\'s an average across your last 7 days of predictions, giving a more '
          'stable picture. Visit the History tab to see how your readings have '
          'changed over time.',
    },
    {
      'icon': Icons.eco_rounded,
      'iconAsset': 'assets/images/personalized_recommendations_icon.png',
      'color': const Color(0xFF059669),
      'title': 'Personalized Recommendations',
      'body':
          'After every prediction, you get diet, exercise, and lifestyle tips '
          'tailored to your risk level and the actual values you entered (like '
          'blood pressure or cholesterol) -- not generic advice.',
    },
    {
      'icon': Icons.chat_bubble_rounded,
      'iconAsset': 'assets/images/ai_chat_assistant_icon.png',
      'color': const Color(0xFF0284C7),
      'title': 'AI Chat Assistant',
      'body':
          'Ask the AI assistant anything about heart health, diet, or exercise '
          '-- by typing or using the microphone for voice input. It\'s here to '
          'guide you, not replace a doctor.',
    },
    {
      'icon': Icons.warning_amber_rounded,
      'iconAsset': 'assets/images/emergency_guide_icon.png',
      'color': const Color(0xFFEF4444),
      'title': 'Emergency Guide',
      'body':
          'Quick, offline-accessible first-aid information for cardiac '
          'emergencies like heart attacks and CPR -- for reference only, always '
          'call emergency services first in a real emergency.',
    },
    {
      'icon': Icons.notifications_active_rounded,
      'iconAsset': 'assets/images/alerts_notifications_icon.png',
      'color': const Color(0xFFD97706),
      'title': 'Alerts & Notifications',
      'body':
          'If a prediction comes back High risk, you\'ll get a push notification '
          'immediately -- even if the app is closed -- so you never miss a '
          'critical result.',
    },
  ];

  // -------------------------------------------------------------
  // Content: FAQs
  // -------------------------------------------------------------
  final List<Map<String, String>> _faqItems = [
    {
      'q': 'How accurate is the AI prediction?',
      'a':
          'The model is trained on a clinical cardiovascular dataset and evaluated '
          'against multiple algorithms to pick the best performer. However, it is '
          'a statistical estimate, not a clinical diagnosis -- accuracy can vary '
          'person to person.',
    },
    {
      'q': 'Is this app a replacement for a doctor?',
      'a':
          'No. CardioCare AI is a wellness and awareness tool, not a medical '
          'device. Always consult a qualified healthcare professional for '
          'diagnosis, treatment, or emergencies.',
    },
    {
      'q': 'Where is my data stored?',
      'a':
          'Your health records are securely stored in Firebase Firestore, scoped '
          'strictly to your account. No other user can access your data.',
    },
    {
      'q': 'Why am I not receiving notifications?',
      'a':
          'Make sure notification permissions are enabled for the app in your '
          'device settings, and that you have a stable internet connection when '
          'a prediction is made.',
    },
  ];

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color tealHeaderBg = Color(0xFF0A2E36);
    const Color primaryTeal = Color(0xFF00A3B5);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Dark Teal Top Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: primaryTeal.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset(
                      'assets/images/help_support_icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.help_outline_rounded, color: primaryTeal, size: 20),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Help & Support',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'A quick guide to every feature in the app.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF2FD1E5),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_user_outlined, color: primaryTeal, size: 24),
                  const SizedBox(width: 6),
                ],
              ),
            ),

            // 2. Main Body Container (white rounded top, over the teal bg)
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: surfaceBg,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // ---- SECTION: How the app works ----
                    const Text(
                      'How CardioCare AI Works',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'A quick guide to every feature in the app.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade500),
                    ),
                    const SizedBox(height: 14),

                    for (int i = 0; i < _guideItems.length; i++) ...[
                      _buildGuideCard(i),
                      const SizedBox(height: 10),
                    ],

                    const SizedBox(height: 12),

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
                              'CardioCare AI is a Final Year Project research tool for '
                              'cardiovascular wellness awareness -- it does not provide '
                              'medical diagnosis. Always consult a qualified doctor for '
                              'health decisions.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: Colors.brown.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ---- SECTION: FAQs ----
                    const Text(
                      'Frequently Asked Questions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 14),

                    for (int i = 0; i < _faqItems.length; i++) ...[
                      _buildFaqCard(i),
                      const SizedBox(height: 10),
                    ],

                    const SizedBox(height: 24),

                    // ---- SECTION: Contact / Follow Us ----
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
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildSocialTile(
                            icon: Icons.camera_alt_rounded,
                            label: 'Instagram',
                            handle: '@coreit.tech',
                            color: const Color(0xFFE1306C),
                            url: 'https://www.instagram.com/coreit.tech',
                          ),
                          const SizedBox(height: 10),
                          _buildSocialTile(
                            icon: Icons.facebook_rounded,
                            label: 'Facebook',
                            handle: 'CoreIT Tech',
                            color: const Color(0xFF1877F2),
                            url: 'https://www.facebook.com/share/1AmgLDUnc9/',
                          ),
                          const SizedBox(height: 10),
                          _buildSocialTile(
                            icon: Icons.play_circle_fill_rounded,
                            label: 'YouTube',
                            handle: 'CoreIT Tech',
                            color: const Color(0xFFFF0000),
                            url: 'https://www.youtube.com/channel/UCMzACb-lwCjc7GGw6vsYUdQ',
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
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
  // 🧱 HELPER: expandable "how it works" card
  // -------------------------------------------------------------
  Widget _buildGuideCard(int index) {
    final item = _guideItems[index];
    final bool isExpanded = _expandedGuideIndex == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isExpanded ? (item['color'] as Color).withValues(alpha: 0.35) : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              setState(() {
                _expandedGuideIndex = isExpanded ? null : index;
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (item['color'] as Color).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(9),
                    child: item['iconAsset'] == null
                        ? Icon(item['icon'] as IconData, color: item['color'] as Color, size: 20)
                        : Image.asset(
                            item['iconAsset'] as String,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              item['icon'] as IconData,
                              color: item['color'] as Color,
                              size: 20,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item['title'] as String,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: primaryNavy,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  item['body'] as String,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: Colors.blueGrey.shade600,
                  ),
                ),
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 🧱 HELPER: expandable FAQ card
  // -------------------------------------------------------------
  Widget _buildFaqCard(int index) {
    final item = _faqItems[index];
    final bool isExpanded = _expandedFaqIndex == index;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              setState(() {
                _expandedFaqIndex = isExpanded ? null : index;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.help_outline_rounded, size: 17, color: Colors.grey.shade400),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item['q']!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: primaryNavy,
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.remove_rounded : Icons.add_rounded,
                    size: 18,
                    color: Colors.grey.shade500,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(41, 0, 14, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  item['a']!,
                  style: TextStyle(fontSize: 12, height: 1.5, color: Colors.blueGrey.shade600),
                ),
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 🧱 HELPER: social link tile
  // -------------------------------------------------------------
  Widget _buildSocialTile({
    required IconData icon,
    required String label,
    required String handle,
    required Color color,
    required String url,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openLink(url),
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
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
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
