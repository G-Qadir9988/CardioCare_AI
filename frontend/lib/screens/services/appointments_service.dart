import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

class AppointmentsService {
  Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in first.');
    final token = await user.getIdToken();
    if (token == null) throw Exception('Your session expired. Please sign in again.');
    return {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};
  }

  Future<dynamic> _request(String path, {String method = 'GET', Map<String, dynamic>? body, Map<String, String>? query}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
    final headers = await _headers();
    late http.Response response;
    if (method == 'POST') {
      response = await http.post(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(const Duration(seconds: 30));
    } else if (method == 'PATCH') {
      response = await http.patch(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(const Duration(seconds: 30));
    } else {
      response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
    }
    dynamic decoded;
    try { decoded = jsonDecode(response.body); } catch (_) { decoded = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded is Map ? decoded['detail']?.toString() : null;
      throw Exception(detail ?? 'Request failed (${response.statusCode}).');
    }
    return decoded;
  }

  Future<List<Map<String, dynamic>>> fetchDoctors() async => List<Map<String, dynamic>>.from(await _request('/appointments/doctors') as List);
  Future<List<Map<String, dynamic>>> fetchSlots(String doctorId, DateTime date) async {
    final dateString = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final result = await _request('/appointments/slots', query: {'doctor_id': doctorId, 'date': dateString});
    return List<Map<String, dynamic>>.from((result as Map)['slots'] as List);
  }
  Future<Map<String, dynamic>> book({required String doctorId, required DateTime date, required String time, required String reason, required String symptoms, required bool historyConsent, String? predictionId}) async {
    final dateString = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return Map<String, dynamic>.from(await _request('/appointments', method: 'POST', body: {
      'doctor_id': doctorId, 'appointment_date': dateString, 'time_slot': time,
      'reason': reason, 'symptoms': symptoms, 'history_consent': historyConsent,
      'attached_prediction_id': predictionId,
    }) as Map);
  }
  Future<List<Map<String, dynamic>>> fetchMine() async => List<Map<String, dynamic>>.from(await _request('/appointments/mine') as List);
  Future<Map<String, dynamic>> respond(String id, String action, {String? rejectionReason}) async => Map<String, dynamic>.from(await _request('/appointments/$id/respond', method: 'POST', body: {'action': action, 'rejection_reason': rejectionReason}) as Map);
  Future<Map<String, dynamic>> proposeReschedule(String id, DateTime date, String time, {String? message}) async {
    final dateString = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return Map<String, dynamic>.from(await _request('/appointments/$id/reschedule', method: 'POST', body: {'appointment_date': dateString, 'time_slot': time, 'message': message}) as Map);
  }
  Future<Map<String, dynamic>> respondReschedule(String id, String action) async => Map<String, dynamic>.from(await _request('/appointments/$id/reschedule-response', method: 'POST', body: {'action': action}) as Map);
  Future<Map<String, dynamic>> cancel(String id) async => Map<String, dynamic>.from(await _request('/appointments/$id/cancel', method: 'POST') as Map);
  Future<Map<String, dynamic>> saveConsultation(String id, Map<String, dynamic> data) async => Map<String, dynamic>.from(await _request('/appointments/$id/consultation', method: 'POST', body: data) as Map);
  Future<Map<String, dynamic>> requestHistoryAccess(String id) async => Map<String, dynamic>.from(await _request('/appointments/$id/history-access-request', method: 'POST') as Map);
  Future<void> respondHistoryAccess(String id, String decision) async { await _request('/appointments/$id/history-access-response', method: 'POST', body: {'decision': decision}); }
  Future<Map<String, dynamic>> fetchHistoryAccessStatus(String id) async => Map<String, dynamic>.from(await _request('/appointments/$id/history-access') as Map);
  Future<Map<String, dynamic>> fetchPatientHistory(String id) async => Map<String, dynamic>.from(await _request('/appointments/$id/patient-history') as Map);
  Future<List<Map<String, dynamic>>> fetchNotifications() async => List<Map<String, dynamic>>.from(await _request('/notifications') as List);
  Future<void> markNotificationRead(String id) async { await _request('/notifications/$id/read', method: 'PATCH'); }
}
