import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class RecommendationsScreen extends StatelessWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const Text(
                    'Recommendations',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
              const SizedBox(height: 20),

              // Diet Plan
              _buildRecommendationCard(
                title: 'Diet Plan',
                bgColor: const Color(0xFFE8F8F5),
                bulletColor: Colors.redAccent,
                items: [
                  'Low salt diet',
                  'Eat more fruits & vegetables',
                  'Avoid junk and fried food',
                ],
                lottieAssetPath: 'assets/animations/diet.json',
                fallbackIcon: Icons.restaurant_rounded,
                fallbackIconColor: Colors.green.shade700,
              ),
              const SizedBox(height: 16),

              // Exercise Plan
              _buildRecommendationCard(
                title: 'Exercise Plan',
                bgColor: const Color(0xFFEBF3FE),
                bulletColor: const Color(0xFF0082FB),
                items: [
                  '30 min walking daily',
                  'Light cardio exercise',
                  'Yoga & breathing',
                ],
                lottieAssetPath: 'assets/animations/exercise.json',
                fallbackIcon: Icons.directions_run_rounded,
                fallbackIconColor: const Color(0xFF0082FB),
              ),
              const SizedBox(height: 16),

              // Lifestyle Tips
              _buildRecommendationCard(
                title: 'Lifestyle Tips',
                bgColor: const Color(0xFFFFF6ED),
                bulletColor: Colors.orange.shade800,
                items: [
                  'Sleep 7-8 hours daily',
                  'Drink 2-3L water',
                  'Reduce stress',
                ],
                lottieAssetPath: 'assets/animations/lifestyle.json',
                fallbackIcon: Icons.self_improvement_rounded,
                fallbackIconColor: Colors.orange.shade700,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecommendationCard({
    required String title,
    required Color bgColor,
    required Color bulletColor,
    required List<String> items,
    required String lottieAssetPath,
    required IconData fallbackIcon,
    required Color fallbackIconColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 12),
                ...items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 6, right: 8),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: bulletColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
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
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 110,
              child: Lottie.asset(
                lottieAssetPath,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Icon(
                      fallbackIcon,
                      size: 70,
                      color: fallbackIconColor,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}