import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Builds a clean, medical-report-style PDF for a single CVD risk
/// prediction: patient info, the risk score, every input value that was
/// used to calculate it, the identified key factors, and the
/// recommendation -- with a disclaimer + page numbers on every page.
class PdfReportService {
  static const PdfColor _navy = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _grey600 = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _grey200 = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _grey50 = PdfColor.fromInt(0xFFF8FAFC);

  static PdfColor _riskColor(String riskTier) {
    switch (riskTier.toUpperCase()) {
      case 'LOW':
        return const PdfColor.fromInt(0xFF10B981);
      case 'HIGH':
        return const PdfColor.fromInt(0xFFEF4444);
      default:
        return const PdfColor.fromInt(0xFFF59E0B);
    }
  }

  static String _displayTier(String riskTier) {
    switch (riskTier.toUpperCase()) {
      case 'LOW':
        return 'LOW RISK';
      case 'HIGH':
        return 'HIGH RISK';
      default:
        return 'MODERATE RISK';
    }
  }

  static String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour12:$minute $ampm';
  }

  static String _levelLabel(dynamic v) {
    switch ((v as num?)?.toInt()) {
      case 2:
        return 'Above Normal';
      case 3:
        return 'Well Above Normal';
      default:
        return 'Normal';
    }
  }

  static String _yesNo(dynamic v, {String yes = 'Yes', String no = 'No'}) =>
      (v == 1 || v == '1') ? yes : no;

  static String _heightDual(num cm) {
    final totalInches = cm / 2.54;
    int feet = totalInches ~/ 12;
    int remInches = (totalInches - feet * 12).round();
    if (remInches == 12) {
      feet += 1;
      remInches = 0;
    }
    return '${cm.toStringAsFixed(0)} cm ($feet\' $remInches")';
  }

  /// Generates the report and returns the raw PDF bytes, ready to be
  /// saved/shared/printed (e.g. via the `printing` package).
  static Future<Uint8List> generate({
    required String patientName,
    required String riskTier,
    required double confidenceScore,
    required String modelUsed,
    required Map<String, dynamic> inputs,
    required List<Map<String, String>> keyFactors,
    required String recommendation,
  }) async {
    final doc = pw.Document();
    final int percent = (confidenceScore * 100).round().clamp(0, 100);
    final PdfColor riskColor = _riskColor(riskTier);
    final String generatedOn = _formatDateTime(DateTime.now());

    Uint8List? logoBytes;
    try {
      final data = await rootBundle.load('assets/images/logo.png');
      logoBytes = data.buffer.asUint8List();
    } catch (_) {
      logoBytes = null;
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 26, 32, 26),
        header: (context) => _buildHeader(logoBytes, generatedOn),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 6),
          _buildPatientInfoCard(patientName, inputs, modelUsed),
          pw.SizedBox(height: 14),
          _buildRiskCard(riskTier, percent, riskColor),
          pw.SizedBox(height: 14),
          _buildInputsTable(inputs),
          pw.SizedBox(height: 14),
          _buildKeyFactors(keyFactors, riskColor),
          pw.SizedBox(height: 14),
          _buildRecommendation(recommendation),
        ],
      ),
    );

    return doc.save();
  }

  /// Creates a shareable visit summary containing the doctor's saved result.
  static Future<Uint8List> generateConsultationSummary({
    required String patientName,
    required String doctorName,
    required String appointmentDate,
    required String timeSlot,
    required Map<String, dynamic> consultation,
  }) async {
    final doc = pw.Document();
    Uint8List? logoBytes;
    try {
      final data = await rootBundle.load('assets/images/logo.png');
      logoBytes = data.buffer.asUint8List();
    } catch (_) {}
    List<String> strings(dynamic value) => value is List
        ? value.map((item) => item.toString()).where((item) => item.trim().isNotEmpty).toList()
        : const [];
    final prescriptions = consultation['prescription'] is List
        ? (consultation['prescription'] as List).whereType<Map>().map((item) =>
            '${item['name'] ?? 'Medicine'} — ${item['dose'] ?? ''}; ${item['frequency'] ?? ''}; ${item['duration'] ?? ''}').toList()
        : <String>[];
    pw.Widget section(String title, List<String> items) => pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: _grey50,
            border: pw.Border.all(color: _grey200),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy, fontSize: 11)),
            pw.SizedBox(height: 5),
            if (items.isEmpty) pw.Text('None recorded', style: const pw.TextStyle(color: _grey600, fontSize: 9)),
            ...items.map((item) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 3),
                  child: pw.Text('• $item', style: const pw.TextStyle(fontSize: 9, color: _navy)),
                )),
          ]),
        );
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 26, 32, 26),
      header: (context) => _buildHeader(logoBytes, _formatDateTime(DateTime.now())),
      footer: (context) => _buildFooter(context),
      build: (context) => [
        pw.SizedBox(height: 8),
        pw.Text('Consultation Summary', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _navy)),
        pw.SizedBox(height: 12),
        section('Visit details', [
          'Patient: $patientName',
          'Doctor: Dr. $doctorName',
          'Appointment: $appointmentDate at $timeSlot',
        ]),
        section('Diagnosis', [consultation['diagnosis']?.toString() ?? 'Not recorded']),
        section('Doctor notes', [consultation['notes']?.toString() ?? '']),
        section('Lifestyle suggestions', strings(consultation['lifestyleSuggestions'])),
        section('Prescription', prescriptions),
        section('Recommended tests', strings(consultation['recommendedTests'])),
        if (consultation['followUpDate'] != null)
          section('Follow-up date', [consultation['followUpDate'].toString()]),
        pw.SizedBox(height: 8),
        pw.Text('Keep this summary for your records. Follow the treatment plan provided by your doctor.',
            style: const pw.TextStyle(fontSize: 8, color: _grey600)),
      ],
    ));
    return doc.save();
  }

  static pw.Widget _buildHeader(Uint8List? logoBytes, String generatedOn) {
    return pw.Column(
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logoBytes != null) ...[
              pw.ClipRRect(
                horizontalRadius: 8,
                verticalRadius: 8,
                child: pw.Image(
                  pw.MemoryImage(logoBytes),
                  width: 34,
                  height: 34,
                  fit: pw.BoxFit.cover,
                ),
              ),
              pw.SizedBox(width: 10),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CardioCare AI',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  pw.Text(
                    'Cardiovascular Risk Assessment Report',
                    style: const pw.TextStyle(fontSize: 9, color: _grey600),
                  ),
                ],
              ),
            ),
            pw.Text(
              'Generated: $generatedOn',
              style: const pw.TextStyle(fontSize: 8, color: _grey600),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Divider(color: _grey200, thickness: 1),
      ],
    );
  }

  static pw.Widget _buildFooter(pw.Context context) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Divider(color: _grey200, thickness: 0.7),
        pw.SizedBox(height: 4),
        pw.Text(
          'This report was generated by an AI-based cardiovascular risk prediction system and is intended for '
          'informational purposes only. It is not a substitute for professional medical diagnosis or '
          'treatment -- please consult a qualified physician.',
          style: pw.TextStyle(
            fontSize: 6.5,
            color: _grey600,
            fontStyle: pw.FontStyle.italic,
          ),
          textAlign: pw.TextAlign.center,
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          'CardioCare AI  \u2022  Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 7, color: _grey600),
        ),
      ],
    );
  }

  static pw.Widget _infoColumn(String label, String value) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7.5,
              color: _grey600,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPatientInfoCard(
    String patientName,
    Map<String, dynamic> inputs,
    String modelUsed,
  ) {
    final gender = (inputs['gender'] == 1) ? 'Female' : 'Male';
    final age = (inputs['age_years'] as num?)?.toInt();
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _grey50,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _grey200),
      ),
      child: pw.Row(
        children: [
          _infoColumn('Patient', patientName),
          _infoColumn('Age / Gender', age != null ? '$age yrs \u2022 $gender' : gender),
          _infoColumn('Model Used', modelUsed),
        ],
      ),
    );
  }

  static pw.Widget _buildRiskCard(String riskTier, int percent, PdfColor riskColor) {
    final safePercent = percent.clamp(1, 99);
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _navy,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CARDIOVASCULAR RISK',
                    style: pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.white,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _displayTier(riskTier),
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: riskColor,
                    ),
                  ),
                ],
              ),
              pw.Text(
                '$percent%',
                style: pw.TextStyle(
                  fontSize: 26,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.ClipRRect(
            horizontalRadius: 5,
            verticalRadius: 5,
            child: pw.Row(
              children: [
                pw.Expanded(
                  flex: safePercent,
                  child: pw.Container(height: 8, color: riskColor),
                ),
                pw.Expanded(
                  flex: 100 - safePercent,
                  child: pw.Container(height: 8, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _tableCell(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: _grey600)),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildInputsTable(Map<String, dynamic> inputs) {
    final heightCm = (inputs['height_cm'] as num?)?.toDouble();

    final rows = <List<String>>[
      [
        'Age',
        inputs['age_years'] != null ? '${(inputs['age_years'] as num).toInt()} yrs' : '--',
      ],
      ['Gender', (inputs['gender'] == 1) ? 'Female' : 'Male'],
      ['Height', heightCm != null ? _heightDual(heightCm) : '--'],
      [
        'Weight',
        inputs['weight_kg'] != null ? '${(inputs['weight_kg'] as num).toStringAsFixed(0)} kg' : '--',
      ],
      [
        'Blood Pressure',
        (inputs['ap_hi'] != null && inputs['ap_lo'] != null)
            ? '${(inputs['ap_hi'] as num).toInt()}/${(inputs['ap_lo'] as num).toInt()} mmHg'
            : '--',
      ],
      ['Cholesterol', _levelLabel(inputs['cholesterol'])],
      ['Glucose', _levelLabel(inputs['gluc'])],
      ['Smoking', _yesNo(inputs['smoke'])],
      ['Alcohol', _yesNo(inputs['alco'])],
      ['Physical Activity', _yesNo(inputs['active'], yes: 'Active', no: 'Sedentary')],
    ];

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _grey200),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Health Inputs Used For This Assessment',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(1),
              1: pw.FlexColumnWidth(1),
            },
            children: [
              for (int i = 0; i < rows.length; i += 2)
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: (i ~/ 2) % 2 == 0 ? _grey50 : PdfColors.white,
                  ),
                  children: [
                    _tableCell(rows[i][0], rows[i][1]),
                    if (i + 1 < rows.length)
                      _tableCell(rows[i + 1][0], rows[i + 1][1])
                    else
                      pw.SizedBox(),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildKeyFactors(List<Map<String, String>> keyFactors, PdfColor riskColor) {
    if (keyFactors.isEmpty) return pw.SizedBox();
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _grey200),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Identified Key Factors',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 8),
          for (int i = 0; i < keyFactors.length; i++) ...[
            if (i > 0) pw.SizedBox(height: 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 3),
                  width: 5,
                  height: 5,
                  decoration: pw.BoxDecoration(color: riskColor, shape: pw.BoxShape.circle),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        keyFactors[i]['title'] ?? '',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        keyFactors[i]['subtitle'] ?? '',
                        style: const pw.TextStyle(fontSize: 8, color: _grey600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildRecommendation(String recommendation) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFEFF6FF),
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: const PdfColor.fromInt(0xFFBFDBFE)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Action Recommendation',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            recommendation,
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColor.fromInt(0xFF334155)),
          ),
        ],
      ),
    );
  }
}