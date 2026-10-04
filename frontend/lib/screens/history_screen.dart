import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'ai_prediction_result_screen.dart';
import 'widgets/app_bottom_nav.dart';
import 'widgets/bottom_fade_scroll.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  String _selectedMetric = 'Blood Pressure';
  int _selectedPeriod = 0; // 0: Weekly, 1: Monthly

  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _records = [];

  // Backend base URL
  // Use http://10.0.2.2:8000 for Android Emulator, http://127.0.0.1:8000 for Web/Desktop
  static const String _baseUrl = "http://127.0.0.1:8000";

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = "Please log in to view your health records.";
      });
      return;
    }

    try {
      final token = await user.getIdToken();
      final response = await http.get(
        Uri.parse('$_baseUrl/history'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final List rawList = decoded['records'] ?? [];
        if (!mounted) return;
        setState(() {
          _records = List<Map<String, dynamic>>.from(rawList);
          _isLoading = false;
        });
      } else if (response.statusCode == 401) {
        if (!mounted) return;
        setState(() {
          _errorMessage = "Session expired. Please log in again.";
          _isLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _errorMessage =
              "Unable to fetch history. Server returned status ${response.statusCode}.";
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            "Could not reach server. Verify your backend is running.";
        _isLoading = false;
      });
    }
  }

  Color _getRiskColor(String? tier) {
    switch (tier?.toLowerCase()) {
      case 'low':
        return const Color(0xFF10B981); // Green
      case 'high':
        return const Color(0xFFEF4444); // Red
      case 'moderate':
        return const Color(0xFFF59E0B); // Amber
      default:
        return const Color(0xFFF59E0B); // Amber
    }
  }

  // Flat shield icon matching the risk tier's traffic-light color.
  String _getRiskIconAsset(String? tier) {
    switch (tier?.toLowerCase()) {
      case 'low':
        return 'assets/images/risk_shield_low_icon.png';
      case 'high':
        return 'assets/images/risk_shield_high_icon.png';
      default:
        return 'assets/images/risk_shield_moderate_icon.png';
    }
  }

  IconData _getRiskFallbackIcon(String? tier) {
    switch (tier?.toLowerCase()) {
      case 'low':
        return Icons.shield_rounded;
      case 'high':
        return Icons.warning_amber_rounded;
      default:
        return Icons.shield_moon_rounded;
    }
  }

  String _formatDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return "Recently";
    try {
      final parsed = DateTime.parse(rawDate).toLocal();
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
      final hour = parsed.hour > 12
          ? parsed.hour - 12
          : (parsed.hour == 0 ? 12 : parsed.hour);
      final period = parsed.hour >= 12 ? "PM" : "AM";
      final minute = parsed.minute.toString().padLeft(2, '0');
      return "${parsed.day} ${months[parsed.month - 1]} ${parsed.year}, $hour:$minute $period";
    } catch (_) {
      return rawDate.length > 16
          ? rawDate.substring(0, 16).replaceAll('T', ' ')
          : rawDate;
    }
  }

  List<double> _getTrendValues() {
    if (_records.isEmpty) return [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5];

    // 1. Filter by Period (Weekly = 7 days, Monthly = 30 days)
    final cutoffDays = _selectedPeriod == 0 ? 7 : 30;
    final now = DateTime.now();

    final filtered = _records.where((r) {
      if (r['created_at'] == null) return true;
      final date = DateTime.tryParse(r['created_at'].toString());
      if (date == null) return true;
      return now.difference(date).inDays <= cutoffDays;
    }).toList();

    final dataPool = filtered.isNotEmpty ? filtered : _records;

    // 2. Map based on Selected Metric
    List<double> values = [];
    for (var r in dataPool.take(7)) {
      final inputs = r['inputs'] ?? r['input'] ?? {};
      if (_selectedMetric == 'Blood Pressure') {
        // Normalize systolic BP (80 - 200 mmHg -> mapped to 0.0 - 1.0)
        final apHi = (inputs['ap_hi'] as num?)?.toDouble() ?? 120.0;
        values.add(((apHi - 80) / 120).clamp(0.0, 1.0));
      } else if (_selectedMetric == 'Glucose Level') {
        // Normalize glucose category (1: Normal, 2: Above, 3: High)
        final gluc = (inputs['gluc'] as num?)?.toDouble() ?? 1.0;
        values.add((gluc / 3.0).clamp(0.0, 1.0));
      } else {
        // Cardiovascular Risk Probability (0.0 to 1.0)
        values.add(((r['cvd_probability'] as num?)?.toDouble() ?? 0.5)
            .clamp(0.0, 1.0));
      }
    }

    final reversed = values.reversed.toList();
    while (reversed.length < 7) {
      reversed.insert(0, reversed.isNotEmpty ? reversed.first : 0.5);
    }
    return reversed;
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: surfaceBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _fetchHistory,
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
                // 1. TOP HEADER
                Row(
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
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: primaryNavy, size: 18),
                        tooltip: "Back to Home",
                        onPressed: () =>
                            Navigator.pushReplacementNamed(context, '/home'),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE6FFFA),
                            shape: BoxShape.circle,
                          ),
                          child: Image.asset(
                            'assets/images/medical_history_icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.assignment_outlined, color: primaryNavy, size: 16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Health History',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: primaryNavy,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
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
                        icon: const Icon(Icons.refresh_rounded,
                            color: primaryNavy, size: 20),
                        tooltip: "Refresh Records",
                        onPressed: _fetchHistory,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 2. METRIC SELECTOR
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedMetric,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded,
                          color: primaryNavy),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: primaryNavy,
                      ),
                      items: [
                        _buildDropdownItem('Blood Pressure',
                            Icons.water_drop_rounded, const Color(0xFF0EA5E9)),
                        _buildDropdownItem('Cardiovascular Risk',
                            Icons.favorite_rounded, const Color(0xFFEF4444)),
                        _buildDropdownItem('Glucose Level',
                            Icons.bloodtype_rounded, const Color(0xFF8B5CF6)),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedMetric = val);
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 3. PERIOD TOGGLE
                Container(
                  height: 46,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedPeriod = 0),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: _selectedPeriod == 0
                                  ? primaryBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Weekly',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedPeriod == 0
                                    ? Colors.white
                                    : Colors.blueGrey.shade700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedPeriod = 1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: _selectedPeriod == 1
                                  ? primaryBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Monthly',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedPeriod == 1
                                    ? Colors.white
                                    : Colors.blueGrey.shade700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 4. ANALYTICS CHART CARD
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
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
                                "Risk Trend Analysis",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _records.isNotEmpty
                                    ? "Latest: ${_records.first['risk_band'] ?? 'Evaluated'}"
                                    : "No predictions recorded yet",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.blueGrey.shade600,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.show_chart_rounded,
                                    size: 14, color: Color(0xFF10B981)),
                                SizedBox(width: 4),
                                Text(
                                  "ML Active",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF10B981),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 140,
                        width: double.infinity,
                        child: CustomPaint(
                          painter:
                              DynamicChartPainter(values: _getTrendValues()),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('T-6',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('T-5',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('T-4',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('T-3',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('T-2',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('T-1',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                          Text('Latest',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // 5. RECENT RECORDS SECTION
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Past Evaluations',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: primaryNavy,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      '${_records.length} logged',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.blueGrey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Dynamic Records Rendering
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40.0),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_errorMessage != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 30.0),
                      child: Column(
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              color: Colors.grey.shade400, size: 40),
                          const SizedBox(height: 8),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.red, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _fetchHistory,
                            style: ElevatedButton.styleFrom(
                                backgroundColor: primaryBlue),
                            child: const Text("Retry",
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (_records.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        vertical: 32, horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.history_toggle_off_rounded,
                            color: Colors.grey.shade400, size: 44),
                        const SizedBox(height: 8),
                        const Text(
                          "No records found for your account.",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: primaryNavy,
                              fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Run a prediction from the Add Health Data screen to see your results here.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _records.length,
                    separatorBuilder: (ctx, idx) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) => _buildRecordCard(_records[idx]),
                  ),

                const SizedBox(height: 16),
              ],
            ),
          ),
          ),
        ),
      ),

      // 6. BOTTOM NAVIGATION BAR
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 1),
    );
  }

  DropdownMenuItem<String> _buildDropdownItem(
      String text, IconData icon, Color color) {
    return DropdownMenuItem<String>(
      value: text,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Text(text),
        ],
      ),
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> record) {
    final inputs = record['inputs'] ?? record['input'] ?? {};
    final bp = "${inputs['ap_hi'] ?? '--'}/${inputs['ap_lo'] ?? '--'}";
    final riskBand = record['risk_band']?.toString() ?? 'Moderate';
    final rawProb = record['cvd_probability'];
    final probability =
        rawProb != null ? "${((rawProb as num) * 100).toInt()}%" : "--";
    final dateStr = _formatDate(record['created_at']?.toString());
    final statusColor = _getRiskColor(riskBand);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AiPredictionResultScreen(
              confidenceScore: ((rawProb as num?)?.toDouble() ?? 0.5),
              riskTier: riskBand,
              modelUsed: record['model_used']?.toString() ?? "Random Forest",
              inputs: inputs is Map<String, dynamic> ? inputs : null,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(9),
              child: Image.asset(
                _getRiskIconAsset(riskBand),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  // Falls back to a Material icon if the flat icon file
                  // hasn't been added/renamed yet.
                  return Icon(
                    _getRiskFallbackIcon(riskBand),
                    color: statusColor,
                    size: 22,
                  );
                },
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        bp,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'mmHg',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          riskBand.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "$dateStr • Risk Score: $probability",
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
}

class DynamicChartPainter extends CustomPainter {
  final List<double> values;
  DynamicChartPainter({required this.values});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0xFF0082FB)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final dotBorderPaint = Paint()
      ..color = const Color(0xFF0082FB)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1.0;

    canvas.drawLine(Offset(0, size.height * 0.2),
        Offset(size.width, size.height * 0.2), gridPaint);
    canvas.drawLine(Offset(0, size.height * 0.5),
        Offset(size.width, size.height * 0.5), gridPaint);
    canvas.drawLine(Offset(0, size.height * 0.8),
        Offset(size.width, size.height * 0.8), gridPaint);

    if (values.isEmpty) return;

    final stepX = size.width / (values.length - 1);
    final points = <Offset>[];

    for (int i = 0; i < values.length; i++) {
      final clampedVal = values[i].clamp(0.0, 1.0);
      final y = size.height -
          (clampedVal * (size.height * 0.8) + (size.height * 0.1));
      points.add(Offset(i * stepX, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    canvas.drawPath(path, linePaint);

    for (final p in points) {
      canvas.drawCircle(p, 4.5, dotPaint);
      canvas.drawCircle(p, 4.5, dotBorderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant DynamicChartPainter oldDelegate) =>
      oldDelegate.values != values;
}