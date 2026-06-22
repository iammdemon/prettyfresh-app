import 'dart:async';
import 'dart:convert';
import 'api_service.dart';
import '../widgets/notification_toast.dart';
import '../main.dart'; // to import rootNavigatorKey

class OrderNotificationService {
  static final OrderNotificationService _instance = OrderNotificationService._internal();

  factory OrderNotificationService() {
    return _instance;
  }

  OrderNotificationService._internal();

  final ApiService _apiService = ApiService();
  Timer? _pollingTimer;
  final Map<String, String> _lastKnownStatuses = {};
  bool _isFirstFetch = true;
  String? _currentUserEmail;

  // Broadcast stream to notify listeners when an order status is updated.
  final StreamController<Map<String, String>> _onOrderUpdatedController =
      StreamController<Map<String, String>>.broadcast();
  Stream<Map<String, String>> get onOrderUpdated => _onOrderUpdatedController.stream;

  void startPolling(String email) {
    if (_pollingTimer != null && _currentUserEmail == email) {
      return;
    }
    
    // Stop any existing polling timer
    stopPolling();

    _currentUserEmail = email;
    _isFirstFetch = true;
    _lastKnownStatuses.clear();

    // Fetch immediately on start
    _checkOrderUpdates(email);

    // Set up periodic timer for every 10 seconds
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _checkOrderUpdates(email);
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _lastKnownStatuses.clear();
    _isFirstFetch = true;
    _currentUserEmail = null;
  }

  Future<void> _checkOrderUpdates(String email) async {
    try {
      final response = await _apiService.get('/orders?email=${Uri.encodeComponent(email)}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> orders = data['orders'] ?? [];

        for (final order in orders) {
          final String? orderId = order['orderId']?.toString();
          final String? status = order['status']?.toString();

          if (orderId == null || status == null) continue;

          if (_isFirstFetch) {
            // First fetch: cache the statuses silently so we don't spam notifications for old status updates
            _lastKnownStatuses[orderId] = status;
          } else {
            final oldStatus = _lastKnownStatuses[orderId];
            if (oldStatus != null && oldStatus != status) {
              // Status changed! Trigger notification toast.
              _showNotification(orderId, status);
              // Notify listeners of the update
              _onOrderUpdatedController.add({'orderId': orderId, 'status': status});
            }
            // Update the cache
            _lastKnownStatuses[orderId] = status;
          }
        }
        
        if (_isFirstFetch) {
          _isFirstFetch = false;
        }
      }
    } catch (e) {
      // Fail silently in background
    }
  }

  void _showNotification(String orderId, String status) {
    final overlayState = rootNavigatorKey.currentState?.overlay;
    if (overlayState == null) return;

    // Show the custom top-slide NotificationToast
    NotificationToast.show(overlayState, orderId: orderId, status: status);
  }
}

