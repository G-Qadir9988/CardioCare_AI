import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _selectedFilter = 0; // 0: All, 1: Critical, 2: Meds, 3: Schedule

  Future<void> _callEmergency1122() async {
    final Uri launchUri = Uri(scheme: 'tel', path: '1122');
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  final List<Map<String, dynamic>> _notifications = [
    {
      'title': 'High Blood Pressure Detected',
      'subtitle': 'Recorded 145/92 mmHg at rest. Please rest for 15 mins and re-check.',
      'time': 'Today, 08:30 AM',
      'tag': 'CRITICAL',
      'category': 'critical',
      'icon': Icons.warning_amber_rounded,
      'accentColor': const Color(0xFFEF4444),
      'bgColor': const Color(0xFFFEF2F2),
      'isUnread': true,
    },
    {
      'title': 'Time for Medication',
      'subtitle': 'Aspirin (75mg) & Atorvastatin (10mg) after lunch.',
      'time': 'Today, 01:00 PM',
      'tag': 'MEDICATION',
      'category': 'meds',
      'icon': Icons.medication_liquid_rounded,
      'accentColor': const Color(0xFF10B981),
      'bgColor': const Color(0xFFECFDF5),
      'isUnread': true,
    },
    {
      'title': 'Heart Rate Abnormal',
      'subtitle': 'Resting pulse reached 108 BPM without active movement.',
      'time': 'Today, 11:20 AM',
      'tag': 'VITAL ALERT',
      'category': 'critical',
      'icon': Icons.favorite_rounded,
      'accentColor': const Color(0xFFF43F5E),
      'bgColor': const Color(0xFFFFF1F2),
      'isUnread': false,
    },
    {
      'title': 'Upcoming Checkup',
      'subtitle': 'Cardiology consultation with Dr. Tariq at Kulsum Begum Hospital.',
      'time': 'Tomorrow, 10:00 AM',
      'tag': 'APPOINTMENT',
      'category': 'schedule',
      'icon': Icons.calendar_month_rounded,
      'accentColor': const Color(0xFF0284C7),
      'bgColor': const Color(0xFFF0F9FF),
      'isUnread': false,
    },
  ];

  List<Map<String, dynamic>> get _filteredList {
    if (_selectedFilter == 1) {
      return _notifications.where((n) => n['category'] == 'critical').toList();
    } else if (_selectedFilter == 2) {
      return _notifications.where((n) => n['category'] == 'meds').toList();
    } else if (_selectedFilter == 3) {
      return _notifications.where((n) => n['category'] == 'schedule').toList();
    }
    return _notifications;
  }

  void _showNotificationDetail(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: item['bgColor'] as Color,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    item['icon'] as IconData,
                    color: item['accentColor'] as Color,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title'] as String,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        item['time'] as String,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 10),
            const Text(
              "Clinical Advice & Details:",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item['subtitle'] as String,
              style: TextStyle(
                fontSize: 13,
                color: Colors.blueGrey.shade800,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  "Dismiss",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: surfaceBg,
      body: SafeArea(
        child: Column(
          children: [
            // -------------------------------------------------------------
            // 1. TOP BAR
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: primaryNavy,
                        size: 18,
                      ),
                      tooltip: "Back",
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const Text(
                    'Alerts & Notifications',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primaryNavy,
                      letterSpacing: -0.3,
                    ),
                  ),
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
                      icon: const Icon(
                        Icons.done_all_rounded,
                        color: Color(0xFF0284C7),
                        size: 20,
                      ),
                      tooltip: "Mark all as read",
                      onPressed: () {
                        setState(() {
                          for (var n in _notifications) {
                            n['isUnread'] = false;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("All alerts marked as read"),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // -------------------------------------------------------------
            // 2. CATEGORY FILTER CHIPS
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6.0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterChip("All Alerts", 0),
                    const SizedBox(width: 8),
                    _buildFilterChip("⚠️ Critical", 1),
                    const SizedBox(width: 8),
                    _buildFilterChip("💊 Meds", 2),
                    const SizedBox(width: 8),
                    _buildFilterChip("📅 Routine", 3),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // -------------------------------------------------------------
            // 3. NOTIFICATION CARDS LIST
            // -------------------------------------------------------------
            Expanded(
              child: ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                itemCount: _filteredList.length,
                separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final item = _filteredList[idx];
                  return _buildNotificationCard(item);
                },
              ),
            ),

            // -------------------------------------------------------------
            // 4. FLOATING EMERGENCY CALL ACTION (1122)
            // -------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00C853), Color(0xFF0091EA)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0091EA).withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: _callEmergency1122,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Text(
                          "Emergency Call (1122)",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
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
  // 🧱 HELPER WIDGETS
  // -------------------------------------------------------------

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F172A) : Colors.grey.shade300,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.blueGrey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> item) {
    final Color itemColor = item['accentColor'] as Color;
    final Color itemBg = item['bgColor'] as Color;
    final bool isUnread = item['isUnread'] as bool;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isUnread ? itemColor.withValues(alpha: 0.3) : Colors.grey.shade200,
          width: isUnread ? 1.3 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isUnread ? itemColor.withValues(alpha: 0.07) : Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            setState(() {
              item['isUnread'] = false;
            });
            _showNotificationDetail(item);
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Icon Squircle Container
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: itemBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(item['icon'] as IconData, color: itemColor, size: 24),
                ),
                const SizedBox(width: 14),

                // Text Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: itemColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              item['tag'] as String,
                              style: TextStyle(
                                color: itemColor,
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          if (isUnread) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: itemColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item['title'] as String,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item['time'] as String,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.blueGrey.shade500,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Trailing Arrow
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: Color(0xFF0284C7),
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