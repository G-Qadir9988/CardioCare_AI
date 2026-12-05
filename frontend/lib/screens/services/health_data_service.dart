import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Stores and reads authenticated vital-sign records through FastAPI.
/// FastAPI writes these records to the server-only Firestore health_data
/// collection, so the ESP32 and the Flutter app use the same data path.
class HealthDataService {
  Future<String> _idToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please log in to save health data.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Could not verify your session. Please log in again.');
    }
    return token;
  }

  Future<void> addReading({
    int? heartRate,
    double? spo2Percent,
    double? systolic,
    double? diastolic,
    double? weightKg,
    String? note,
  }) async {
    final token = await _idToken();
    final payload = <String, dynamic>{
      if (heartRate != null) 'heart_rate': heartRate,
      if (spo2Percent != null) 'spo2_percent': spo2Percent,
      if (systolic != null) 'ap_hi': systolic,
      if (diastolic != null) 'ap_lo': diastolic,
      if (weightKg != null) 'weight_kg': weightKg,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      'source': 'flutter_manual',
    };

    late final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/health-data'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw Exception(
        'Could not reach the backend. Check that it is running and ApiConfig.baseUrl is correct.',
      );
    }

    if (response.statusCode == 200 || response.statusCode == 201) return;
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    if (response.statusCode == 422) {
      final body = jsonDecode(response.body);
      throw Exception('Invalid health reading: ${body['detail'] ?? 'check the values'}');
    }
    try {
      final body = jsonDecode(response.body);
      throw Exception(body['detail']?.toString() ?? 'Could not save health data.');
    } on FormatException {
      throw Exception('Could not save health data (HTTP ${response.statusCode}).');
    }
  }

  Future<Map<String, dynamic>> startDevicePairing() async {
    final token = await _idToken();
    final response = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}/health-data/device/pairing/start'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(<String, dynamic>{}),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw Exception('Unexpected sensor pairing response.');
    }
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    throw _responseError(response, 'Could not start sensor pairing');
  }

  Future<Map<String, dynamic>> getDevicePairingStatus({
    required String sessionId,
  }) async {
    final token = await _idToken();
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/health-data/device/pairing/status',
    ).replace(queryParameters: {'session_id': sessionId});
    final response = await http
        .get(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw Exception('Unexpected sensor pairing status.');
    }
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    throw _responseError(response, 'Could not check sensor pairing status');
  }

  Future<bool> isDevicePairedToCurrentUser() async {
    final token = await _idToken();
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/health-data/device/pairing/status'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      return decoded is Map && decoded['paired'] == true;
    }
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    throw _responseError(response, 'Could not check sensor pairing status');
  }

  Future<void> unpairDevice() async {
    final token = await _idToken();
    final response = await http
        .delete(
          Uri.parse('${ApiConfig.baseUrl}/health-data/device/pairing'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    throw _responseError(response, 'Could not disconnect the sensor');
  }

  Exception _responseError(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body);
      return Exception(body['detail']?.toString() ?? '$fallback (HTTP ${response.statusCode}).');
    } on FormatException {
      return Exception('$fallback (HTTP ${response.statusCode}).');
    }
  }

  Future<List<Map<String, dynamic>>> fetchReadings({int limit = 60}) async {
    final token = await _idToken();
    final response = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}/health-data?limit=$limit'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
      throw Exception('Unexpected health-data response.');
    }
    if (response.statusCode == 401) {
      throw Exception('Session expired. Please log in again.');
    }
    throw Exception('Could not load health readings (HTTP ${response.statusCode}).');
  }
}
