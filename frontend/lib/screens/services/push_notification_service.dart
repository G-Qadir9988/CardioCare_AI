import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Background/terminated-state message handler.
/// Must be a TOP-LEVEL function (not a class method), annotated with
/// @pragma('vm:entry-point') so release builds don't tree-shake it away,
/// and registered with FirebaseMessaging.onBackgroundMessage BEFORE
/// runApp() -- see main.dart.
///
/// Android/iOS show the system notification automatically for messages
/// that include a `notification` payload (which is what the backend sends
/// -- see backend/modules/alerts/push_service.py) even while this handler
/// does nothing. This function exists so there's a hook if data-only
/// background processing is ever needed later.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Background FCM message received: ${message.messageId}');
}

/// Wires up Firebase Cloud Messaging for the app:
///  - requests notification permission
///  - shows a system notification while the app is in the FOREGROUND
///    (FCM does not do this automatically -- only background/terminated
///    states get an automatic system notification)
///  - syncs the device's FCM token to the backend (POST /auth/fcm-token)
///    so /predict can push a real device alert on a High CVD risk result
///  - navigates to the Notifications screen when a notification is tapped
class PushNotificationService {
  PushNotificationService._internal();
  static final PushNotificationService instance = PushNotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  GlobalKey<NavigatorState>? _navigatorKey;
  bool _initialized = false;

  static const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
    'cardiocare_alerts',
    'CardioCare Alerts',
    description: 'Critical cardiovascular risk alerts',
    importance: Importance.max,
  );

  /// Call once, right after runApp() (see main.dart). Safe to call more
  /// than once -- subsequent calls are a no-op.
  Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    if (_initialized) return;
    _initialized = true;
    _navigatorKey = navigatorKey;

    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (_) => _openNotificationsScreen(),
    );

    // Foreground: show a local notification manually (FCM stays silent here).
    FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      if (notification == null) return;
      _localNotifications.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannel.id,
            _androidChannel.name,
            channelDescription: _androidChannel.description,
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    });

    // App was backgrounded, user tapped the system notification to reopen it.
    FirebaseMessaging.onMessageOpenedApp.listen((_) => _openNotificationsScreen());

    // App was fully terminated, user tapped the system notification to launch it.
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      // Defer until the first frame/navigator is ready.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openNotificationsScreen());
    }

    // Keep the backend's copy of the token fresh.
    _messaging.onTokenRefresh.listen((_) => syncTokenWithBackend());

    await syncTokenWithBackend();
  }

  void _openNotificationsScreen() {
    _navigatorKey?.currentState?.pushNamed('/notifications');
  }

  /// Sends the device's current FCM token to the backend
  /// (POST /auth/fcm-token). No-ops silently if nobody is logged in yet
  /// or the backend can't be reached -- this is best-effort background
  /// housekeeping, not something that should interrupt the user.
  ///
  /// Call this again after login/signup succeeds, since it does nothing
  /// while FirebaseAuth.instance.currentUser is null.
  Future<void> syncTokenWithBackend() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final token = await _messaging.getToken();
      if (token == null) return;

      final idToken = await user.getIdToken();
      await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/auth/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({'fcm_token': token}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Failed to sync FCM token with backend: $e');
    }
  }
}