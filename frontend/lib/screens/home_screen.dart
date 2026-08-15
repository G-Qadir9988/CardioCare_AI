import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header (User Greeting & Notification Badge)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFFE2E8F0),
                        child: Icon(Icons.smart_toy_outlined, color: Color(0xFF0082FB)),
                      ),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hello, Ali 👋',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Good morning! Take care of your heart 💙',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Stack(
                    children: [
                      // Update in home_screen.dart:
             IconButton(
              onPressed: () {
    // Navigates to Alerts & Notifications screen
          Navigator.pushNamed(context, '/notifications');
        },
       icon: const Icon(Icons.notifications_none_rounded, size: 28),
          ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Text(
                            '1',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 2. Health Overview Card (Dark Gradient)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A4D68), Color(0xFF088395), Color(0xFF051923)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1F0A4D68),
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Health Overview',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Today, 20 May 2025',
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                        // Pulsing Heart Graphic Container
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: Color(0xFF00E5FF),
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Metrics Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetric(
                          icon: Icons.favorite,
                          label: 'Heart Rate',
                          value: '78',
                          unit: 'BPM',
                        ),
                        Container(height: 40, width: 1, color: Colors.white24),
                        _buildMetric(
                          icon: Icons.water_drop,
                          label: 'Blood Pressure',
                          value: '120/80',
                          unit: 'mmHg',
                        ),
                        Container(height: 40, width: 1, color: Colors.white24),
                        _buildMetric(
                          icon: Icons.bloodtype,
                          label: 'Blood Sugar',
                          value: '98',
                          unit: 'mg/dL',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Risk Level Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Risk Level',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
  'MEDIUM',
  style: TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800, // <-- Fixed here
    color: Colors.orangeAccent,
  ),
),
                        SizedBox(height: 4),
                        Text(
                          'Keep monitoring your health',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                    // Semi-circle gauge representation
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 80,
                          height: 80,
                          child: CircularProgressIndicator(
                            value: 0.6,
                            strokeWidth: 8,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.orangeAccent),
                          ),
                        ),
                        const Text(
                          '60%',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
// 4. Quick Actions Title
const Text(
  'Quick Actions',
  style: TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.bold,
    color: Color(0xFF0F172A),
  ),
),
const SizedBox(height: 16),

// Quick Action Icons Grid with Navigation
Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
    // 1. Add Data -> AddHealthDataScreen
    GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, '/add_data');
      },
      child: _buildQuickAction(
        Icons.add_circle_outline,
        'Add Data',
        const Color(0xFFE6FFFA),
        const Color(0xFF00B5D8),
      ),
    ),

    // 2. AI Analysis -> ChatScreen
    // Under Quick Actions in home_screen.dart:
GestureDetector(
  onTap: () {
    Navigator.pushNamed(context, '/ai_prediction'); // Navigates to AI Prediction Result Screen
  },
  child: _buildQuickAction(
    Icons.analytics_outlined,
    'AI Analysis',
    const Color(0xFFEBF8FF),
    const Color(0xFF3182CE),
  ),
),

    // 3. Reports -> HistoryScreen
    GestureDetector(
      onTap: () {
        Navigator.pushReplacementNamed(context, '/history');
      },
      child: _buildQuickAction(
        Icons.assignment_outlined,
        'Reports',
        const Color(0xFFFFFAF0),
        const Color(0xFFDD6B20),
      ),
    ),

    // 4. AI Assistant -> ChatScreen
    GestureDetector(
      onTap: () {
        Navigator.pushReplacementNamed(context, '/chat');
      },
      child: _buildQuickAction(
        Icons.chat_bubble_outline,
        'AI Assistant',
        const Color(0xFFF3E8FF),
        const Color(0xFF805AD5),
      ),
    ),

    // 5. Emergency -> Notifications / Emergency Alert Screen
    GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, '/notifications');
      },
      child: _buildQuickAction(
        Icons.medical_services_outlined,
        'Emergency',
        const Color(0xFFFF5252).withValues(alpha: 0.1),
        Colors.redAccent,
      ),
    ),
  ],
),
            
            ],
          ),
        ),
      ),

      // 5. Bottom Navigation Bar
   bottomNavigationBar: BottomNavigationBar(
  currentIndex: _selectedIndex,

  ///////////////////////////////////////updayte bottom  navigation bar
  // In BottomNavigationBar onTap:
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

  Widget _buildMetric({
    required IconData icon,
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF00E5FF), size: 20),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          unit,
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildQuickAction(IconData icon, String label, Color bgColor, Color iconColor) {
    return Column(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: iconColor, size: 26),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF0F172A)),
        ),
      ],
    );
  }
}