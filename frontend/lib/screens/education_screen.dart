import 'package:flutter/material.dart';
import 'emergency_guide_screen.dart';
import 'heart_healthy_nutrition_screen.dart';
import 'cardio_exercise_routine_screen.dart';
import 'widgets/app_bottom_nav.dart';
import 'widgets/bottom_fade_scroll.dart';

class EducationScreen extends StatefulWidget {
  const EducationScreen({super.key});

  @override
  State<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends State<EducationScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // A small curated set of cardiovascular facts (AHA/WHO/Mayo Clinic style
  // guidance, paraphrased). Rotates deterministically by day-of-year, so
  // it's genuinely different tomorrow with zero backend/network dependency.
  static const List<String> _clinicalFacts = [
    "30 minutes of brisk daily walking reduces the risk of cardiovascular events by up to 35%. Pair it with low sodium intake for optimal blood pressure regulation.",
    "Keeping daily sodium intake under 2,300 mg (about one teaspoon of salt) can meaningfully lower blood pressure in most adults within a few weeks.",
    "Just 2.5 hours of moderate aerobic activity per week is enough to noticeably lower your long-term risk of heart disease.",
    "Quitting smoking can cut your risk of coronary heart disease by roughly half within just one year.",
    "Chronic stress raises cortisol and blood pressure over time; even 10 minutes of daily mindfulness or deep breathing can help protect your heart.",
    "Getting 7-9 hours of quality sleep each night is linked to lower rates of hypertension and irregular heart rhythms.",
    "Eating fatty fish like salmon or mackerel twice a week supplies omega-3s that help reduce triglycerides and inflammation.",
    "Losing just 5-10% of body weight can significantly improve blood pressure, cholesterol, and blood sugar levels.",
    "A resting heart rate consistently above 100 bpm (tachycardia) or persistent irregular beats should always be checked by a doctor.",
    "Fiber-rich foods -- oats, beans, and vegetables -- help lower LDL ('bad') cholesterol by binding to it in the digestive tract.",
    "Limiting alcohol to no more than one drink a day for women and two for men helps protect against high blood pressure and irregular heartbeat.",
    "Sitting for long, uninterrupted stretches raises cardiovascular risk even in people who exercise regularly -- standing or walking briefly every hour helps offset it.",
  ];

  String _todaysFact() {
    final now = DateTime.now();
    final startOfYear = DateTime(now.year, 1, 1);
    final dayOfYear = now.difference(startOfYear).inDays;
    return _clinicalFacts[dayOfYear % _clinicalFacts.length];
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F2042);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: BottomFadeScroll(
          fadeColor: surfaceBg,
          child: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // -------------------------------------------------------------
              // 🔝 TOP HEADER BAR
              // -------------------------------------------------------------
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Image.asset(
                          'assets/images/health_education_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            // Falls back to a Material icon if the flat icon
                            // file hasn't been added/renamed yet.
                            return const Icon(Icons.favorite_rounded, color: primaryNavy, size: 18);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "CardioCare AI",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: primaryNavy,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.25)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.health_and_safety_rounded, color: Color(0xFF0284C7), size: 16),
                        SizedBox(width: 6),
                        Text(
                          "Health Hub",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // -------------------------------------------------------------
              // 📝 TITLE & SUBTITLE
              // -------------------------------------------------------------
              const Text(
                'Health Education &\nEmergency Safety',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: primaryNavy,
                  height: 1.2,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Recognize cardiovascular warning signs, optimize dietary choices, and maintain active heart safety.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.blueGrey.shade600,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 22),

              // -------------------------------------------------------------
              // 🎴 INTERACTIVE MODULE CARDS
              // -------------------------------------------------------------

              // 1. EMERGENCY GUIDE
              _buildEducationCard(
                title: "Emergency Guide",
                subtitle: "Recognize signs, stroke alerts & 1122 protocol.",
                badge: "CRITICAL",
                icon: Icons.emergency_rounded,
                iconAsset: 'assets/images/emergency_guide_icon.png',
                gradientColors: const [Color(0xFF0F2042), Color(0xFF1E3E62)],
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EmergencyGuideScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),

              // 2. HEART HEALTHY NUTRITION
              _buildEducationCard(
                title: "Heart-Healthy Nutrition",
                subtitle: "Lower blood pressure, reduce cholesterol & DASH diet.",
                badge: "DIET & FOOD",
                icon: Icons.restaurant_rounded,
                iconAsset: 'assets/images/heart_healthy_nutrition_icon.png',
                gradientColors: const [Color(0xFF0284C7), Color(0xFF0EA5E9)],
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const HeartHealthyNutritionScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),

              // 3. CARDIO EXERCISE ROUTINE
              _buildEducationCard(
                title: "Cardio Exercise Routine",
                subtitle: "Safe workout schedules, 150m weekly goals & safe zones.",
                badge: "ACTIVITY",
                icon: Icons.directions_run_rounded,
                iconAsset: 'assets/images/cardio_exercise_routine_icon.png',
                gradientColors: const [Color(0xFF059669), Color(0xFF10B981)],
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CardioExerciseRoutineScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 22),

              // -------------------------------------------------------------
              // 💡 DAILY FACT BOX
              // -------------------------------------------------------------
              Container(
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: Image.asset(
                          'assets/images/daily_fact_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            // Falls back to a Material icon if the flat icon
                            // file hasn't been added/renamed yet.
                            return const Icon(
                              Icons.lightbulb_rounded,
                              color: Color(0xFFD97706),
                              size: 22,
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Daily Clinical Fact",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _todaysFact(),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.blueGrey.shade700,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
          ),
        ),
      ),

      // -------------------------------------------------------------
      // 🧭 BOTTOM NAVIGATION BAR
      // -------------------------------------------------------------
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 3),
    );
  }

  Widget _buildEducationCard({
    required String title,
    required String subtitle,
    required String badge,
    required IconData icon,
    required List<Color> gradientColors,
    required VoidCallback onTap,
    String? iconAsset,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: gradientColors.last.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 16.0),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: iconAsset == null
                        ? Icon(icon, color: Colors.white, size: 24)
                        : Image.asset(
                            iconAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              // Falls back to the Material icon if the flat
                              // icon file hasn't been added/renamed yet.
                              return Icon(icon, color: Colors.white, size: 24);
                            },
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          badge,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          fontWeight: FontWeight.w400,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.white,
                    size: 13,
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