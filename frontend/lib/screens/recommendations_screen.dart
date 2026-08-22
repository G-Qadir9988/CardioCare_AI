import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'services/recommendation_service.dart';

/// Personalized Recommendations screen.
///
/// Can be opened two ways:
/// 1. Right after a prediction, passing [riskTier] + [inputs] (or the full
///    [preloadedData] map) so it renders instantly without an extra call.
/// 2. Standalone (e.g. from a menu / named route '/recommendations') with
///    no arguments -- in that case it fetches the user's latest saved
///    prediction from the backend automatically.
class RecommendationsScreen extends StatefulWidget {
  final String? riskTier;
  final Map<String, dynamic>? inputs;
  final Map<String, dynamic>? preloadedData;

  const RecommendationsScreen({
    super.key,
    this.riskTier,
    this.inputs,
    this.preloadedData,
  });

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  final RecommendationService _service = RecommendationService();

  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Fields required by the backend's PatientRecord schema. If the inputs
  // passed to this screen don't include all of these (e.g. a shortcut that
  // only carries a couple of fields for a summary card), we can't safely
  // POST them for a fresh calculation -- fall back to fetching the latest
  // full prediction from the backend instead.
  static const List<String> _requiredFields = [
    'age_years', 'gender', 'height_cm', 'weight_kg', 'ap_hi', 'ap_lo',
    'cholesterol', 'gluc', 'smoke', 'alco', 'active',
  ];

  bool get _hasCompleteInputs =>
      widget.inputs != null && _requiredFields.every((f) => widget.inputs!.containsKey(f));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      Map<String, dynamic> result;
      if (widget.preloadedData != null) {
        result = widget.preloadedData!;
      } else if (widget.riskTier != null && _hasCompleteInputs) {
        result = await _service.fetchRecommendationsFor(
          record: widget.inputs!,
          riskBand: widget.riskTier!,
        );
      } else {
        // No complete inputs on hand (or opened standalone) -- pull the
        // user's latest saved prediction from the backend instead.
        result = await _service.fetchLatestRecommendations();
      }

      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  // ---- Risk-driven theme -------------------------------------------------

  String get _riskBand => (_data?['risk_band'] ?? widget.riskTier ?? 'Moderate').toString();

  Color get _riskColor {
    switch (_riskBand.toUpperCase()) {
      case 'LOW':
        return const Color(0xFF10B981); // Emerald green
      case 'HIGH':
        return const Color(0xFFEF4444); // Crimson red
      default:
        return const Color(0xFFF59E0B); // Amber
    }
  }

  Color get _riskBg {
    switch (_riskBand.toUpperCase()) {
      case 'LOW':
        return const Color(0xFFECFDF5);
      case 'HIGH':
        return const Color(0xFFFEF2F2);
      default:
        return const Color(0xFFFFFBEB);
    }
  }

  IconData get _riskIcon {
    switch (_riskBand.toUpperCase()) {
      case 'LOW':
        return Icons.shield_rounded;
      case 'HIGH':
        return Icons.warning_amber_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // Top Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
              child: Row(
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
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _load,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0082FB),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text('Try Again', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    final data = _data ?? {};
    final List<String> diet = List<String>.from(data['diet'] ?? []);
    final List<String> exercise = List<String>.from(data['exercise'] ?? []);
    final List<String> lifestyle = List<String>.from(data['lifestyle'] ?? []);
    final List<String> flags = List<String>.from(data['priority_flags'] ?? []);
    final String summary = data['summary'] ?? '';
    final String checkupFrequency = data['checkup_frequency'] ?? '';

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRiskBanner(summary, checkupFrequency, flags),
            const SizedBox(height: 16),

            _buildRecommendationCard(
              title: 'Diet Plan',
              bgColor: const Color(0xFFE8F8F5),
              bulletColor: Colors.redAccent,
              items: diet,
              lottieAssetPath: 'assets/animations/diet.json',
              fallbackIcon: Icons.restaurant_rounded,
              fallbackIconColor: Colors.green.shade700,
            ),
            const SizedBox(height: 16),

            _buildRecommendationCard(
              title: 'Exercise Plan',
              bgColor: const Color(0xFFEBF3FE),
              bulletColor: const Color(0xFF0082FB),
              items: exercise,
              lottieAssetPath: 'assets/animations/exercise.json',
              fallbackIcon: Icons.directions_run_rounded,
              fallbackIconColor: const Color(0xFF0082FB),
            ),
            const SizedBox(height: 16),

            _buildRecommendationCard(
              title: 'Lifestyle Tips',
              bgColor: const Color(0xFFFFF6ED),
              bulletColor: Colors.orange.shade800,
              items: lifestyle,
              lottieAssetPath: 'assets/animations/lifestyle.json',
              fallbackIcon: Icons.self_improvement_rounded,
              fallbackIconColor: Colors.orange.shade700,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildRiskBanner(String summary, String checkupFrequency, List<String> flags) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: _riskBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _riskColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _riskColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_riskIcon, color: _riskColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_riskBand.toUpperCase()} RISK PLAN',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _riskColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summary,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF334155),
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (checkupFrequency.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.event_available_rounded, size: 15, color: _riskColor),
                const SizedBox(width: 6),
                Text(
                  'Suggested checkup: $checkupFrequency',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _riskColor),
                ),
              ],
            ),
          ],
          if (flags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: flags
                  .map(
                    (flag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _riskColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        flag,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _riskColor),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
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
    if (items.isEmpty) return const SizedBox.shrink();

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
