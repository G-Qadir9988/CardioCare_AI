import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'ai_prediction_result_screen.dart';
import 'services/api_config.dart';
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

  // Backend base URL comes from ApiConfig (single source of truth, same as Home)
  static String get _baseUrl => ApiConfig.baseUrl;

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

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: Colors.transparent,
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

                // 4. ANALYTICS (chart + stats)
                _buildAnalyticsSection(),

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

  // =====================================================================
  // 📊 ANALYTICS
  // =====================================================================
  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  static const List<String> _weekdayNames = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'
  ];

  bool get _isWeekly => _selectedPeriod == 0;
  // Weekly = today + previous 6 days. Monthly = today + previous 30 days
  // (31 points so that "Today" lands exactly on the last labelled tick).
  int get _spanDays => _isWeekly ? 7 : 31;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime get _periodStart {
    final t = _today;
    return DateTime(t.year, t.month, t.day - (_spanDays - 1));
  }

  String _shortDate(DateTime d) => '${d.day} ${_monthNames[d.month - 1]}';
  String _longDate(DateTime d) =>
      '${_weekdayNames[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]} ${d.year}';

  String _glucLabel(double v) {
    switch (v.round()) {
      case 2:
        return 'Above Normal';
      case 3:
        return 'Well Above Normal';
      default:
        return 'Normal';
    }
  }

  Color get _metricColor {
    switch (_selectedMetric) {
      case 'Cardiovascular Risk':
        return const Color(0xFFEF4444);
      case 'Glucose Level':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF0EA5E9);
    }
  }

  // All real readings inside the selected period, oldest -> newest.
  List<_Reading> get _periodReadings {
    final start = _periodStart;
    final today = _today;
    final list = <_Reading>[];
    for (final r in _records) {
      final t = DateTime.tryParse(r['created_at']?.toString() ?? '')?.toLocal();
      if (t == null) continue;
      final day = DateTime(t.year, t.month, t.day);
      if (day.isBefore(start) || day.isAfter(today)) continue;
      final inputs = (r['inputs'] ?? r['input'] ?? {}) as Map;
      final prob = (r['cvd_probability'] as num?)?.toDouble();
      list.add(_Reading(
        time: t,
        sys: (inputs['ap_hi'] as num?)?.toDouble(),
        dia: (inputs['ap_lo'] as num?)?.toDouble(),
        gluc: (inputs['gluc'] as num?)?.toDouble(),
        risk: prob == null ? null : prob * 100,
      ));
    }
    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  // One point per calendar day (days without readings stay empty so the
  // x-axis always shows the true dates). Multiple readings on one day are
  // averaged.
  List<_DayPoint> _dailyPoints(List<_Reading> readings) {
    final start = _periodStart;
    final points = <_DayPoint>[];
    for (int i = 0; i < _spanDays; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      final dayReadings = readings
          .where((r) =>
              r.time.year == day.year &&
              r.time.month == day.month &&
              r.time.day == day.day)
          .toList();

      double? avg(double? Function(_Reading) f) {
        final v = dayReadings.map(f).whereType<double>().toList();
        if (v.isEmpty) return null;
        return v.reduce((a, b) => a + b) / v.length;
      }

      final bool isToday = day == _today;
      points.add(_DayPoint(
        day: day,
        label: _isWeekly
            ? '${_weekdayNames[day.weekday - 1]}\n${day.day}'
            : (isToday ? 'Today' : _shortDate(day)),
        sys: avg((r) => r.sys),
        dia: avg((r) => r.dia),
        risk: avg((r) => r.risk),
        gluc: avg((r) => r.gluc),
        count: dayReadings.length,
      ));
    }
    return points;
  }

  double? _primary(_Reading r) {
    switch (_selectedMetric) {
      case 'Cardiovascular Risk':
        return r.risk;
      case 'Glucose Level':
        return r.gluc;
      default:
        return r.sys;
    }
  }

  String _fmtReading(_Reading r) {
    switch (_selectedMetric) {
      case 'Cardiovascular Risk':
        return '${(r.risk ?? 0).round()}%';
      case 'Glucose Level':
        return _glucLabel(r.gluc ?? 1);
      default:
        return '${(r.sys ?? 0).round()}/${(r.dia ?? 0).round()}';
    }
  }

  Widget _buildAnalyticsSection() {
    const Color primaryNavy = Color(0xFF0F172A);
    final readings = _periodReadings;
    final points = _dailyPoints(readings);
    final hasData = readings.isNotEmpty;
    final periodLabel = _isWeekly ? 'last 7 days' : 'last 30 days';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 18, 12, 12),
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
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$_selectedMetric Trend',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_shortDate(_periodStart)} – ${_shortDate(_today)} ${_today.year}'
                            ' • ${readings.length} reading${readings.length == 1 ? '' : 's'}',
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.blueGrey.shade600),
                          ),
                        ],
                      ),
                    ),
                    if (hasData) _buildTrendChip(readings),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_isLoading)
                const SizedBox(
                  height: 160,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!hasData)
                Container(
                  height: 160,
                  width: double.infinity,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.show_chart_rounded,
                          size: 36, color: Colors.grey.shade300),
                      const SizedBox(height: 8),
                      Text(
                        _records.isEmpty
                            ? 'No predictions recorded yet.'
                            : 'No readings in the $periodLabel.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Add health data to see your trend here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade400),
                      ),
                    ],
                  ),
                )
              else
                _buildChart(points),
            ],
          ),
        ),
        if (hasData && !_isLoading) ...[
          const SizedBox(height: 14),
          _buildStatsGrid(readings),
        ],
      ],
    );
  }

  Widget _buildTrendChip(List<_Reading> readings) {
    final vals = readings.map(_primary).whereType<double>().toList();
    if (vals.length < 2) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('1 reading',
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600)),
      );
    }
    final delta = vals.last - vals.first;
    final double threshold = _selectedMetric == 'Glucose Level' ? 0.25 : 2;
    final bool up = delta > threshold;
    final bool down = delta < -threshold;
    // Higher is worse for every metric here (BP, risk, glucose).
    final Color c = up
        ? const Color(0xFFEF4444)
        : down
            ? const Color(0xFF10B981)
            : Colors.grey.shade600;
    final IconData icon = up
        ? Icons.trending_up_rounded
        : down
            ? Icons.trending_down_rounded
            : Icons.trending_flat_rounded;

    String text;
    if (!up && !down) {
      text = 'Stable';
    } else {
      final sign = delta > 0 ? '+' : '-';
      final a = delta.abs();
      switch (_selectedMetric) {
        case 'Cardiovascular Risk':
          text = '$sign${a.round()} pts';
          break;
        case 'Glucose Level':
          text = '$sign${a.toStringAsFixed(1)} lvl';
          break;
        default:
          text = '$sign${a.round()} mmHg';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.bold, color: c)),
        ],
      ),
    );
  }

  Widget _buildChart(List<_DayPoint> pts) {
    final bool isBp = _selectedMetric == 'Blood Pressure';
    final bool isRisk = _selectedMetric == 'Cardiovascular Risk';
    final bool isGluc = _selectedMetric == 'Glucose Level';
    final bool showLabels = _isWeekly && !isGluc;

    // ---- Y axis range ----
    double yMin = 0, yMax = 100, yInterval = 25;
    List<PlotBand> bands = const [];
    if (isBp) {
      final vals = <double>[];
      for (final p in pts) {
        if (p.sys != null) vals.add(p.sys!);
        if (p.dia != null) vals.add(p.dia!);
      }
      if (vals.isEmpty) {
        yMin = 40;
        yMax = 180;
        yInterval = 20;
      } else {
        final double lo = vals.reduce((a, b) => a < b ? a : b);
        final double hi = vals.reduce((a, b) => a > b ? a : b);
        yMin = (((lo - 10) / 10).floor() * 10).toDouble().clamp(0.0, 400.0).toDouble();
        yMax = (((hi + 10) / 10).ceil() * 10).toDouble();
        yInterval = (yMax - yMin) > 80 ? 20 : 10;
      }
    } else if (isGluc) {
      yMin = 0;
      yMax = 4;
      yInterval = 1;
    } else if (isRisk) {
      bands = [
        const PlotBand(start: 0, end: 33, color: Color(0xFF10B981), opacity: 0.07),
        const PlotBand(start: 33, end: 66, color: Color(0xFFF59E0B), opacity: 0.07),
        const PlotBand(start: 66, end: 100, color: Color(0xFFEF4444), opacity: 0.07),
      ];
    }

    CartesianSeries<_DayPoint, String> line({
      required String name,
      required double? Function(_DayPoint) y,
      required Color color,
      required ChartDataLabelAlignment align,
      required String Function(double) fmt,
    }) {
      return LineSeries<_DayPoint, String>(
        name: name,
        dataSource: pts,
        xValueMapper: (p, _) => p.label,
        yValueMapper: (p, _) => y(p),
        color: color,
        width: 2.6,
        // Days with no reading are skipped; real readings stay connected.
        emptyPointSettings: const EmptyPointSettings(mode: EmptyPointMode.drop),
        markerSettings: MarkerSettings(
          isVisible: true,
          height: 8,
          width: 8,
          color: Colors.white,
          borderColor: color,
          borderWidth: 2.2,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: showLabels,
          labelAlignment: align,
          builder: (data, point, series, pointIndex, seriesIndex) {
            final v = y(data as _DayPoint);
            if (v == null) return const SizedBox.shrink();
            return Text(
              fmt(v),
              style: TextStyle(
                  fontSize: 9.5, fontWeight: FontWeight.w700, color: color),
            );
          },
        ),
      );
    }

    final List<CartesianSeries<_DayPoint, String>> chartSeries = [];
    if (isBp) {
      chartSeries.add(line(
        name: 'Systolic',
        y: (p) => p.sys,
        color: const Color(0xFF0EA5E9),
        align: ChartDataLabelAlignment.top,
        fmt: (v) => v.round().toString(),
      ));
      chartSeries.add(line(
        name: 'Diastolic',
        y: (p) => p.dia,
        color: const Color(0xFF10B981),
        align: ChartDataLabelAlignment.bottom,
        fmt: (v) => v.round().toString(),
      ));
    } else if (isRisk) {
      chartSeries.add(line(
        name: 'Risk',
        y: (p) => p.risk,
        color: const Color(0xFFEF4444),
        align: ChartDataLabelAlignment.top,
        fmt: (v) => '${v.round()}%',
      ));
    } else {
      chartSeries.add(line(
        name: 'Glucose',
        y: (p) => p.gluc,
        color: const Color(0xFF8B5CF6),
        align: ChartDataLabelAlignment.top,
        fmt: (v) => _glucLabel(v),
      ));
    }

    return SizedBox(
      height: 250,
      child: SfCartesianChart(
        margin: const EdgeInsets.only(top: 8, right: 8),
        plotAreaBorderWidth: 0,
        legend: Legend(
          isVisible: isBp,
          position: LegendPosition.bottom,
          overflowMode: LegendItemOverflowMode.wrap,
          textStyle: TextStyle(fontSize: 11, color: Colors.blueGrey.shade700),
        ),
        tooltipBehavior: TooltipBehavior(
          enable: true,
          canShowMarker: false,
          builder: (data, point, series, pointIndex, seriesIndex) {
            final p = data as _DayPoint;
            final lines = <String>[];
            if (isBp) {
              lines.add('${(p.sys ?? 0).round()}/${(p.dia ?? 0).round()} mmHg');
            } else if (isRisk) {
              lines.add('Risk: ${(p.risk ?? 0).round()}%');
            } else {
              lines.add(_glucLabel(p.gluc ?? 1));
            }
            lines.add('${p.count} reading${p.count == 1 ? '' : 's'} that day');
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_longDate(p.day),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(lines[0],
                      style: TextStyle(color: _metricColor.withValues(alpha: 1), fontSize: 12, fontWeight: FontWeight.w700)),
                  Text(lines[1],
                      style: const TextStyle(color: Colors.white60, fontSize: 10)),
                ],
              ),
            );
          },
        ),
        primaryXAxis: CategoryAxis(
          majorGridLines: const MajorGridLines(width: 0),
          axisLine: AxisLine(color: Colors.grey.shade300),
          majorTickLines: const MajorTickLines(size: 0),
          labelStyle: TextStyle(fontSize: 9.5, color: Colors.grey.shade600),
          interval: _isWeekly ? 1 : 5,
        ),
        primaryYAxis: NumericAxis(
          minimum: yMin,
          maximum: yMax,
          interval: yInterval,
          plotBands: bands,
          axisLine: const AxisLine(width: 0),
          majorTickLines: const MajorTickLines(size: 0),
          majorGridLines: MajorGridLines(
            width: 1,
            color: Colors.grey.shade200,
            dashArray: const <double>[4, 4],
          ),
          labelStyle: TextStyle(fontSize: 9.5, color: Colors.grey.shade600),
          axisLabelFormatter: (details) {
            if (isGluc) {
              final v = details.value.toInt();
              final text = v == 1
                  ? 'Normal'
                  : v == 2
                      ? 'Above'
                      : v == 3
                          ? 'High'
                          : '';
              return ChartAxisLabel(text, details.textStyle);
            }
            if (isRisk) {
              return ChartAxisLabel('${details.value.toInt()}%', details.textStyle);
            }
            return ChartAxisLabel(details.text, details.textStyle);
          },
        ),
        series: chartSeries,
      ),
    );
  }

  // Average / Highest / Lowest / Readings for the selected metric & period,
  // calculated from the real readings (not the daily averages).
  Widget _buildStatsGrid(List<_Reading> readings) {
    final withVal = readings.where((r) => _primary(r) != null).toList();
    if (withVal.isEmpty) return const SizedBox.shrink();

    _Reading maxR = withVal.first, minR = withVal.first;
    double sum = 0;
    double sumDia = 0;
    int diaCount = 0;
    for (final r in withVal) {
      final v = _primary(r)!;
      sum += v;
      if (v > _primary(maxR)!) maxR = r;
      if (v < _primary(minR)!) minR = r;
      if (r.dia != null) {
        sumDia += r.dia!;
        diaCount++;
      }
    }
    final avg = sum / withVal.length;

    String avgText;
    switch (_selectedMetric) {
      case 'Cardiovascular Risk':
        avgText = '${avg.round()}%';
        break;
      case 'Glucose Level':
        avgText = _glucLabel(avg);
        break;
      default:
        avgText =
            '${avg.round()}/${diaCount == 0 ? '--' : (sumDia / diaCount).round()}';
    }
    final unit = _selectedMetric == 'Blood Pressure' ? ' mmHg' : '';

    Widget tile(String label, String value, String sub, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey.shade500)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 2),
              Text(sub,
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            tile('Average', '$avgText$unit', 'over ${withVal.length} reading${withVal.length == 1 ? '' : 's'}',
                const Color(0xFF0082FB)),
            const SizedBox(width: 10),
            tile('Readings', '${readings.length}',
                _isWeekly ? 'in last 7 days' : 'in last 30 days',
                const Color(0xFF8B5CF6)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile('Highest', '${_fmtReading(maxR)}$unit', _shortDate(maxR.time),
                const Color(0xFFEF4444)),
            const SizedBox(width: 10),
            tile('Lowest', '${_fmtReading(minR)}$unit', _shortDate(minR.time),
                const Color(0xFF10B981)),
          ],
        ),
      ],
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
    final rawBand = record['risk_band']?.toString().toLowerCase();
    final riskBand = {
      'low': 'Low',
      'moderate': 'Moderate',
      'high': 'High',
    }[rawBand] ?? 'Unknown';

    final rawProb = record['cvd_probability'];
    final validProbability = rawProb is num &&
        rawProb.isFinite &&
        rawProb >= 0 &&
        rawProb <= 1;

    final probability =
        validProbability ? "${((rawProb as num) * 100).toInt()}%" : "--";
    final dateStr = _formatDate(record['created_at']?.toString());
    final statusColor = _getRiskColor(riskBand);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        if (!validProbability || riskBand == 'Unknown') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This prediction record is incomplete.'),
            ),
          );
          return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AiPredictionResultScreen(
              confidenceScore: (rawProb as num).toDouble(),
              riskTier: riskBand,
              modelUsed: record['model_used']?.toString() ?? "Model not recorded",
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

/// One real prediction record, reduced to the values we chart.
class _Reading {
  final DateTime time;
  final double? sys;
  final double? dia;
  final double? gluc;
  final double? risk; // 0-100

  _Reading({required this.time, this.sys, this.dia, this.gluc, this.risk});
}

/// One calendar day on the chart's x-axis (values are null when the user
/// has no reading that day).
class _DayPoint {
  final DateTime day;
  final String label;
  final double? sys;
  final double? dia;
  final double? risk;
  final double? gluc;
  final int count;

  _DayPoint({
    required this.day,
    required this.label,
    this.sys,
    this.dia,
    this.risk,
    this.gluc,
    required this.count,
  });
}