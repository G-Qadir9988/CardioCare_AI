import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      Navigator.pushReplacementNamed(context, '/home');
                    },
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
                  const SizedBox(width: 40), // Balance top bar alignment
                ],
              ),
              const SizedBox(height: 20),

              // 2. Diet Plan Card (Soft Mint Background)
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

              // 3. Exercise Plan Card (Soft Blue Background)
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

              // 4. Lifestyle Tips Card (Soft Peach/Orange Background)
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

      // 5. Bottom Navigation Bar (Education selected at index 3)
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 3, // Education / Recommendations tab active
        onTap: (index) {
  if (index == 0) {
    Navigator.pushReplacementNamed(context, '/home');
  } else if (index == 1) {
    Navigator.pushReplacementNamed(context, '/history');
  } else if (index == 2) {
    Navigator.pushReplacementNamed(context, '/chat');
  } else if (index == 3) {
    Navigator.pushReplacementNamed(context, '/education');
  } else if (index == 4) {
    Navigator.pushReplacementNamed(context, '/profile'); // Navigates to Profile
  }
},
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0082FB),
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_filled),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_outlined),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_box_outlined),
            label: 'Education',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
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
          // Bullet points and titles column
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

          // Lottie Animation Container with Fallback Icon
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 110,
              child: Lottie.asset(
                lottieAssetPath,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  // Displays fallback icon if JSON file isn't added to assets yet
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