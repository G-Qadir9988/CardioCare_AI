import 'package:flutter/material.dart';
import 'emergency_guide_screen.dart';

class EducationScreen extends StatelessWidget {
  const EducationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              const Text(
                'Health Education &\nEmergency Safety',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2042),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Learn how to recognize cardiovascular risks and respond effectively.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.blueGrey,
                ),
              ),
              const SizedBox(height: 24),

              // 1. EMERGENCY GUIDE CARD
              _buildEducationCard(
                context: context,
                title: "Emergency Guide",
                subtitle: "Recognize the signs. Act quickly. Save a life.",
                icon: Icons.emergency_rounded,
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

              const SizedBox(height: 16),

              // 2. DIET & NUTRITION CARD
              _buildEducationCard(
                context: context,
                title: "Heart-Healthy Nutrition",
                subtitle: "Foods to lower blood pressure & cholesterol.",
                icon: Icons.restaurant_rounded,
                gradientColors: const [Color(0xFF0284C7), Color(0xFF0EA5E9)],
                onTap: () {},
              ),

              const SizedBox(height: 16),

              // 3. PHYSICAL ACTIVITY CARD
              _buildEducationCard(
                context: context,
                title: "Cardio Exercise Routine",
                subtitle: "Safe daily exercise recommendations.",
                icon: Icons.directions_run_rounded,
                gradientColors: const [Color(0xFF059669), Color(0xFF10B981)],
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEducationCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 18.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white70,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}