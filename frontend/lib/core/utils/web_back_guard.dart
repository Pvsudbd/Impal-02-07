import 'package:flutter/widgets.dart';
import 'web_back_guard_stub.dart'
    if (dart.library.js_interop) 'web_back_guard_web.dart';

/// Synchronizes Flutter's imperative [Navigator] stack and [HomePage] tab
/// sub-states with browser history on Flutter Web so pressing the phone/browser
/// Back button pops the active page/modal/tab instead of exiting the website.
class WebBackGuard {
  WebBackGuard._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final WebBackGuardImpl _impl = WebBackGuardImpl();
  static final NavigatorObserver observer = _WebBackNavigatorObserver();

  static void init() => _impl.init(navigatorKey);

  static void syncHomeSubState(bool hasSubState) =>
      _impl.syncHomeSubState(hasSubState);
}

class _WebBackNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    WebBackGuard._impl.onRoutePushed(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    WebBackGuard._impl.onRoutePopped(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    WebBackGuard._impl.onRouteRemoved(route, previousRoute);
  }
}
