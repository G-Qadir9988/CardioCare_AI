import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'api_config.dart';

/// Result of reading a medical report with AI.
/// [fields] holds only values that were found (null = not in the report).
class ReportExtraction {
  final double? heightCm;
  final double? weightKg;
  final double? apHi;
  final double? apLo;
  final double? heartRate;
  final int? cholesterol; // 1 / 2 / 3
  final int? gluc; // 1 / 2 / 3
  final List<String> found;
  final List<String> missing;
  final String? reportDate;

  ReportExtraction({
    this.heightCm,
    this.weightKg,
    this.apHi,
    this.apLo,
    this.heartRate,
    this.cholesterol,
    this.gluc,
    this.found = const [],
    this.missing = const [],
    this.reportDate,
  });

  factory ReportExtraction.fromJson(Map<String, dynamic> json) {
    final f = (json['fields'] as Map?)?.cast<String, dynamic>() ?? {};
    double? d(dynamic v) => v is num ? v.toDouble() : null;
    int? i(dynamic v) => v is num ? v.toInt() : null;
    return ReportExtraction(
      heightCm: d(f['height_cm']),
      weightKg: d(f['weight_kg']),
      apHi: d(f['ap_hi']),
      apLo: d(f['ap_lo']),
      heartRate: d(f['heart_rate']),
      cholesterol: i(f['cholesterol']),
      gluc: i(f['gluc']),
      found: List<String>.from(json['found'] ?? const []),
      missing: List<String>.from(json['missing'] ?? const []),
      reportDate: json['report_date']?.toString(),
    );
  }
}

/// Uploads a report (PDF / image) to POST /reports/extract.
class ReportService {
  Future<ReportExtraction> extractFromReport(
    Uint8List bytes,
    String filename,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("You must be logged in to upload a report.");
    }
    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }

    http.Response response;
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/reports/extract'),
      )
        ..headers['Authorization'] = 'Bearer $idToken'
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));

      final streamed = await request.send().timeout(const Duration(seconds: 90));
      response = await http.Response.fromStream(streamed);
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running "
        "and the address in api_config.dart is correct.",
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    final detail = decoded is Map ? decoded['detail']?.toString() : null;

    if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
      return ReportExtraction.fromJson(decoded);
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else {
      throw Exception(detail ?? "Could not read this report. Please try again.");
    }
  }
}
