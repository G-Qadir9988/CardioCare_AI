import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lottie/lottie.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import 'ai_prediction_result_screen.dart';
import 'add_health_data_screen.dart';
import 'emergency_guide_screen.dart';
import 'services/alerts_service.dart';
import 'services/api_config.dart';
import 'services/health_data_service.dart';
import 'services/user_service.dart';
import 'widgets/app_bottom_nav.dart';
import 'widgets/bottom_fade_scroll.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = true;
  final AlertsService _alertsService = AlertsService();
  final UserService _userService = UserService();
  final HealthDataService _healthDataService = HealthDataService();
  int _unreadAlertCount = 0;

  // Live Averages & Assessment Metrics
  int _avgApHi = 120;
  int _avgApLo = 80;
  int _avgHeartRate = 72;
  int _avgSpo2 = 98;
  int _avgGlucose = 1;
  double _avgRiskProb = 0.42;
  double?
      _riskDeltaVsLastCheck; // percentage-point change vs the previous prediction, null if no prior reading exists
  String _riskTier = "MODERATE";
  String _riskMessage =
      "Moderate probability detected. Maintain diet & activity.";

  // The fields above are placeholder display values only, used while the
  // first fetch is in flight. They must NOT be shown to the user as real
  // data -- these two flags gate the UI so a brand-new account (zero
  // predictions, zero logged heart-rate entries) shows an honest "no data
  // yet" state instead of someone else's old numbers.
  bool _hasPredictionHistory = false;
  bool _hasHeartRateData = false;
  bool _hasSpo2Data = false;

  // Raw inputs from the latest prediction for dynamic AI analysis
  Map<String, dynamic> _latestInputs = {};

  @override
  void initState() {
    super.initState();
    _fetchAndComputeDashboardData();
    _fetchUnreadAlertCount();
    _loadHeartRateAverage();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Reads authenticated vitals from FastAPI (which scopes the query by the
  /// signed-in Firebase UID), then computes seven-day HR and SpO2 averages.
  /// Legacy HR entries are used only as a fallback for older installations.
  Future<void> _loadHeartRateAverage() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final readings = await _healthDataService.fetchReadings(limit: 100);
      final cutoff = DateTime.now().subtract(const Duration(days: 7));
      DateTime? readDate(Map<String, dynamic> row) {
        final raw = row['created_at'] ?? row['createdAt'];
        if (raw is Timestamp) return raw.toDate();
        return raw == null ? null : DateTime.tryParse(raw.toString());
      }

      final recent = readings.where((row) {
        final date = readDate(row);
        return date == null || !date.isBefore(cutoff);
      }).toList();
      final hr = recent
          .map((row) => row['heart_rate'])
          .whereType<num>()
          .map((value) => value.toDouble())
          .toList();
      final spo2 = recent
          .map((row) => row['spo2_percent'])
          .whereType<num>()
          .map((value) => value.toDouble())
          .toList();

      if (hr.isNotEmpty || spo2.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          if (hr.isNotEmpty) {
            _avgHeartRate = (hr.reduce((a, b) => a + b) / hr.length).round();
            _hasHeartRateData = true;
          }
          if (spo2.isNotEmpty) {
            _avgSpo2 = (spo2.reduce((a, b) => a + b) / spo2.length).round();
            _hasSpo2Data = true;
          }
        });
      }
      if (_hasHeartRateData || _hasSpo2Data) return;

      // Migrate display gracefully for users who have only old HR log rows.
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('heart_rate_log')
          .orderBy('createdAt', descending: true)
          .limit(60)
          .get();

      if (snapshot.docs.isEmpty) {
        return; // Keep the sensible default until first entry.
      }

      final now = DateTime.now();
      final last7Days = snapshot.docs.where((doc) {
        final ts = doc.data()['createdAt'];
        // A just-written entry's serverTimestamp can still be null for a
        // moment before the server round-trip resolves it -- treat that as
        // "recent" rather than filtering it out.
        if (ts == null || ts is! Timestamp) return true;
        return now.difference(ts.toDate()).inDays <= 7;
      }).toList();

      final pool =
          last7Days.isNotEmpty ? last7Days : snapshot.docs.take(7).toList();
      final sum = pool.fold<int>(
          0,
          (total, doc) =>
              total + ((doc.data()['value'] as num?)?.toInt() ?? 0));
      final average = (sum / pool.length).round();

      if (!mounted) return;
      setState(() {
        _avgHeartRate = average;
        _hasHeartRateData = true;
      });
    } catch (e) {
      // Network/permission error, or malformed data -- keep the default
      // rather than crash.
      debugPrint("Error loading heart rate average: $e");
    }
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
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec"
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
    setState(() {
      _isLoading = true;
      _hasPredictionHistory = false;
    });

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
        final List records = (decoded['records'] as List? ?? [])
            .where((item) {
          if (item is! Map) return false;

          final probability = item['cvd_probability'];
          final inputs = item['inputs'] ?? item['input'];

          if (inputs is! Map) return false;

          final systolic = inputs['ap_hi'];
          final diastolic = inputs['ap_lo'];
          final glucose = inputs['gluc'];

          return probability is num &&
              probability.isFinite &&
              probability >= 0 &&
              probability <= 1 &&
              systolic is num &&
              systolic.isFinite &&
              systolic >= 60 &&
              systolic <= 250 &&
              diastolic is num &&
              diastolic.isFinite &&
              diastolic >= 30 &&
              diastolic <= 200 &&
              (glucose == 1 || glucose == 2 || glucose == 3);
        }).toList();

        if (records.isNotEmpty) {
          final now = DateTime.now();
          final last7DaysRecords = records.where((r) {
            if (r['created_at'] == null) return false;
            final d = DateTime.tryParse(r['created_at'].toString());
            if (d == null) return false;
            return !d.isAfter(now) &&
                !d.isBefore(now.subtract(const Duration(days: 7)));
          }).toList();

          final pool = last7DaysRecords;

          if (pool.isEmpty) {
            if (!mounted) return;
            setState(() {
              _hasPredictionHistory = false;
              _isLoading = false;
            });
            return;
          }

          double sumApHi = 0;
          double sumApLo = 0;
          double sumGluc = 0;
          double sumProb = 0;
          int count = pool.length;

          for (var item in pool) {
            final inputs = item['inputs'] ?? item['input'] ?? {};
            sumApHi += (inputs['ap_hi'] as num).toDouble();
            sumApLo += (inputs['ap_lo'] as num).toDouble();
            sumGluc += (inputs['gluc'] as num).toDouble();
            sumProb += (item['cvd_probability'] as num).toDouble();
          }

          final calculatedApHi = (sumApHi / count).round();
          final calculatedApLo = (sumApLo / count).round();
          final calculatedGluc = (sumGluc / count).round();
          final calculatedRiskProb = (sumProb / count);

          String tier;
          String message;
          if (calculatedRiskProb < 0.33) {
            tier = "LOW";
            message =
                "Low probability detected. Your cardiovascular indicators look healthy!";
          } else if (calculatedRiskProb < 0.66) {
            tier = "MEDIUM";
            message =
                "Moderate probability detected. Maintain balanced diet & daily activity.";
          } else {
            tier = "HIGH";
            message =
                "High risk indicators detected. Please consult a doctor and monitor vitals.";
          }

          final latestRec = records.first;
          final latestInputs = (latestRec['inputs'] ?? latestRec['input'] ?? {})
              as Map<String, dynamic>;

          // "Since last check" delta: compares the single most recent
          // prediction against the one right before it (not the 7-day
          // average used for the gauge) -- this answers "did my last
          // reading get better or worse", which is a different, equally
          // useful question from "what's my recent average".
          double? deltaVsLastCheck;
          if (records.length >= 2) {
            final latestProb =
                (records[0]['cvd_probability'] as num?)?.toDouble();
            final previousProb =
                (records[1]['cvd_probability'] as num?)?.toDouble();
            if (latestProb != null && previousProb != null) {
              deltaVsLastCheck = (latestProb - previousProb) * 100;
            }
          }

          if (!mounted) return;
          setState(() {
            _avgApHi = calculatedApHi;
            _avgApLo = calculatedApLo;
            _avgGlucose = calculatedGluc;
            _avgRiskProb = calculatedRiskProb;
            _riskTier = tier;
            _riskMessage = message;
            // _avgHeartRate is set separately by _loadHeartRateAverage(),
            // from the user's own logged readings -- not derived from the
            // risk score, since the model has no heart_rate feature.
            _latestInputs = latestInputs;
            _riskDeltaVsLastCheck = deltaVsLastCheck;
            _hasPredictionHistory = true;
            _isLoading = false;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint("Error loading dashboard data: $e");
    }

    // Reached when the user genuinely has no prediction records yet (or the
    // fetch failed) -- explicitly mark "no history" rather than silently
    // keeping the placeholder MODERATE/42% values from a previous account
    // or from before the first fetch completed.
    if (!mounted) return;
    setState(() {
      _hasPredictionHistory = false;
      _isLoading = false;
    });
  }

  Color get _riskColor {
    if (!_hasPredictionHistory) return Colors.grey.shade400;
    switch (_riskTier) {
      case "LOW":
        return const Color(0xFF10B981);
      case "HIGH":
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  // Everything below here is what the UI actually renders -- it's always
  // gated on _hasPredictionHistory, so the raw _avgRiskProb/_riskTier
  // fields (which still hold placeholder values until the first real
  // fetch) never leak onto the screen as if they were real data.
  double get _displayRiskProb => _hasPredictionHistory ? _avgRiskProb : 0.0;
  String get _displayRiskTier => _hasPredictionHistory ? _riskTier : "NO DATA";
  String get _displayRiskMessage => _hasPredictionHistory
      ? _riskMessage
      : "Add your first health reading to get your cardio risk assessment.";

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: surfaceBg,
      body: CustomPaint(
        painter: _DashboardBackdropPainter(),
        child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _fetchAndComputeDashboardData(),
              _fetchUnreadAlertCount(),
              _loadHeartRateAverage(),
            ]);
          },
          color: primaryBlue,
          child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics()),
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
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
                              final String? base64Img =
                                  snapshot.data?.profileBase64;
                              final Uint8List? imageBytes =
                                  (base64Img != null && base64Img.isNotEmpty)
                                      ? base64Decode(base64Img)
                                      : null;

                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(2.5),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF0891B2),
                                    ),
                                    child: CircleAvatar(
                                      radius: 24,
                                      backgroundColor: const Color(0xFFE2E8F0),
                                      backgroundImage: imageBytes != null
                                          ? MemoryImage(imageBytes)
                                          : null,
                                      child: imageBytes == null
                                          ? const Icon(Icons.person,
                                              color: primaryNavy, size: 26)
                                          : null,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      width: 13,
                                      height: 13,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF22C55E),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.white, width: 2),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StreamBuilder<UserModel?>(
                                stream: _userService.currentUserStream,
                                builder: (context, snapshot) {
                                  // No hardcoded name here -- while the first
                                  // snapshot is loading this shows a generic
                                  // greeting, never a specific person's name,
                                  // so a brand-new account never displays
                                  // someone else's name even for a moment.
                                  final name = snapshot.data?.fullName;
                                  final greetedName =
                                      (name != null && name.isNotEmpty)
                                          ? name
                                          : "there";
                                  return Text.rich(
                                    TextSpan(
                                      style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800),
                                      children: [
                                        const TextSpan(
                                            text: "Hello, ",
                                            style:
                                                TextStyle(color: primaryNavy)),
                                        TextSpan(
                                          text: greetedName,
                                          style: const TextStyle(
                                              color: Color(0xFF0891B2)),
                                        ),
                                        const TextSpan(
                                            text: " 👋",
                                            style:
                                                TextStyle(color: primaryNavy)),
                                      ],
                                    ),
                                  );
                                },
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
                              const Icon(Icons.notifications_none_rounded,
                                  color: primaryNavy, size: 22),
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
                                      _unreadAlertCount > 9
                                          ? "9+"
                                          : "$_unreadAlertCount",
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
                        colors: [Color(0xFF006B75), Color(0xFF073543)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF078D91).withValues(alpha: 0.32),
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
                                    const Icon(Icons.calendar_today_outlined,
                                        color: Color(0xFF22D3EE), size: 12),
                                    const SizedBox(width: 5),
                                    Text(
                                      _todayFormatted,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFFE2E8F0)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: const Color(0xFF20D3C2)
                                    .withValues(alpha: 0.22),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.20),
                                ),
                                // Faint risk-colored glow -- a second, subtle
                                // signal alongside the risk card below, not
                                // loud enough to fight with the teal icon.
                                boxShadow: [
                                  BoxShadow(
                                    color: _riskColor.withValues(alpha: 0.5),
                                    blurRadius: 14,
                                    spreadRadius: 1,
                                  ),
                                ],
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
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withValues(alpha: 0.15),
                                Colors.white.withValues(alpha: 0.07),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildHeroMetric(
                                      icon: Icons.favorite_rounded,
                                      iconAsset: 'assets/images/heart_rate_icon.png',
                                      iconColor: const Color(0xFF22D3EE),
                                      label: "Heart Rate",
                                      value: _hasHeartRateData ? "$_avgHeartRate" : "--",
                                      unit: "BPM (7D avg)",
                                    ),
                                  ),
                                  Container(width: 1, height: 56, color: Colors.white24),
                                  Expanded(
                                    child: _buildHeroMetric(
                                      icon: Icons.air_rounded,
                                      iconColor: const Color(0xFF5EEAD4),
                                      label: "SpO₂",
                                      value: _hasSpo2Data ? "$_avgSpo2%" : "--",
                                      unit: _hasSpo2Data ? "7D avg" : "No data yet",
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                height: 1,
                                margin: const EdgeInsets.symmetric(vertical: 12),
                                color: Colors.white24,
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildHeroMetric(
                                      icon: Icons.water_drop_rounded,
                                      iconAsset: 'assets/images/blood_pressure_icon.png',
                                      iconColor: const Color(0xFF38BDF8),
                                      label: "Blood Pressure",
                                      value: _hasPredictionHistory ? "$_avgApHi/$_avgApLo" : "--/--",
                                      unit: "mmHg",
                                    ),
                                  ),
                                  Container(width: 1, height: 56, color: Colors.white24),
                                  Expanded(
                                    child: _buildHeroMetric(
                                      icon: Icons.bloodtype_rounded,
                                      iconAsset: 'assets/images/blood_sugar_icon.png',
                                      iconColor: const Color(0xFFA78BFA),
                                      label: "Blood Sugar",
                                      value: _hasPredictionHistory
                                          ? (_avgGlucose == 1 ? "Normal" : "Elevated")
                                          : "--",
                                      unit: _hasPredictionHistory ? "Level $_avgGlucose" : "No data yet",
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

                  const SizedBox(height: 18),

                  // 3. DYNAMIC CARDIO RISK ASSESSMENT CARD
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOut,
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      // Subtle tint that shifts with the risk level (a soft
                      // wash, not a bold fill) -- doesn't touch the gauge's
                      // own green/amber/red zone colors at all, just gives
                      // the card itself a faint mood matching the result.
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.alphaBlend(
                            _riskColor.withValues(alpha: 0.06),
                            Colors.white,
                          ),
                          const Color(0xFFF3FBFC),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border:
                          Border.all(color: _riskColor.withValues(alpha: 0.18)),
                      boxShadow: [
                        BoxShadow(
                          color: _riskColor.withValues(alpha: 0.06),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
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
                        // Speedometer-style Risk Gauge with colored zones + needle
                        SizedBox(
                          width: double.infinity,
                          height: 190,
                          child: SfRadialGauge(
                            axes: [
                              RadialAxis(
                                minimum: 0,
                                maximum: 100,
                                startAngle: 180,
                                endAngle: 0,
                                showLabels: false,
                                showTicks: false,
                                radiusFactor: 0.85,
                                canScaleToFit: true,
                                axisLineStyle:
                                    const AxisLineStyle(thickness: 0),
                                ranges: [
                                  GaugeRange(
                                    startValue: 0,
                                    endValue: 33,
                                    startWidth: 20,
                                    endWidth: 20,
                                    color: const Color(0xFF10B981),
                                  ),
                                  GaugeRange(
                                    startValue: 33,
                                    endValue: 66,
                                    startWidth: 20,
                                    endWidth: 20,
                                    color: const Color(0xFFF59E0B),
                                  ),
                                  GaugeRange(
                                    startValue: 66,
                                    endValue: 100,
                                    startWidth: 20,
                                    endWidth: 20,
                                    color: const Color(0xFFEF4444),
                                  ),
                                ],
                                pointers: [
                                  NeedlePointer(
                                    value: (_displayRiskProb * 100)
                                        .clamp(0.0, 100.0),
                                    needleColor: primaryNavy,
                                    needleStartWidth: 1.5,
                                    needleEndWidth: 5,
                                    needleLength: 0.5,
                                    knobStyle: const KnobStyle(
                                      knobRadius: 0.08,
                                      color: primaryNavy,
                                    ),
                                    enableAnimation: true,
                                    animationType: AnimationType.ease,
                                    animationDuration: 900,
                                  ),
                                ],
                                annotations: [
                                  GaugeAnnotation(
                                    positionFactor: 0.3,
                                    angle: 90,
                                    widget: Text(
                                      _hasPredictionHistory
                                          ? "${(_avgRiskProb * 100).toInt()}%"
                                          : "--",
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w900,
                                        color: _riskColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                _displayRiskTier,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: _riskColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              if (_hasPredictionHistory &&
                                  _riskDeltaVsLastCheck != null)
                                _buildDeltaChip(_riskDeltaVsLastCheck!),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _displayRiskMessage,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.blueGrey.shade600,
                            height: 1.35,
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

                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFF0284C7).withValues(alpha: 0.07),
                          const Color(0xFF9333EA).withValues(alpha: 0.05),
                          const Color(0xFFF8FAFC),
                        ],
                        stops: const [0.0, 0.4, 1.0],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                          color:
                              const Color(0xFF0284C7).withValues(alpha: 0.12)),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF0284C7).withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 12,
                      children: [
                        // 1. Add Data
                        _buildQuickAction(
                          icon: Icons.add_circle_outline_rounded,
                          iconAsset: 'assets/images/add_data_icon.png',
                          label: "Add Data",
                          bgColor: const Color(0xFFE0F2FE),
                          iconColor: const Color(0xFF0284C7),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const AddHealthDataScreen()),
                            );
                            _fetchAndComputeDashboardData();
                          },
                        ),

                        // 2. AI Analysis (Opens the AI Prediction Result Screen)
                        _buildQuickAction(
                          icon: Icons.insert_chart_outlined_rounded,
                          iconAsset: 'assets/images/ai_analysis_icon.png',
                          label: "AI Analysis",
                          bgColor: const Color(0xFFE0E7FF),
                          iconColor: const Color(0xFF4F46E5),
                          onTap: () {
                            if (!_hasPredictionHistory) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    "No prediction history available. Add your health data first.",
                                  ),
                                ),
                              );
                              return;
                            }

                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AiPredictionResultScreen(
                                  confidenceScore: _avgRiskProb,
                                  riskTier: _riskTier == "MEDIUM"
                                      ? "Moderate"
                                      : (_riskTier == "HIGH" ? "High" : "Low"),
                                  modelUsed: "Historical prediction average",
                                  subtitle:
                                      "7-Day Average Health Assessment", // <-- Displays the 7-day average line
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
                          iconAsset: 'assets/images/reports_icon.png',
                          label: "Reports",
                          bgColor: const Color(0xFFFEF3C7),
                          iconColor: const Color(0xFFD97706),
                          onTap: () => Navigator.pushNamed(context, '/history'),
                        ),

                        // 4. AI Assistant (Opens ChatScreen)
                        _buildQuickAction(
                          icon: Icons.chat_bubble_outline_rounded,
                          iconAsset: 'assets/images/ai_assistant_icon.png',
                          label: "AI Assistant",
                          bgColor: const Color(0xFFF3E8FF),
                          iconColor: const Color(0xFF9333EA),
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/chat'),
                        ),

                        // 5. Emergency (Opens EmergencyGuideScreen)
                        _buildQuickAction(
                          icon: Icons.medical_services_outlined,
                          iconAsset: 'assets/images/emergency_icon.png',
                          label: "Emergency",
                          bgColor: const Color(0xFFFEE2E2),
                          iconColor: const Color(0xFFDC2626),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      const EmergencyGuideScreen()),
                            );
                          },
                        ),
                        _buildQuickAction(
                          icon: Icons.event_available_outlined,
                          label: "Book Appointment",
                          bgColor: const Color(0xFFCCFBF1),
                          iconColor: const Color(0xFF0E7490),
                          onTap: () => Navigator.pushNamed(context, '/book_appointment'),
                        ),
                        _buildQuickAction(
                          icon: Icons.event_note_outlined,
                          label: "My Appointments",
                          bgColor: const Color(0xFFEDE9FE),
                          iconColor: const Color(0xFF7C3AED),
                          onTap: () => Navigator.pushNamed(context, '/my_appointments'),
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
      ),
      ),

      // 5. BOTTOM NAVIGATION BAR
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 0),
    );
  }

  /// Small pill showing how much the risk probability moved since the
  /// prediction before it. Red + up-arrow = got worse, green + down-arrow
  /// = improved. `deltaPoints` is already in percentage points (e.g. 8.0
  /// means "+8 percentage points"), positive = risk increased.
  Widget _buildDeltaChip(double deltaPoints) {
    final bool isWorse = deltaPoints > 0.5;
    final bool isBetter = deltaPoints < -0.5;
    final Color chipColor = isWorse
        ? const Color(0xFFEF4444)
        : isBetter
            ? const Color(0xFF10B981)
            : Colors.grey.shade500;
    final IconData chipIcon = isWorse
        ? Icons.arrow_upward_rounded
        : isBetter
            ? Icons.arrow_downward_rounded
            : Icons.remove_rounded;
    final String label = deltaPoints.abs() < 0.5
        ? "No change"
        : "${isWorse ? '+' : '-'}${deltaPoints.abs().toStringAsFixed(0)}% since last";

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(chipIcon, size: 11, color: chipColor),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700, color: chipColor),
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
    String? iconAsset,
  }) {
    return Column(
      children: [
        SizedBox(
          width: 20,
          height: 20,
          child: iconAsset == null
              ? Icon(icon, color: iconColor, size: 18)
              : Image.asset(
                  iconAsset,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    // Falls back to the Material icon if the flat icon
                    // file hasn't been added yet, so this row never
                    // breaks over a missing asset.
                    return Icon(icon, color: iconColor, size: 18);
                  },
                ),
        ),
        const SizedBox(height: 7),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9.5,
            color: Colors.white.withValues(alpha: 0.55),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          unit,
          style: TextStyle(
            fontSize: 8.5,
            color: Colors.white.withValues(alpha: 0.38),
            fontWeight: FontWeight.w500,
          ),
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
    String? iconAsset,
  }) {
    return SizedBox(
      width: 60,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: iconAsset == null
                      ? Icon(icon, color: iconColor, size: 23)
                      : Padding(
                          padding: const EdgeInsets.all(11.0),
                          child: Image.asset(
                            iconAsset,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              // Keep the quick action usable if an optional
                              // illustration asset is missing.
                              return Icon(icon, color: iconColor, size: 23);
                            },
                          ),
                        ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 28,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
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

class _DashboardBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF6FF), Color(0xFFF7FCFF), Color(0xFFE7FAF8)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, background);

    final paint = Paint()..style = PaintingStyle.fill;

    final topWave = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.60, 0)
      ..cubicTo(
        size.width * 0.31,
        size.height * 0.035,
        size.width * 0.20,
        size.height * 0.10,
        0,
        size.height * 0.14,
      )
      ..close();
    paint.color = const Color(0x445BBEF0);
    canvas.drawPath(topWave, paint);

    final upperRight = Path()
      ..moveTo(size.width * 0.48, 0)
      ..cubicTo(
        size.width * 0.73,
        size.height * 0.035,
        size.width * 0.83,
        size.height * 0.11,
        size.width,
        size.height * 0.085,
      )
      ..lineTo(size.width, 0)
      ..close();
    paint.color = const Color(0x443BD8D1);
    canvas.drawPath(upperRight, paint);

    // Decorative ECG trace behind the greeting row.
    final ecg = Path()
      ..moveTo(size.width * 0.62, size.height * 0.115)
      ..lineTo(size.width * 0.68, size.height * 0.115)
      ..lineTo(size.width * 0.705, size.height * 0.105)
      ..lineTo(size.width * 0.73, size.height * 0.13)
      ..lineTo(size.width * 0.755, size.height * 0.065)
      ..lineTo(size.width * 0.78, size.height * 0.15)
      ..lineTo(size.width * 0.805, size.height * 0.105)
      ..lineTo(size.width * 0.84, size.height * 0.115)
      ..lineTo(size.width, size.height * 0.115);
    final ecgPaint = Paint()
      ..color = const Color(0x8862DCD5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(ecg, ecgPaint);

    final bottomLeft = Path()
      ..moveTo(0, size.height * 0.91)
      ..cubicTo(
        size.width * 0.20,
        size.height * 0.87,
        size.width * 0.35,
        size.height * 0.98,
        size.width * 0.58,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();
    paint.color = const Color(0x555BB9F1);
    canvas.drawPath(bottomLeft, paint);

    final bottomRight = Path()
      ..moveTo(size.width * 0.48, size.height)
      ..cubicTo(
        size.width * 0.70,
        size.height * 0.96,
        size.width * 0.84,
        size.height * 0.90,
        size.width,
        size.height * 0.88,
      )
      ..lineTo(size.width, size.height)
      ..close();
    paint.color = const Color(0x554AE1D1);
    canvas.drawPath(bottomRight, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
