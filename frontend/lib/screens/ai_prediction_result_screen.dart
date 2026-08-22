import 'package:flutter/material.dart';
import 'consult_doctor_screen.dart';
import 'recommendations_screen.dart';

class AiPredictionResultScreen extends StatelessWidget {
  final double confidenceScore;
  final String riskTier;
  final String? modelUsed;
  final Map<String, dynamic>? inputs;
  final String? subtitle; // <-- Added subtitle parameter

  const AiPredictionResultScreen({
    super.key,
    this.confidenceScore = 0.50,
    this.riskTier = "Moderate",
    this.modelUsed = "Random Forest",
    this.inputs,
    this.subtitle, // <-- Optional header note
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
        return const Color(0xFF0D9488); // Teal / Amber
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

  @override
  Widget build(BuildContext context) {
    const Color primaryNavy = Color(0xFF0F172A);
    const Color primaryBlue = Color(0xFF0082FB);
    const Color surfaceBg = Color(0xFFF8FAFC);
    final Color riskColor = _riskColor;
    final scorePercent = (confidenceScore * 100).toInt();

    return Scaffold(
      backgroundColor: surfaceBg,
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
                  const Text(
                    'AI Prediction Result',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primaryNavy,
                      letterSpacing: -0.3,
                    ),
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
        color: riskColor,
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
                                child: Icon(
                                  riskTier.toUpperCase() == "HIGH"
                                      ? Icons.warning_amber_rounded
                                      : Icons.shield_outlined,
                                  color: riskColor,
                                  size: 30,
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
                                color: Colors.grey.shade400,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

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

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ConsultDoctorScreen(),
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
          ],
        ),
      ),
    );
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