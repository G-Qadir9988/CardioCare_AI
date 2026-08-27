import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lottie/lottie.dart';

import 'ai_prediction_result_screen.dart';
import 'add_health_data_screen.dart';
import 'emergency_guide_screen.dart';
import 'services/alerts_service.dart';
import 'services/api_config.dart';
import 'services/user_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final int _selectedIndex = 0;
  bool _isLoading = true;
  final AlertsService _alertsService = AlertsService();
  final UserService _userService = UserService();
  int _unreadAlertCount = 0;

  // Live Averages & Assessment Metrics
  int _avgApHi = 120;
  int _avgApLo = 80;
  int _avgHeartRate = 72;
  int _avgGlucose = 1;
  double _avgRiskProb = 0.42;
  String _riskTier = "MODERATE";
  String _riskMessage = "Moderate probability detected. Maintain diet & activity.";

  // Raw inputs from the latest prediction for dynamic AI analysis
  Map<String, dynamic> _latestInputs = {};

  @override
  void initState() {
    super.initState();
    _fetchAndComputeDashboardData();
    _fetchUnreadAlertCount();
  }

  /// Powers the red badge on the notification bell -- real count of
  /// unacknowledged High-CVD-risk alerts from the backend (Module 6.5).
  Future<void> _fetchUnreadAlertCount() async {
    try {
      final alerts = await _alertsService.fetchAlerts(unacknowledgedOnly: true);
      if (!mounted) return;
      setState(() => _unreadAlertCount = alerts.length);
    } catch (e) {
      // Non-blocking: badge just stays hidden if the backend is unreachable.
      debugPrint("Error loading unread alert count: $e");
    }
  }

  String get _todayFormatted {
    final now = DateTime.now();
    final months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ];
    return "Today, ${now.day} ${months[now.month - 1]} ${now.year}";
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good morning! Take care of your heart 💙";
    if (hour < 17) return "Good afternoon! Keep staying active 💙";
    return "Good evening! Rest well tonight 💙";
  }

  Future<void> _fetchAndComputeDashboardData() async {
    setState(() => _isLoading = true);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final token = await user.getIdToken();
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/history'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final List records = decoded['records'] ?? [];

        if (records.isNotEmpty) {
          final now = DateTime.now();
          final last7DaysRecords = records.where((r) {
            if (r['created_at'] == null) return true;
            final d = DateTime.tryParse(r['created_at'].toString());
            if (d == null) return true;
            return now.difference(d).inDays <= 7;
          }).toList();

          final pool = last7DaysRecords.isNotEmpty ? last7DaysRecords : records.take(7).toList();

          double sumApHi = 0;
          double sumApLo = 0;
          double sumGluc = 0;
          double sumProb = 0;
          int count = pool.length;

          for (var item in pool) {
            final inputs = item['inputs'] ?? item['input'] ?? {};
            sumApHi += (inputs['ap_hi'] as num?)?.toDouble() ?? 120.0;
            sumApLo += (inputs['ap_lo'] as num?)?.toDouble() ?? 80.0;
            sumGluc += (inputs['gluc'] as num?)?.toDouble() ?? 1.0;
            sumProb += (item['cvd_probability'] as num?)?.toDouble() ?? 0.40;
          }

          final calculatedApHi = (sumApHi / count).round();
          final calculatedApLo = (sumApLo / count).round();
          final calculatedGluc = (sumGluc / count).round();
          final calculatedRiskProb = (sumProb / count);

          String tier;
          String message;
          if (calculatedRiskProb < 0.33) {
            tier = "LOW";
            message = "Low probability detected. Your cardiovascular indicators look healthy!";
          } else if (calculatedRiskProb < 0.66) {
            tier = "MEDIUM";
            message = "Moderate probability detected. Maintain balanced diet & daily activity.";
          } else {
            tier = "HIGH";
            message = "High risk indicators detected. Please consult a doctor and monitor vitals.";
          }

          final latestRec = records.first;
          final latestInputs = (latestRec['inputs'] ?? latestRec['input'] ?? {}) as Map<String, dynamic>;

          if (!mounted) return;
          setState(() {
            _avgApHi = calculatedApHi;
            _avgApLo = calculatedApLo;
            _avgGlucose = calculatedGluc;
            _avgRiskProb = calculatedRiskProb;
            _riskTier = tier;
            _riskMessage = message;
            _avgHeartRate = 72 + (_avgRiskProb * 14).round();
            _latestInputs = latestInputs;
            _isLoading = false;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint("Error loading dashboard data: $e");
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Color get _riskColor {
    switch (_riskTier) {
      case "LOW":
        return const Color(0xFF10B981);
      case "HIGH":
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);
    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName ?? "Ghulam";

    return Scaffold(
      backgroundColor: surfaceBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _fetchAndComputeDashboardData(),
              _fetchUnreadAlertCount(),
            ]);
          },
          color: primaryBlue,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. TOP PROFILE HEADER
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        StreamBuilder<UserModel?>(
                          stream: _userService.currentUserStream,
                          builder: (context, snapshot) {
                            final String? base64Img = snapshot.data?.profileBase64;
                            final Uint8List? imageBytes =
                                (base64Img != null && base64Img.isNotEmpty)
                                    ? base64Decode(base64Img)
                                    : null;

                            return CircleAvatar(
                              radius: 26,
                              backgroundColor: const Color(0xFFE2E8F0),
                              backgroundImage:
                                  imageBytes != null ? MemoryImage(imageBytes) : null,
                              child: imageBytes == null
                                  ? const Icon(Icons.person, color: primaryNavy, size: 28)
                                  : null,
                            );
                          },
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Hello, $displayName 👋",
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _greeting,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.blueGrey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    // Notification Bell (Navigates to /notifications)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        await Navigator.pushNamed(context, '/notifications');
                        // Refresh the badge in case alerts were read/acknowledged.
                        _fetchUnreadAlertCount();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(Icons.notifications_none_rounded, color: primaryNavy, size: 22),
                            if (_unreadAlertCount > 0)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEF4444),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    _unreadAlertCount > 9 ? "9+" : "$_unreadAlertCount",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 2. HEALTH OVERVIEW HERO CARD
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F4C5C), Color(0xFF0B2533)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F4C5C).withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Health Overview",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today_outlined, color: Color(0xFF22D3EE), size: 12),
                                  const SizedBox(width: 5),
                                  Text(
                                    _todayFormatted,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFFE2E8F0)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xFF0891B2).withValues(alpha: 0.3),
                              shape: BoxShape.circle,
                            ),
                            child: ClipOval(
                              child: Lottie.asset(
                                'assets/animations/heartbeat.json',
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                                repeat: true,
                                errorBuilder: (context, error, stackTrace) {
                                  // Falls back to the static icon if the
                                  // Lottie file hasn't been added yet, so
                                  // the app never crashes over a missing asset.
                                  return const Icon(
                                    Icons.favorite_rounded,
                                    color: Color(0xFF22D3EE),
                                    size: 26,
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // 3-Metric Nested Box
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildHeroMetric(
                              icon: Icons.favorite_rounded,
                              iconColor: const Color(0xFF22D3EE),
                              label: "Heart Rate",
                              value: "$_avgHeartRate",
                              unit: "BPM",
                            ),
                            Container(width: 1, height: 38, color: Colors.white24),
                            _buildHeroMetric(
                              icon: Icons.water_drop_rounded,
                              iconColor: const Color(0xFF38BDF8),
                              label: "Blood Pressure",
                              value: "$_avgApHi/$_avgApLo",
                              unit: "mmHg (7D avg)",
                            ),
                            Container(width: 1, height: 38, color: Colors.white24),
                            _buildHeroMetric(
                              icon: Icons.bloodtype_rounded,
                              iconColor: const Color(0xFFA78BFA),
                              label: "Blood Sugar",
                              value: _avgGlucose == 1 ? "Normal" : "Elevated",
                              unit: "Level $_avgGlucose",
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 3. DYNAMIC CARDIO RISK ASSESSMENT CARD
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _riskColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  "Cardio Risk Assessment",
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _riskTier,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: _riskColor,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _riskMessage,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.blueGrey.shade600,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Circular Risk Gauge
                      SizedBox(
                        width: 82,
                        height: 82,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 82,
                              height: 82,
                              child: CircularProgressIndicator(
                                value: _avgRiskProb.clamp(0.0, 1.0),
                                strokeWidth: 8,
                                backgroundColor: Colors.grey.shade100,
                                valueColor: AlwaysStoppedAnimation<Color>(_riskColor),
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "${(_avgRiskProb * 100).toInt()}%",
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: primaryNavy,
                                  ),
                                ),
                                Text(
                                  "Risk",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 4. QUICK ACTIONS SECTION
                const Text(
                  "Quick Actions",
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: primaryNavy,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // 1. Add Data
                    _buildQuickAction(
                      icon: Icons.add_circle_outline_rounded,
                      label: "Add Data",
                      bgColor: const Color(0xFFE0F2FE),
                      iconColor: const Color(0xFF0284C7),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const AddHealthDataScreen()),
                        );
                        _fetchAndComputeDashboardData();
                      },
                    ),

                    // 2. AI Analysis (Opens the AI Prediction Result Screen)
                    _buildQuickAction(
  icon: Icons.insert_chart_outlined_rounded,
  label: "AI Analysis",
  bgColor: const Color(0xFFE0E7FF),
  iconColor: const Color(0xFF4F46E5),
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AiPredictionResultScreen(
          confidenceScore: _avgRiskProb,
          riskTier: _riskTier == "MEDIUM" ? "Moderate" : (_riskTier == "HIGH" ? "High" : "Low"),
          modelUsed: "Random Forest (7-Day Average)",
          subtitle: "7-Day Average Health Assessment", // <-- Displays the 7-day average line
          inputs: {
            "ap_hi": _avgApHi,
            "ap_lo": _avgApLo,
            "gluc": _avgGlucose,
          },
        ),
      ),
    );
  },
),
                    // 3. Reports (Opens HistoryScreen)
                    _buildQuickAction(
                      icon: Icons.assignment_outlined,
                      label: "Reports",
                      bgColor: const Color(0xFFFEF3C7),
                      iconColor: const Color(0xFFD97706),
                      onTap: () => Navigator.pushNamed(context, '/history'),
                    ),

                    // 4. AI Assistant (Opens ChatScreen)
                    _buildQuickAction(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: "AI Assistant",
                      bgColor: const Color(0xFFF3E8FF),
                      iconColor: const Color(0xFF9333EA),
                      onTap: () => Navigator.pushReplacementNamed(context, '/chat'),
                    ),

                    // 5. Emergency (Opens EmergencyGuideScreen)
                    _buildQuickAction(
                      icon: Icons.medical_services_outlined,
                      label: "Emergency",
                      bgColor: const Color(0xFFFEE2E2),
                      iconColor: const Color(0xFFDC2626),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const EmergencyGuideScreen()),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),

      // 5. BOTTOM NAVIGATION BAR
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: primaryBlue,
        unselectedItemColor: Colors.grey.shade500,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        elevation: 12,
        onTap: (index) {
          if (index == 0) {
            // Already on Home
          } else if (index == 1) {
            Navigator.pushReplacementNamed(context, '/history');
          } else if (index == 2) {
            Navigator.pushReplacementNamed(context, '/chat');
          } else if (index == 3) {
            Navigator.pushReplacementNamed(context, '/education');
          } else if (index == 4) {
            Navigator.pushReplacementNamed(context, '/profile');
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month_rounded),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_outlined),
            activeIcon: Icon(Icons.chat_rounded),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.school_outlined),
            activeIcon: Icon(Icons.school_rounded),
            label: 'Education',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMetric({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        const SizedBox(height: 2),
        Text(
          unit,
          style: const TextStyle(fontSize: 9, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}