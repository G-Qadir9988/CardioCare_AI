import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';

import 'screens/services/push_notification_service.dart';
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
import 'screens/ai_prediction_result_screen.dart';
import 'screens/medications_screen.dart';
import 'screens/personal_information_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/consult_doctor_screen.dart';
import 'screens/emergency_guide_screen.dart'; // <-- Added Emergency Screen
import 'screens/help_support_screen.dart';
import 'screens/about_us_screen.dart';
import 'screens/terms_conditions_screen.dart';
import 'screens/doctor_home_screen.dart';
import 'screens/book_appointment_screen.dart';
import 'screens/my_appointments_screen.dart';
import 'screens/role_select_screen.dart';
import 'screens/widgets/cardio_care_theme.dart';

/// Global navigator key so PushNotificationService can navigate to the
/// Notifications screen from a tapped push, even without a BuildContext
/// (e.g. app launched cold by tapping a notification).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Must be registered before runApp() -- handles pushes that arrive while
  // the app is backgrounded or fully terminated.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  runApp(const CardioCareApp());

  // Fire-and-forget: sets up notification channels/listeners, requests
  // permission, and syncs the FCM token if someone is already logged in.
  PushNotificationService.instance.init(navigatorKey);
}

class CardioCareApp extends StatelessWidget {
  const CardioCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CardioCare AI',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: CardioCareTheme.light,
      navigatorObservers: [cardioCareRouteObserver],
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ValueListenableBuilder<int>(
              valueListenable: cardioCarePattern,
              builder: (context, pattern, _) =>
                  CardioCarePatternBackground(pattern: pattern),
            ),
          ),
          if (child != null) child,
        ],
      ),
      home: const SplashScreen(),
      routes: {
        '/role_select': (context) => const RoleSelectScreen(),
        '/login': (context) => const LoginScreen(role: 'patient'),
        '/doctor_login': (context) => const LoginScreen(role: 'doctor'),
        '/signup': (context) => const SignupScreen(),
        '/home': (context) => const HomeScreen(),
        '/history': (context) => const HistoryScreen(),
        '/chat': (context) => const ChatScreen(),
        '/education': (context) => const EducationScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/notifications': (context) => const NotificationsScreen(),
        '/add_data': (context) => const AddHealthDataScreen(),
        '/add_health_data': (context) => const AddHealthDataScreen(), // Alias
        '/ai_prediction': (context) => const AiPredictionResultScreen(),
        '/recommendations': (context) => const RecommendationsScreen(),
        '/medications': (context) => const MedicationsScreen(),
        '/personal_info': (context) => const PersonalInformationScreen(),
        '/settings': (context) => const SettingsScreen(),
        '/consult_doctor': (context) => const ConsultDoctorScreen(),
        '/emergency': (context) => const EmergencyGuideScreen(), // <-- Registered route
        '/help_support': (context) => const HelpSupportScreen(),
        '/about_us': (context) => const AboutUsScreen(),
        '/terms_conditions': (context) => const TermsConditionsScreen(),
        '/doctor_home': (context) => const DoctorHomeScreen(),
        '/book_appointment': (context) => const BookAppointmentScreen(),
        '/my_appointments': (context) => const MyAppointmentsScreen(),
      },
    );
  }
}
