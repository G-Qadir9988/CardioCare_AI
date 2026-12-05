import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'add_health_data_screen.dart';
import 'book_appointment_screen.dart';
import 'recommendations_screen.dart';
import 'services/pdf_report_service.dart';
import 'services/user_service.dart';
import 'widgets/bottom_fade_scroll.dart';

class AiPredictionResultScreen extends StatelessWidget {
  final double confidenceScore;
  final String riskTier;
  final String? modelUsed;
  final Map<String, dynamic>? inputs;
  final String? subtitle; // <-- Added subtitle parameter
  final String? predictionId;

  const AiPredictionResultScreen({
    super.key,
    this.confidenceScore = 0.50,
    this.riskTier = "Moderate",
    this.modelUsed = "Random Forest",
    this.inputs,
    this.subtitle, // <-- Optional header note
    this.predictionId,
  });
  String get _displayTier {
    switch (riskTier.toUpperCase()) {
      case "LOW":
        return "LOW RISK";
      case "HIGH":
        return "HIGH RISK";
      default:
        return "MODERATE RISK";
    }
  }

  Color get _riskColor {
    switch (riskTier.toUpperCase()) {
      case "LOW":
        return const Color(0xFF10B981); // Emerald Green
      case "HIGH":
        return const Color(0xFFEF4444); // Crimson Red
      default:
        return const Color(0xFFF59E0B); // Amber (Moderate)
    }
  }

  // A deeper shade of the risk color, used for text/labels on the tinted
  // hero card so "LOW/MODERATE/HIGH RISK" stays legible instead of blending
  // into the background tint of the same hue.
  Color get _riskTextColor {
    switch (riskTier.toUpperCase()) {
      case "LOW":
        return const Color(0xFF047857); // Deep Emerald
      case "HIGH":
        return const Color(0xFFB91C1C); // Deep Red
      default:
        return const Color(0xFFB45309); // Deep Amber
    }
  }

  // Flat shield icon matching the risk tier's traffic-light color.
  String get _riskShieldAsset {
    switch (riskTier.toUpperCase()) {
      case "LOW":
        return 'assets/images/risk_shield_low_icon.png';
      case "HIGH":
        return 'assets/images/risk_shield_high_icon.png';
      default:
        return 'assets/images/risk_shield_moderate_icon.png';
    }
  }

  IconData get _riskFallbackIcon {
    switch (riskTier.toUpperCase()) {
      case "LOW":
        return Icons.shield_rounded;
      case "HIGH":
        return Icons.warning_amber_rounded;
      default:
        return Icons.shield_moon_rounded;
    }
  }

  // Generates real, dynamic clinical observations based on the user's actual entered data
  List<Map<String, String>> get _dynamicIssues {
    List<Map<String, String>> issues = [];
    final inData = inputs ?? {};

    final apHi = (inData['ap_hi'] as num?)?.toDouble() ?? 120.0;
    final apLo = (inData['ap_lo'] as num?)?.toDouble() ?? 80.0;
    final chol = (inData['cholesterol'] as num?)?.toInt() ?? 1;
    final gluc = (inData['gluc'] as num?)?.toInt() ?? 1;
    final smoke = (inData['smoke'] as num?)?.toInt() ?? 0;

    // Blood Pressure evaluation
    if (apHi >= 140 || apLo >= 90) {
      issues.add({
        "title": "Stage 2 Hypertension ($apHi/$apLo mmHg)",
        "subtitle": "Systolic or diastolic reading is significantly above normal thresholds.",
      });
    } else if (apHi >= 130 || apLo >= 80) {
      issues.add({
        "title": "Elevated Blood Pressure ($apHi/$apLo mmHg)",
        "subtitle": "Borderline hypertension detected. Regular monitoring is advised.",
      });
    }

    // Cholesterol evaluation
    if (chol == 3) {
      issues.add({
        "title": "Critical Cholesterol Level (Level 3)",
        "subtitle": "Serum cholesterol is well above the desirable clinical limit.",
      });
    } else if (chol == 2) {
      issues.add({
        "title": "Borderline High Cholesterol (Level 2)",
        "subtitle": "Elevated lipid profiles can contribute to arterial plaque accumulation.",
      });
    }

    // Glucose evaluation
    if (gluc >= 2) {
      issues.add({
        "title": "Elevated Blood Glucose (Level $gluc)",
        "subtitle": "Higher glucose concentration combined with cardiovascular risk factors.",
      });
    }

    // Lifestyle flags
    if (smoke == 1) {
      issues.add({
        "title": "Active Smoking Factor",
        "subtitle": "Tobacco use substantially accelerates arterial stiffness.",
      });
    }

    // Fallback if no specific high risk factor is triggered
    if (issues.isEmpty) {
      if (riskTier.toUpperCase() == "LOW") {
        issues.add({
          "title": "Optimal Cardiovascular State",
          "subtitle": "All input vitals and lifestyle parameters are within healthy baseline limits.",
        });
      } else {
        issues.add({
          "title": "Moderate Cardiovascular Variance",
          "subtitle": "General cardiovascular risk score influenced by combined baseline parameters.",
        });
      }
    }

    return issues;
  }

  // Edit & Recalculate is only offered when this result carries the full set
  // of inputs (e.g. not the Home "7-day average" view, which has only 3).
  static const List<String> _requiredInputKeys = [
    'age_years', 'gender', 'height_cm', 'weight_kg', 'ap_hi', 'ap_lo',
    'cholesterol', 'gluc', 'smoke', 'alco', 'active',
  ];

  bool get _canEditInputs =>
      subtitle == null &&
      inputs != null &&
      _requiredInputKeys.every((k) => inputs!.containsKey(k) && inputs![k] != null);

  bool get _shouldRecommendDoctor => riskTier.toUpperCase() == 'MODERATE' || riskTier.toUpperCase() == 'HIGH';

  String get _dynamicRecommendation {
    switch (riskTier.toUpperCase()) {
      case "HIGH":
        return "Immediate medical consultation recommended. Prioritize daily BP tracking, reduce dietary sodium under 2g/day, and consult a specialist.";
      case "LOW":
        return "Excellent! Maintain your regular aerobic activity, continue a balanced dietary routine, and undergo routine bi-annual checkups.";
      default:
        return "Adopt lifestyle adjustments: decrease processed salt intake, maintain 30 minutes of daily brisk walking, and re-evaluate in 30 days.";
    }
  }

  // Converts a height in cm to a "175 cm (5'9")" style dual-unit label so
  // users who think in feet/inches can still make sense of the value,
  // regardless of which unit they originally entered it in.
  String _formatHeightDual(num cm) {
    final totalInches = cm / 2.54;
    int feet = totalInches ~/ 12;
    int remInches = (totalInches - feet * 12).round();
    if (remInches == 12) {
      feet += 1;
      remInches = 0;
    }
    return '${cm.toStringAsFixed(0)} cm ($feet\' $remInches")';
  }

  String _levelLabel(dynamic v) {
    switch ((v as num?)?.toInt()) {
      case 2:
        return 'Above Normal';
      case 3:
        return 'Well Above Normal';
      default:
        return 'Normal';
    }
  }

  String _yesNo(dynamic v, {String yes = 'Yes', String no = 'No'}) =>
      (v == 1 || v == '1') ? yes : no;

  // Builds the exact set of inputs this specific prediction was calculated
  // from (Module: History/Add Data traceability), so the result -- and any
  // history entry that reopens this screen -- is never a "black box".
  List<Map<String, dynamic>> get _inputTiles {
    final inData = inputs ?? {};
    if (inData.isEmpty) return [];

    final ageYears = inData['age_years'];
    final heightCm = (inData['height_cm'] as num?)?.toDouble();
    final weightKg = inData['weight_kg'];
    final apHi = inData['ap_hi'];
    final apLo = inData['ap_lo'];

    return [
      if (ageYears != null)
        {
          'icon': Icons.cake_rounded,
          'iconAsset': 'assets/images/age_icon.png',
          'color': const Color(0xFFEF4444),
          'bg': const Color(0xFFFEE2E2),
          'label': 'Age',
          'value': '${(ageYears as num).toInt()} yrs',
        },
      {
        'icon': Icons.wc_rounded,
        'iconAsset': 'assets/images/gender_icon.png',
        'color': const Color(0xFF8B5CF6),
        'bg': const Color(0xFFEDE9FE),
        'label': 'Gender',
        'value': (inData['gender'] == 1) ? 'Female' : 'Male',
      },
      if (heightCm != null)
        {
          'icon': Icons.height_rounded,
          'iconAsset': 'assets/images/height_icon.png',
          'color': const Color(0xFF0EA5E9),
          'bg': const Color(0xFFE0F2FE),
          'label': 'Height',
          'value': _formatHeightDual(heightCm),
        },
      if (weightKg != null)
        {
          'icon': Icons.monitor_weight_outlined,
          'iconAsset': 'assets/images/weight_icon.png',
          'color': const Color(0xFF6366F1),
          'bg': const Color(0xFFEEF2FF),
          'label': 'Weight',
          'value': '${(weightKg as num).toStringAsFixed(0)} kg',
        },
      if (apHi != null && apLo != null)
        {
          'icon': Icons.water_drop_rounded,
          'iconAsset': 'assets/images/blood_pressure_icon.png',
          'color': const Color(0xFF10B981),
          'bg': const Color(0xFFD1FAE5),
          'label': 'Blood Pressure',
          'value': '${(apHi as num).toInt()}/${(apLo as num).toInt()} mmHg',
        },
      {
        'icon': Icons.bubble_chart_rounded,
        'iconAsset': 'assets/images/cholesterol_icon.png',
        'color': const Color(0xFFF59E0B),
        'bg': const Color(0xFFFEF3C7),
        'label': 'Cholesterol',
        'value': _levelLabel(inData['cholesterol']),
      },
      {
        'icon': Icons.bloodtype_rounded,
        'iconAsset': 'assets/images/glucose_icon.png',
        'color': const Color(0xFFF97316),
        'bg': const Color(0xFFFFEDD5),
        'label': 'Glucose',
        'value': _levelLabel(inData['gluc']),
      },
      {
        'icon': Icons.smoking_rooms_rounded,
        'iconAsset': 'assets/images/smoking_icon.png',
        'color': const Color(0xFF64748B),
        'bg': const Color(0xFFF1F5F9),
        'label': 'Smoking',
        'value': _yesNo(inData['smoke']),
      },
      {
        'icon': Icons.local_bar_rounded,
        'iconAsset': 'assets/images/alcohol_icon.png',
        'color': const Color(0xFFEC4899),
        'bg': const Color(0xFFFCE7F3),
        'label': 'Alcohol',
        'value': _yesNo(inData['alco']),
      },
      {
        'icon': Icons.fitness_center_rounded,
        'iconAsset': 'assets/images/physical_activity_icon.png',
        'color': const Color(0xFF059669),
        'bg': const Color(0xFFD1FAE5),
        'label': 'Activity',
        'value': _yesNo(inData['active'], yes: 'Active', no: 'Sedentary'),
      },
    ];
  }

  // Splits the tile list into pairs so each row holds exactly 2 tiles --
  // more reliable than manually computing pixel widths for a Wrap, which
  // can overflow by a fraction of a pixel and collapse into one column.
  List<List<Map<String, dynamic>>> _chunkPairs(List<Map<String, dynamic>> list) {
    final List<List<Map<String, dynamic>>> chunks = [];
    for (var i = 0; i < list.length; i += 2) {
      chunks.add(list.sublist(i, (i + 2 > list.length) ? list.length : i + 2));
    }
    return chunks;
  }

  Widget _buildInputRow(List<Map<String, dynamic>> pair) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _buildInputTile(pair[0])),
            const SizedBox(width: 10),
            Expanded(
              child: pair.length > 1 ? _buildInputTile(pair[1]) : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputTile(Map<String, dynamic> tile) {
    final Color tileColor = tile['color'] as Color;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tile['bg'] as Color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Image.asset(
              tile['iconAsset'] as String? ?? '',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                // Falls back to the Material icon if the flat icon file
                // hasn't been added/renamed yet, so this card (and the
                // History screen's record detail, which reuses this same
                // screen) never breaks over a missing asset.
                return Icon(tile['icon'] as IconData, color: tileColor, size: 18);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile['label'] as String,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: tileColor.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tile['value'] as String,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Generates the PDF report and opens the native share/save sheet so the
  // user can save it to Files/Downloads, send it to a doctor, etc. Loading
  // dialog is always closed exactly once, whether generation succeeds or fails.
  Future<void> _downloadReport(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );

    Uint8List? pdfBytes;
    try {
      String patientName = 'Patient';
      try {
        final user = await UserService().currentUserStream.first;
        if (user != null && user.fullName.trim().isNotEmpty) {
          patientName = user.fullName;
        }
      } catch (_) {
        // Fall back to the generic "Patient" label if the profile can't be read.
      }

      pdfBytes = await PdfReportService.generate(
        patientName: patientName,
        riskTier: riskTier,
        confidenceScore: confidenceScore,
        modelUsed: modelUsed ?? 'Random Forest',
        inputs: inputs ?? {},
        keyFactors: _dynamicIssues,
        recommendation: _dynamicRecommendation,
      );
    } catch (_) {
      pdfBytes = null;
    }

    if (context.mounted) Navigator.pop(context); // close loading dialog

    if (pdfBytes == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't generate the report. Please try again.")),
        );
      }
      return;
    }

    final fileName = 'CardioCare_Report_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);
    final Color riskColor = _riskColor;
    final scorePercent = (confidenceScore * 100).toInt();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // 1. TOP BAR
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
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: primaryNavy, size: 18),
                      tooltip: "Back",
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Image.asset(
                          'assets/images/ai_prediction_result_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            // Falls back to a Material icon if the flat icon
                            // file hasn't been added/renamed yet.
                            return const Icon(Icons.insights_rounded, color: primaryNavy, size: 18);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'AI Prediction Result',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: primaryNavy,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF0284C7), size: 20),
                  ),
                ],
              ),
            ),

            // 2. SCROLLABLE BODY
            Expanded(
              child: BottomFadeScroll(
            fadeColor: surfaceBg,
            child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A. HERO RISK CARD
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            riskColor.withValues(alpha: 0.07),
                            riskColor.withValues(alpha: 0.015),
                            Colors.white,
                          ],
                          stops: const [0.0, 0.32, 0.6],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: riskColor.withValues(alpha: 0.16)),
                        boxShadow: [
                          BoxShadow(
                            color: riskColor.withValues(alpha: 0.08),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                            // Inside the Hero Risk Card Column:
Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      subtitle ?? 'Evaluated Risk Tier', // Shows "7-Day Average Assessment" or default
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: subtitle != null ? const Color(0xFF0082FB) : Colors.grey.shade500,
      ),
    ),
    const SizedBox(height: 4),
    Text(
      _displayTier,
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w900,
        color: _riskTextColor,
        letterSpacing: 0.2,
      ),
    ),
  ],
),
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: riskColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: riskColor.withValues(alpha: 0.25)),
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Image.asset(
                                  _riskShieldAsset,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    // Falls back to a Material icon if the
                                    // flat icon file hasn't been added/renamed
                                    // yet, so the badge never breaks over a
                                    // missing asset.
                                    return Icon(
                                      _riskFallbackIcon,
                                      color: riskColor,
                                      size: 30,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Risk Probability',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blueGrey.shade600,
                                ),
                              ),
                              Text(
                                '$scorePercent%',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: primaryNavy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: confidenceScore.clamp(0.0, 1.0),
                              minHeight: 9,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(riskColor),
                            ),
                          ),
                          if (modelUsed != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Inference Model: $modelUsed',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // A2. YOUR HEALTH INPUTS CARD -- the exact values this
                    // specific prediction was calculated from (also shown
                    // when reopening a History entry).
                    if (_inputTiles.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.fact_check_rounded, color: primaryNavy, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    subtitle != null ? 'Your 7-Day Average Inputs' : 'Your Health Inputs',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: primaryNavy,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                                if (_canEditInputs)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => AddHealthDataScreen(
                                            initialInputs: Map<String, dynamic>.from(inputs!),
                                          ),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: primaryBlue.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: primaryBlue.withValues(alpha: 0.25)),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.edit_rounded, size: 13, color: primaryBlue),
                                          SizedBox(width: 4),
                                          Text(
                                            'Edit',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: primaryBlue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle != null
                                  ? 'Averaged over your last 7 days of entries \u2014 used to calculate this result.'
                                  : (_canEditInputs
                                      ? 'The exact values used to calculate this result. Tap Edit to try different values.'
                                      : 'The exact values used to calculate this result.'),
                              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                            ),
                            const SizedBox(height: 14),
                            Column(
                              children: [
                                for (final pair in _chunkPairs(_inputTiles)) _buildInputRow(pair),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // A3. INPUT LEVELS BAR CHART -- all 7 inputs on one
                    // chart, shown alongside the info-tile cards above
                    // whenever there's data to chart.
                    if (_inputTiles.isNotEmpty) ...[
                      _buildRiskFactorChart(),
                      const SizedBox(height: 16),
                    ],

                    // B. DYNAMIC HEALTH ISSUES CARD
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.insights_rounded, color: primaryNavy, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Identified Key Factors',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: primaryNavy,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          for (int i = 0; i < _dynamicIssues.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            _buildIssueRow(
                              _dynamicIssues[i]["title"]!,
                              _dynamicIssues[i]["subtitle"]!,
                              riskColor,
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // C. RECOMMENDATION CARD
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 14,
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
                                const Text(
                                  'Action Recommendation',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: primaryNavy,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _dynamicRecommendation,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.blueGrey.shade600,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: primaryBlue.withValues(alpha: 0.2)),
                            ),
                            child: const Icon(
                              Icons.medical_information_rounded,
                              color: primaryBlue,
                              size: 30,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // NEW: DOWNLOAD REPORT BUTTON
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () => _downloadReport(context),
                        icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 20),
                        label: const Text(
                          "Download Report (PDF)",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryNavy,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                          elevation: 0,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 3. ACTION BUTTONS
                    Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00C853), Color(0xFF0091EA)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0091EA).withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, '/history'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                        ),
                        child: const Text(
                          "View Full History",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => RecommendationsScreen(
                                riskTier: riskTier,
                                inputs: inputs,
                              ),
                            ),
                          );
                        },
                        icon: Icon(Icons.eco_rounded, color: riskColor, size: 18),
                        label: Text(
                          "View Personalized Recommendations",
                          style: TextStyle(
                            color: riskColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: BorderSide(color: riskColor.withValues(alpha: 0.4), width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (_shouldRecommendDoctor) SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => BookAppointmentScreen(
                                attachedPredictionId: predictionId,
                              ),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: BorderSide(color: Colors.grey.shade300, width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: const Text(
                          "Consult Doctor",
                          style: TextStyle(
                            color: primaryNavy,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
          ),
            ),
          ],
        ),
      ),
    );
  }

  // Renders all 7 inputs together as one bar chart -- bar height/color shows
  // severity (green/amber/red), the label on each bar shows the real value
  // (e.g. "136/76", "Above Normal", "Sedentary") so it's still meaningful,
  // not just an abstract number. Uses the same Syncfusion charts package
  // family already used for the gauge on the Home screen.
  Widget _buildRiskFactorChart() {
    final levels = _riskFactorLevels;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Icon(Icons.bar_chart_rounded, color: Color(0xFF0F172A), size: 18),
                SizedBox(width: 8),
                Text(
                  'Input Levels Overview',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              subtitle != null
                  ? 'How each 7-day-average input compares -- green is normal, red needs attention.'
                  : 'How each input compares -- green is normal, red needs attention.',
              style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
            ),
          ),
          SizedBox(
            height: 220,
            child: SfCartesianChart(
              margin: const EdgeInsets.only(top: 16),
              plotAreaBorderWidth: 0,
              primaryXAxis: CategoryAxis(
                majorGridLines: const MajorGridLines(width: 0),
                axisLine: AxisLine(color: Colors.grey.shade300),
                labelStyle: TextStyle(fontSize: 9.5, color: Colors.grey.shade600),
              ),
              primaryYAxis: const NumericAxis(
                minimum: 0,
                maximum: 3,
                interval: 1,
                isVisible: false,
              ),
              tooltipBehavior: TooltipBehavior(
                enable: true,
                canShowMarker: false,
                builder: (data, point, series, pointIndex, seriesIndex) {
                  final entry = data as Map<String, dynamic>;
                  final level = entry['level'] as int;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (entry['label'] as String).replaceAll('\n', ' '),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${entry['value']} \u2022 ${_severityLabel(level)}',
                          style: TextStyle(color: _levelColor(level), fontSize: 11),
                        ),
                      ],
                    ),
                  );
                },
              ),
              series: <CartesianSeries>[
                ColumnSeries<Map<String, dynamic>, String>(
                  name: 'Risk Level',
                  dataSource: levels,
                  xValueMapper: (data, _) => data['label'] as String,
                  // Height is level+1 (1/2/3), not the raw 0-2 level --
                  // otherwise a "Normal"/"No" bar at level 0 would render
                  // with zero height and look like a missing bar instead
                  // of a good result. Color still comes from the true
                  // 0-2 severity below, so green/amber/red stays accurate.
                  yValueMapper: (data, _) => (data['level'] as int) + 1,
                  pointColorMapper: (data, _) => _levelColor(data['level'] as int),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  width: 0.55,
                  dataLabelSettings: DataLabelSettings(
                    isVisible: true,
                    labelAlignment: ChartDataLabelAlignment.outer,
                    textStyle: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                    builder: (data, point, series, pointIndex, seriesIndex) {
                      return Text(
                        data['value'] as String,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Converts the 7-day-average inputs into a common 0-2 severity scale so
  // they can all sit on one bar chart together, even though they're stored
  // very differently (BP is a real number, Cholesterol/Glucose are 1-3
  // level codes, Smoking/Alcohol/Activity are 0/1 flags). Gender is left
  // out -- it isn't a risk "level". 0 = Normal/good, 1 = Elevated, 2 = High.
  List<Map<String, dynamic>> get _riskFactorLevels {
    final inData = inputs ?? {};

    final apHi = (inData['ap_hi'] as num?)?.toDouble() ?? 120.0;
    final apLo = (inData['ap_lo'] as num?)?.toDouble() ?? 80.0;
    final chol = (inData['cholesterol'] as num?)?.toInt() ?? 1;
    final gluc = (inData['gluc'] as num?)?.toInt() ?? 1;
    final smoke = (inData['smoke'] as num?)?.toInt() ?? 0;
    final alco = (inData['alco'] as num?)?.toInt() ?? 0;
    final active = (inData['active'] as num?)?.toInt() ?? 1;

    int bpLevel;
    if (apHi >= 140 || apLo >= 90) {
      bpLevel = 2;
    } else if (apHi >= 130 || apLo >= 80) {
      bpLevel = 1;
    } else {
      bpLevel = 0;
    }

    return [
      {
        'label': 'Blood\nPressure',
        'level': bpLevel,
        'value': '${apHi.toInt()}/${apLo.toInt()}',
      },
      {
        'label': 'Cholesterol',
        'level': (chol - 1).clamp(0, 2),
        'value': _levelLabel(chol),
      },
      {
        'label': 'Glucose',
        'level': (gluc - 1).clamp(0, 2),
        'value': _levelLabel(gluc),
      },
      {
        'label': 'Smoking',
        'level': smoke == 1 ? 2 : 0,
        'value': _yesNo(smoke),
      },
      {
        'label': 'Alcohol',
        'level': alco == 1 ? 2 : 0,
        'value': _yesNo(alco),
      },
      {
        // Sedentary is the risk state here, so it's flipped: active == 0
        // (Sedentary) is the "high" bar, active == 1 is "normal".
        'label': 'Activity',
        'level': active == 1 ? 0 : 2,
        'value': active == 1 ? 'Active' : 'Sedentary',
      },
    ];
  }

  Color _levelColor(int level) {
    switch (level) {
      case 2:
        return const Color(0xFFEF4444); // red
      case 1:
        return const Color(0xFFF59E0B); // amber
      default:
        return const Color(0xFF10B981); // green
    }
  }

  String _severityLabel(int level) {
    switch (level) {
      case 2:
        return 'High';
      case 1:
        return 'Elevated';
      default:
        return 'Normal';
    }
  }

  Widget _buildIssueRow(String title, String subtitle, Color bulletColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 5),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: bulletColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
