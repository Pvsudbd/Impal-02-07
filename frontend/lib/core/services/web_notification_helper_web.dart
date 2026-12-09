import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

/// Web implementation using the browser Notifications API.
class WebNotificationHelperImpl {
  Future<String> showNotification({
    required String title,
    required String body,
    bool silent = false,
  }) async {
    try {
      if (!web.window.isSecureContext) {
        return 'blockedInsecureHttp';
      }
      if (!web.window.has('Notification')) {
        return 'unsupported';
      }

      var permission = web.Notification.permission;
      if (permission == 'default') {
        final requested = await web.Notification.requestPermission().toDart;
        permission = requested.toDart;
      }
      if (permission != 'granted') {
        return 'denied';
      }

      web.Notification(
        title,
        web.NotificationOptions(
          body: body,
          silent: silent,
        ),
      );
      return 'sent';
    } catch (_) {
      return 'unsupported';
    }
  }
}

