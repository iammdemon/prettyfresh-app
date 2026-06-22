import 'package:firebase_messaging/firebase_messaging.dart';
import 'api_service.dart';

class FirebaseNotificationService {
  static final FirebaseNotificationService _instance = FirebaseNotificationService._internal();

  factory FirebaseNotificationService() {
    return _instance;
  }

  FirebaseNotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final ApiService _apiService = ApiService();

  Future<void> initialize(String userEmail) async {
    // Request permission (especially required for iOS)
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Get the token each time the application loads
      String? token = await _firebaseMessaging.getToken();

      if (token != null) {
        // Send token to the backend
        await _saveDeviceToken(userEmail, token);
      }

      // Listen to token changes
      _firebaseMessaging.onTokenRefresh.listen((newToken) {
        _saveDeviceToken(userEmail, newToken);
      });
    }
  }

  Future<void> _saveDeviceToken(String email, String token) async {
    try {
      await _apiService.post('/user/device-token', {
        'email': email,
        'token': token,
      });
    } catch (e) {
      // Silently fail if unable to save
    }
  }
}
