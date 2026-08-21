import 'package:flutter/material.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/education_screen.dart';
import 'screens/recommendations_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/add_health_data_screen.dart';
import 'screens/ai_prediction_result_screen.dart'; // <-- Import AI Prediction Result Screen
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:frontend/screens/consult_doctor_screen.dart'; // Adjust path if needed



void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const CardioCareApp());
}

class CardioCareApp extends StatelessWidget {
  const CardioCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CardioCare AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const SplashScreen(),
     routes: {
  '/login': (context) => const LoginScreen(),
  '/signup': (context) => const SignupScreen(),
  '/home': (context) => const HomeScreen(),
  '/history': (context) => const HistoryScreen(),
  '/chat': (context) => const ChatScreen(),
  '/education': (context) => const EducationScreen(),
  '/profile': (context) => const ProfileScreen(),
  '/notifications': (context) => const NotificationsScreen(),
  '/add_data': (context) => const AddHealthDataScreen(),
  '/ai_prediction': (context) => const AiPredictionResultScreen(),
  '/recommendations': (context) => const RecommendationsScreen(), // <-- Added Route
  '/consult_doctor': (context) => const ConsultDoctorScreen(),
},
    );
  }
}