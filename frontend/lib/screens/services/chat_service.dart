import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'api_config.dart';

/// Sends chat messages to the backend, which forwards them to Gemini
/// and returns the AI's reply. Auth-scoped via Firebase ID token.
class ChatService {
  Future<String> sendMessage(String message) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception("You must be logged in to chat.");
    }

    final String? idToken = await user.getIdToken();
    if (idToken == null) {
      throw Exception("Could not verify your session. Please log in again.");
    }

    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/chat'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({'message': message}),
          )
          .timeout(const Duration(seconds: 45)); // Gemini can take a while for longer answers
    } on TimeoutException {
      throw Exception("The AI is taking longer than usual. Please try again.");
    } catch (_) {
      throw Exception("Could not reach the server. Make sure the backend is running.");
    }

    final decoded = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return decoded['ai_response'] as String;
    } else if (response.statusCode == 401) {
      throw Exception("Session expired. Please log in again.");
    } else {
      throw Exception(decoded['detail']?.toString() ?? "Chat failed. Please try again.");
    }
  }
}