import 'dart:js_interop';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class WebBackGuardImpl {
  bool _initialized = false;
  int _pushedEntries = 0;
  bool _hasHomeSubState = false;
  int _ignoringPopStates = 0;
  bool _handlingSystemPop = false;

  void _pushBrowserState() {
    try {
      web.window.history.pushState(
        {'impal_nav': true}.jsify(),
        '',
        web.window.location.href,
      );
    } catch (_) {}
  }

  void _popBrowserState() {
    try {
      _ignoringPopStates++;
      web.window.history.back();
    } catch (_) {
      if (_ignoringPopStates > 0) _ignoringPopStates--;
    }
  }

  void init(GlobalKey<NavigatorState> navigatorKey) {
    if (_initialized) return;
    _initialized = true;

    web.window.addEventListener(
      'popstate',
      ((web.Event event) {
        if (_ignoringPopStates > 0) {
          _ignoringPopStates--;
          event.stopImmediatePropagation();
          return;
        }

        final nav = navigatorKey.currentState;
        if (nav == null) return;

        if (_pushedEntries > 0) {
          event.stopImmediatePropagation();
          _handlingSystemPop = true;
          nav.maybePop().then((didPop) {
            if (!didPop && _pushedEntries > 0) {
              // Route refused to pop (e.g. PopScope(canPop: false)): restore history entry.
              _pushBrowserState();
            }
          }).whenComplete(() {
            _handlingSystemPop = false;
          });
          return;
        }

        if (_hasHomeSubState) {
          event.stopImmediatePropagation();
          // Browser already popped the sub-state history entry; clear flag before maybePop
          // so HomePage's rebuild via syncHomeSubState(false) won't call history.back().
          _hasHomeSubState = false;
          _handlingSystemPop = true;
          nav.maybePop().whenComplete(() {
            _handlingSystemPop = false;
          });
        }
      }).toJS,
      true.toJS,
    );
  }

  void onRoutePushed(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) return;
    _pushedEntries++;
    _pushBrowserState();
  }

  void onRoutePopped(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pushedEntries <= 0) return;
    _pushedEntries--;
    if (!_handlingSystemPop) {
      _popBrowserState();
    }
  }

  void onRouteRemoved(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pushedEntries <= 0) return;
    _pushedEntries--;
    if (!_handlingSystemPop) {
      _popBrowserState();
    }
  }

  void syncHomeSubState(bool hasSubState) {
    if (_hasHomeSubState == hasSubState) return;
    _hasHomeSubState = hasSubState;
    if (hasSubState) {
      _pushBrowserState();
    } else if (!_handlingSystemPop) {
      _popBrowserState();
    }
  }
}
