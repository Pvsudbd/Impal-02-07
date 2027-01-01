import 'web_notification_helper_stub.dart'
    if (dart.library.js_interop) 'web_notification_helper_web.dart';

/// Delivery outcome when attempting to display a Web Notification.
enum WebNotificationDeliveryStatus {
  sent,
  blockedInsecureHttp,
  denied,
  unsupported,
}

/// Cross-platform bridge for browser Web Notifications with graceful fallback
/// on non-web targets and non-HTTPS browser contexts.
class WebNotificationHelper {
  WebNotificationHelper._();

  static final WebNotificationHelperImpl _impl = WebNotificationHelperImpl();

  static Future<WebNotificationDeliveryStatus> showNotification({
    required String title,
    required String body,
    bool silent = false,
  }) async {
    final code = await _impl.showNotification(
      title: title,
      body: body,
      silent: silent,
    );
    return WebNotificationDeliveryStatus.values.firstWhere(
      (s) => s.name == code,
      orElse: () => WebNotificationDeliveryStatus.unsupported,
    );
  }
}

