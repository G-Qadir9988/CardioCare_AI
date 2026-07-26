import 'package:flutter/material.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header Bar with Back Button & Settings Icon
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const Text(
                    'Alerts & Notifications',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      // Notification settings action
                    },
                    icon: const Icon(
                      Icons.settings_outlined,
                      size: 24,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Notification Cards List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                children: [
                  // High Blood Pressure Detected Card (Red Warning)
                  _buildNotificationCard(
                    title: 'High Blood Pressure\nDetected',
                    timestamp: 'Today, 08:30 AM',
                    icon: Icons.warning_rounded,
                    iconColor: Colors.redAccent,
                    iconBgColor: const Color(0xFFFFEBEB),
                    cardBgColor: Colors.white,
                  ),
                  const SizedBox(height: 14),

                  // Time for Medication Card (Soft Orange/Cream)
                  _buildNotificationCard(
                    title: 'Time for Medication',
                    timestamp: 'Today, 01:00 PM',
                    icon: Icons.medication_rounded,
                    iconColor: const Color(0xFF10B981),
                    iconBgColor: const Color(0xFFD1FAE5),
                    cardBgColor: const Color(0xFFFFF7ED),
                  ),
                  const SizedBox(height: 14),

                  // Heart Rate Abnormal Card (Red Heart)
                  _buildNotificationCard(
                    title: 'Heart Rate Abnormal',
                    timestamp: 'Today, 11:20 AM',
                    icon: Icons.favorite_rounded,
                    iconColor: const Color(0xFFEF4444),
                    iconBgColor: const Color(0xFFFEE2E2),
                    cardBgColor: Colors.white,
                  ),
                  const SizedBox(height: 14),

                  // Upcoming Checkup Card (Blue Calendar)
                  _buildNotificationCard(
                    title: 'Upcoming Checkup',
                    timestamp: 'Tomorrow, 10:00 AM',
                    icon: Icons.calendar_month_rounded,
                    iconColor: const Color(0xFF0082FB),
                    iconBgColor: const Color(0xFFE0F2FE),
                    cardBgColor: Colors.white,
                  ),
                ],
              ),
            ),

            // 3. Emergency Call Button at the Bottom
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF00E5A3), // Emerald Cyan
                      Color(0xFF0082FB), // Primary Blue
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x290082FB),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () {
                    // Trigger Emergency Action
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  icon: const Icon(Icons.phone_in_talk_rounded, color: Colors.white),
                  label: const Text(
                    'Emergency Call',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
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

  Widget _buildNotificationCard({
    required String title,
    required String timestamp,
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required Color cardBgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left Icon Circle
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),

          // Title & Time Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  timestamp,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // Chevron Arrow Right
          const Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFF0082FB),
            size: 22,
          ),
        ],
      ),
    );
  }
}