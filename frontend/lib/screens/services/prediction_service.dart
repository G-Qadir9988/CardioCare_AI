import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';

/// Handles calling the CardioCare AI backend's /predict endpoint.
class PredictionService {
  // ---------------------------------------------------------------------
  // IMPORTANT: change this depending on where you're running the app
  // ---------------------------------------------------------------------
  // Android Emulator  -> "http://10.0.2.2:8000"
  // iOS Simulator     -> "http://127.0.0.1:8000"
  // Chrome / Web      -> "http://127.0.0.1:8000"
  // Physical phone    -> "http://<YOUR_PC_LAN_IP>:8000"  (e.g. 192.168.1.5)
  //                      Phone and PC must be on the SAME WiFi network.
  //                      Find your PC's IP with `ipconfig` (look for IPv4 Address).
  static const String baseUrl = "http://127.0.0.1:8000";

  /// Sends patient health data to the backend and returns the prediction result.
  /// Throws an Exception with a readable message if anything goes wrong.
  Future<Map<String, dynamic>> predictRisk(Map<String, dynamic> healthData) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("You must be logged in to get a prediction.");
    }

    // Get Firebase ID token -- backend verifies this on every request
    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }

    Uri url;
    http.Response response;

    try {
      url = Uri.parse('$baseUrl/predict');
      response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode(healthData),
          )
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      // Network-level failure (server not running, wrong IP, no internet, etc.)
      throw Exception(
        "Could not reach the server. Make sure the backend is running "
        "and the IP address in prediction_service.dart is correct.",
      );
    }

    final decoded = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return decoded as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else if (response.statusCode == 422) {
      throw Exception("Invalid data: ${decoded['detail'] ?? 'please check your inputs'}");
    } else {
      throw Exception(decoded['detail']?.toString() ?? "Prediction failed. Please try again.");
    }
  }
}