import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'api_config.dart';

class HistoryService {
  // Kept for backward compatibility with any code still referencing
  // HistoryService.baseUrl directly -- points at the shared ApiConfig value.
  static const String baseUrl = ApiConfig.baseUrl;

  Future<List<Map<String, dynamic>>> fetchHistory() async {
    final idToken = await _getIdToken();
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/history'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final List records = data['records'] ?? [];
      return List<Map<String, dynamic>>.from(records);
    } else {
      throw Exception("Failed to load history from backend.");
    }
  }

  /// Quick summary: latest risk band/probability + total prediction count.
  /// Backed by GET /history/summary. Used to power the "routine check-up"
  /// reminder on the Notifications screen.
  Future<Map<String, dynamic>> fetchSummary() async {
    final idToken = await _getIdToken();
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/history/summary'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception("Failed to load health summary from backend.");
    }
  }

  Future<String> _getIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("User not authenticated");
    }
    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }
    return idToken;
  }
}