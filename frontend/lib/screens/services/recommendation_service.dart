import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'api_config.dart';

/// Handles calling the CardioCare AI backend's /recommendations endpoint.
/// Mirrors the style of PredictionService / HistoryService so it's a drop-in
/// sibling in lib/screens/services/.
class RecommendationService {

  /// Fetches personalized recommendations built from the user's most
  /// recent saved prediction in Firestore. Use this when opening the
  /// Recommendations screen on its own (e.g. from a menu), with no
  /// prediction data already in hand.
  Future<Map<String, dynamic>> fetchLatestRecommendations() async {
    final idToken = await _getIdToken();

    http.Response response;
    try {
      response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/recommendations'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
          )
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running "
        "and the IP address in recommendation_service.dart is correct.",
      );
    }

    return _handleResponse(response);
  }

  /// Generates recommendations directly from a record + risk band that the
  /// caller already has in memory (e.g. right after a /predict call).
  /// Avoids a second Firestore round trip on the backend.
  Future<Map<String, dynamic>> fetchRecommendationsFor({
    required Map<String, dynamic> record,
    required String riskBand,
  }) async {
    final idToken = await _getIdToken();

    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/recommendations'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'record': record,
              'risk_band': riskBand,
            }),
          )
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw Exception(
        "Could not reach the server. Make sure the backend is running "
        "and the IP address in recommendation_service.dart is correct.",
      );
    }

    return _handleResponse(response);
  }

  Future<String> _getIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("You must be logged in to view recommendations.");
    }
    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }
    return idToken;
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final decoded = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return decoded as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else if (response.statusCode == 404) {
      throw Exception(
        decoded['detail']?.toString() ??
            "No prediction history found yet. Run a prediction first.",
      );
    } else {
      throw Exception(
        decoded['detail']?.toString() ?? "Failed to load recommendations.",
      );
    }
  }
}