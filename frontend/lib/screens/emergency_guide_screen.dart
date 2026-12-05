import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:lottie/lottie.dart';
import 'widgets/bottom_fade_scroll.dart';
import 'widgets/horizontal_scroll_indicator.dart';
import 'offline_video_player_screen.dart';

class EmergencyGuideScreen extends StatefulWidget {
  const EmergencyGuideScreen({super.key});

  @override
  State<EmergencyGuideScreen> createState() => _EmergencyGuideScreenState();
}

class _EmergencyGuideScreenState extends State<EmergencyGuideScreen> {
  // Controller shared between the horizontal video carousel and the
  // scroll-position indicator bar rendered just beneath it.
  final ScrollController _videoScrollController = ScrollController();

  @override
  void dispose() {
    _videoScrollController.dispose();
    super.dispose();
  }

  // Direct Phone Dialpad Launcher
  Future<void> _callEmergency1122() async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: '1122',
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  // Direct YouTube Launcher
  Future<void> _launchYouTubeVideo(String url) async {
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F2042);
    const Color accentCyan = Color(0xFF0EA5E9);
    const Color surfaceBg = Color(0xFFF8FAFC);

    // List of 7 Educational Tutorials
    final List<Map<String, String>> tutorials = [
      {
        'title': 'How to Perform CPR',
        'subtitle': 'Step-by-step CPR guide',
        'duration': '3:51',
        'url': 'https://youtu.be/Plse2FOkV4Q',
        'thumbnail': 'https://img.youtube.com/vi/Plse2FOkV4Q/hqdefault.jpg',
      },
      {
        'title': 'Heart Attack Warning Signs',
        'subtitle': 'Recognize critical symptoms',
        'duration': '1:00',
        'url': 'https://youtu.be/RWURCIDYMmk',
        'thumbnail': 'https://img.youtube.com/vi/RWURCIDYMmk/hqdefault.jpg',
      },
      {
        'title': 'How to Use an AED',
        'subtitle': 'Defibrillator instructions',
        'duration': '4:30',
        'url': 'https://youtu.be/2VxVQ2expR0',
        'thumbnail': 'https://img.youtube.com/vi/2VxVQ2expR0/hqdefault.jpg',
      },
      {
        'title': 'First Aid for Cardiac Arrest',
        'subtitle': 'Immediate bystander actions',
        'duration': '3:15',
        'url': 'https://youtu.be/uHpN1FQ-Hvo',
        'thumbnail': 'https://img.youtube.com/vi/uHpN1FQ-Hvo/hqdefault.jpg',
      },
      {
        'title': 'Choking & Airway Relief',
        'subtitle': 'Emergency airway clearing',
        'duration': '2:45',
        'url': 'https://youtu.be/XkwgN6WcSOo',
        'thumbnail': 'https://img.youtube.com/vi/XkwgN6WcSOo/hqdefault.jpg',
      },
      {
        'title': 'Chest Pain Diagnosis Guide',
        'subtitle': 'When to rush to the ER',
        'duration': '5:10',
        'url': 'https://youtu.be/YKwWR2z2u_M',
        'thumbnail': 'https://img.youtube.com/vi/YKwWR2z2u_M/hqdefault.jpg',
      },
      {
        'title': 'Recovery Position Steps',
        'subtitle': 'Safely positioning patient',
        'duration': '3:20',
        'url': 'https://youtu.be/NC4hN0mTRsY',
        'thumbnail': 'https://img.youtube.com/vi/NC4hN0mTRsY/hqdefault.jpg',
      },
    ];

    // Video(s) bundled inside the app itself -- watchable with zero
    // internet connection. Keep this list short: only the clip(s) that
    // matter most in a real emergency belong here, not the full library.
    final List<Map<String, String>> offlineTutorials = [
      {
        'title': 'How to Perform CPR',
        'subtitle': 'Available without internet',
        'assetPath': 'assets/videos/cpr_emergency_offline.mp4',
        'thumbnail': 'assets/images/cpr_offline_thumb.jpg',
      },
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // -------------------------------------------------------------
          // 🔝 APP BAR HEADER WITH BACK TO DASHBOARD BUTTON
          // -------------------------------------------------------------
          SliverAppBar(
            pinned: true,
            expandedHeight: 140.0,
            backgroundColor: primaryNavy,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
              tooltip: 'Back to Dashboard',
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline_rounded, color: Colors.white70),
                onPressed: () => _showDisclaimer(context),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 56, bottom: 16, right: 16),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: Lottie.asset(
                      'assets/animations/emergency_guide.json',
                      fit: BoxFit.contain,
                      repeat: true,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.emergency_rounded, color: Color(0xFFEF4444), size: 24);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Emergency Guide',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Recognize the signs. Act quickly. Save a life.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0B192C), Color(0xFF1E3E62)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),

          // -------------------------------------------------------------
          // 📋 MAIN SCROLLABLE BODY
          // -------------------------------------------------------------
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. EMERGENCY TYPE CARDS (Heart Attack vs Cardiac Arrest)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildConditionCard(
                          title: 'HEART ATTACK',
                          icon: Icons.favorite_rounded,
                          accentColor: const Color(0xFFEF4444),
                          points: const [
                            'Chest pressure or pain',
                            'Shortness of breath',
                            'Cold sweating',
                            'Pain in arm, jaw, neck',
                            'Nausea or dizziness',
                          ],
                          buttonText: 'Learn Signs',
                          onTap: () => _showConditionDialog(
                            context,
                            'Heart Attack',
                            'A Heart Attack is caused when blood flow to a part of the heart muscle is blocked.',
                            const Color(0xFFEF4444),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildConditionCard(
                          title: 'CARDIAC ARREST',
                          icon: Icons.monitor_heart_rounded,
                          accentColor: const Color(0xFF2563EB),
                          points: const [
                            'Sudden collapse',
                            'Unresponsive',
                            'No normal breathing',
                            'No pulse',
                            'Only gasping sounds',
                          ],
                          buttonText: 'What to Do',
                          onTap: () => _showConditionDialog(
                            context,
                            'Cardiac Arrest',
                            'Cardiac Arrest occurs when the electrical system malfunctions and heart pumping abruptly stops.',
                            const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 2. 🚨 DIRECT PHONE CALL 1122 BANNER
                  _buildEmergencyCallBanner(),

                  const SizedBox(height: 24),

                  // 3. DO's & DON'Ts SECTION
                  const Text(
                    "Immediate Actions",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildActionList(
                          title: "DO",
                          isDo: true,
                          color: const Color(0xFF10B981),
                          items: const [
                            "Keep person calm & seated.",
                            "Call 1122 immediately.",
                            "Stay with the person.",
                            "Start CPR if unresponsive.",
                            "Use an AED if accessible.",
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildActionList(
                          title: "DON'T",
                          isDo: false,
                          color: const Color(0xFFF43F5E),
                          items: const [
                            "Don't leave them alone.",
                            "Don't let them drive.",
                            "Don't delay calling 1122.",
                            "Don't give food or water.",
                            "Don't give unprescribed pills.",
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // 4. STEP-BY-STEP VERTICAL TIMELINE
                  const Row(
                    children: [
                      Icon(Icons.assignment_outlined, color: primaryNavy, size: 22),
                      SizedBox(width: 8),
                      Text(
                        "Step-by-Step Response Protocol",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildTimelineStep(
                    step: "01",
                    title: "Check Responsiveness",
                    desc: "Tap the shoulders firmly and ask loudly: 'Are you okay?'",
                    icon: Icons.touch_app_rounded,
                    isLast: false,
                  ),
                  _buildTimelineStep(
                    step: "02",
                    title: "Check Breathing",
                    desc: "Look for chest rise. If not breathing normally or only gasping, treat as an emergency.",
                    icon: Icons.air_rounded,
                    isLast: false,
                  ),
                  _buildTimelineStep(
                    step: "03",
                    title: "Call Rescue 1122",
                    desc: "Call 1122 immediately on speakerphone or direct someone nearby to call.",
                    icon: Icons.phone_in_talk_rounded,
                    isLast: false,
                  ),
                  _buildTimelineStep(
                    step: "04",
                    title: "Start CPR Immediately",
                    desc: "Place hands on center of chest. Push hard and fast at 100-120 beats per minute.",
                    icon: Icons.healing_rounded,
                    isLast: false,
                  ),
                  _buildTimelineStep(
                    step: "05",
                    title: "Use an AED",
                    desc: "If an AED is available, switch it on and follow automated voice instructions.",
                    icon: Icons.electric_bolt_rounded,
                    isLast: false,
                  ),
                  _buildTimelineStep(
                    step: "06",
                    title: "Continue Until Help Arrives",
                    desc: "Maintain continuous compressions until Rescue 1122 paramedics take over.",
                    icon: Icons.local_hospital_rounded,
                    isLast: true,
                  ),

                  const SizedBox(height: 28),

                  // 5. 🎥 HORIZONTAL YOUTUBE VIDEO TUTORIALS CAROUSEL
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.play_circle_filled_rounded,
                          color: Color(0xFFDC2626),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "LEARN EMERGENCY RESPONSE",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  SizedBox(
                    height: 225,
                    child: ListView.separated(
                      controller: _videoScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: tutorials.length,
                      separatorBuilder: (ctx, idx) => const SizedBox(width: 14),
                      itemBuilder: (ctx, idx) {
                        final vid = tutorials[idx];
                        return _buildVideoCard(
                          title: vid['title']!,
                          subtitle: vid['subtitle']!,
                          duration: vid['duration']!,
                          thumbnailUrl: vid['thumbnail']!,
                          onTap: () => _launchYouTubeVideo(vid['url']!),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  HorizontalScrollIndicator(controller: _videoScrollController),

                  const SizedBox(height: 28),

                  // 6. 📴 AVAILABLE OFFLINE -- bundled video(s), no internet needed
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.wifi_off_rounded,
                          color: Color(0xFF16A34A),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "AVAILABLE OFFLINE",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "No internet? These videos still work.",
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade400),
                  ),
                  const SizedBox(height: 14),

                  ...offlineTutorials.map(
                    (vid) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildOfflineVideoCard(
                        context: context,
                        title: vid['title']!,
                        subtitle: vid['subtitle']!,
                        assetPath: vid['assetPath']!,
                        thumbnailAsset: vid['thumbnail'],
                      ),
                    ),
                  ),

                  const SizedBox(height: 35),
                ],
              ),
            ),
          ),
        ],
      ),
          ),
    );
  }

  // -------------------------------------------------------------
  // 🧱 HELPER WIDGETS
  // -------------------------------------------------------------

  Widget _buildVideoCard({
    required String title,
    required String subtitle,
    required String duration,
    required String thumbnailUrl,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail Header with Play Button & Duration Badge
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: Image.network(
                      thumbnailUrl,
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (ctx, err, stack) => Container(
                        height: 120,
                        color: const Color(0xFF0F2042),
                        alignment: Alignment.center,
                        child: const Icon(Icons.videocam_rounded, color: Colors.white54, size: 36),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        duration,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Body Details
              Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F2042),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.blueGrey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Text(
                          "Watch Video",
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 10,
                          color: Color(0xFFDC2626),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineVideoCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String assetPath,
    String? thumbnailAsset,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OfflineVideoPlayerScreen(
                  title: title,
                  assetPath: assetPath,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                // A real thumbnail if one was supplied (bundled as a local
                // asset -- never a network image, so this card never
                // depends on an internet connection); otherwise fall back
                // to a plain play icon so nothing breaks if the image is
                // missing.
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: thumbnailAsset != null
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                thumbnailAsset,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildOfflineThumbFallback(),
                              ),
                              Container(color: Colors.black.withValues(alpha: 0.18)),
                              const Center(
                                child: Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ],
                          )
                        : _buildOfflineThumbFallback(),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F2042),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.wifi_off_rounded, size: 12, color: Color(0xFF16A34A)),
                          const SizedBox(width: 4),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF16A34A)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Color(0xFFDC2626),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Plain play-icon block shown when no local thumbnail image was
  /// supplied for an offline video (or the supplied asset failed to
  /// load) -- keeps the card looking intentional either way.
  Widget _buildOfflineThumbFallback() {
    return Container(
      color: const Color(0xFF0F2042),
      alignment: Alignment.center,
      child: const Icon(
        Icons.play_circle_fill_rounded,
        color: Colors.white,
        size: 30,
      ),
    );
  }

  Widget _buildConditionCard({
    required String title,
    required IconData icon,
    required Color accentColor,
    required List<String> points,
    required String buttonText,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.2), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: accentColor.withValues(alpha: 0.12),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...points.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 5, right: 6),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade600,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      p,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.blueGrey.shade800,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 34,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.zero,
              ),
              child: Text(
                buttonText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmergencyCallBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red.shade50, Colors.orange.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.red.withValues(alpha: 0.15),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              color: Color(0xFFDC2626),
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "NEED IMMEDIATE HELP?",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF991B1B),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  "Call Rescue 1122 Dispatch",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _callEmergency1122,
            icon: const Icon(Icons.phone_rounded, size: 16, color: Colors.white),
            label: const Text(
              "CALL 1122",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionList({
    required String title,
    required bool isDo,
    required Color color,
    required List<String> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDo ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: color,
                size: 20,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isDo ? Icons.check_rounded : Icons.close_rounded,
                    color: color,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.blueGrey.shade800,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineStep({
    required String step,
    required String title,
    required String desc,
    required IconData icon,
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F2042),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  step,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: Colors.grey.shade300,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              margin: EdgeInsets.only(bottom: isLast ? 0 : 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F2042),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          desc,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.blueGrey.shade700,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(icon, color: const Color(0xFF0EA5E9), size: 22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showConditionDialog(BuildContext context, String title, String body, Color color) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.info_rounded, color: color),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(body, style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Got It"),
          ),
        ],
      ),
    );
  }

  void _showDisclaimer(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Medical Disclaimer", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text(
          "This guide is for rapid informational reference only and does not substitute for certified first-aid training or direct emergency medical services. Always contact Rescue 1122 immediately in life-threatening scenarios.",
          style: TextStyle(fontSize: 12.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }
}