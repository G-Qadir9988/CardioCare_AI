import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'api_config.dart';

/// Handles calling the CardioCare AI backend's Alert & Notification module
/// (GET /alerts, PATCH /alerts/{id}/acknowledge).
///
/// Alerts are created automatically by the backend whenever /predict
/// returns a "High" risk band (see modules/prediction/routes.py). This
/// service just lists them and lets the user acknowledge (mark as read).
class AlertsService {
  /// Fetches the logged-in user's alerts, newest first.
  /// Pass [unacknowledgedOnly] = true to get only unread/unacknowledged ones
  /// (handy for a badge count on the home screen).
  Future<List<Map<String, dynamic>>> fetchAlerts({
    bool unacknowledgedOnly = false,
  }) async {
    final idToken = await _getIdToken();

    final uri = Uri.parse('${ApiConfig.baseUrl}/alerts').replace(
      queryParameters: {
        if (unacknowledgedOnly) 'unacknowledged_only': 'true',
      },
    );

    http.Response response;
    try {
      response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
      ).timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running.",
      );
    }

    if (response.statusCode == 200) {
      final List decoded = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(decoded);
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else {
      throw Exception("Failed to load alerts from backend.");
    }
  }

  /// Marks a single alert as acknowledged (read) on the backend.
  Future<void> acknowledgeAlert(String alertId) async {
    final idToken = await _getIdToken();

    http.Response response;
    try {
      response = await http.patch(
        Uri.parse('${ApiConfig.baseUrl}/alerts/$alertId/acknowledge'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
      ).timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running.",
      );
    }

    if (response.statusCode != 200) {
      throw Exception("Failed to acknowledge alert.");
    }
  }

  /// Permanently dismisses (deletes) an alert on the backend so it doesn't
  /// come back on the next fetch/refresh. Used by the "Dismiss" button.
  Future<void> dismissAlert(String alertId) async {
    final idToken = await _getIdToken();

    http.Response response;
    try {
      response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/alerts/$alertId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
      ).timeout(const Duration(seconds: 15));
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running.",
      );
    }

    if (response.statusCode != 200) {
      throw Exception("Failed to dismiss alert.");
    }
  }

  Future<String> _getIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("You must be logged in to view alerts.");
    }
    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }
    return idToken;
  }
}