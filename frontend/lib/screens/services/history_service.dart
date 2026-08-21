import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

class HistoryService {
  static const String baseUrl = "http://127.0.0.1:8000";

  Future<List<Map<String, dynamic>>> fetchHistory() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("User not authenticated");
    }

    final idToken = await user.getIdToken();
    final response = await http.get(
      Uri.parse('$baseUrl/history'),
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
}