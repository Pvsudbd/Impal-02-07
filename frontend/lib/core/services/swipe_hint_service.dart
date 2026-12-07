import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks local app opens, foreground usage duration, and swipe discovery
/// to trigger the one-time-per-session [PeekHint] only for users who have
/// not yet discovered the swipe-to-done gesture.
class SwipeHintService with WidgetsBindingObserver {
  SwipeHintService._();

  static final SwipeHintService instance = SwipeHintService._();

  static const String _keyOpenCount = 'swipe_hint_app_open_count';
  static const String _keyUsageSeconds = 'swipe_hint_total_usage_seconds';
  static const String _keyHasUsedSwipe = 'swipe_hint_has_used_swipe';
  static const String _keySessionsShown = 'swipe_hint_sessions_shown';

  static const int minAppOpens = 3;
  static const int minUsageSeconds = 7200; // 2 hours
  static const int maxHintSessions = 3;

  SharedPreferences? _prefs;
  bool _initialized = false;
  bool _observerAttached = false;
  bool _peekShownThisSession = false;

  int _appOpenCount = 0;
  int _totalUsageSeconds = 0;
  bool _hasUsedSwipe = false;
  int _peekSessionsShown = 0;

  DateTime? _sessionResumedAt;
  Timer? _flushTimer;

  bool get isInitialized => _initialized;
  int get appOpenCount => _appOpenCount;
  int get totalUsageSeconds => _totalUsageSeconds;
  bool get hasUsedSwipe => _hasUsedSwipe;
  int get peekSessionsShown => _peekSessionsShown;

  /// Initializes local counters once per app launch and starts foreground
  /// usage tracking.
  Future<void> initialize({SharedPreferences? prefs}) async {
    if (_initialized) return;

    _prefs = prefs ?? await SharedPreferences.getInstance();
    _appOpenCount = (_prefs!.getInt(_keyOpenCount) ?? 0) + 1;
    _totalUsageSeconds = _prefs!.getInt(_keyUsageSeconds) ?? 0;
    _hasUsedSwipe = _prefs!.getBool(_keyHasUsedSwipe) ?? false;
    _peekSessionsShown = _prefs!.getInt(_keySessionsShown) ?? 0;

    await _prefs!.setInt(_keyOpenCount, _appOpenCount);
    _initialized = true;
    _sessionResumedAt = DateTime.now();

    if (!_observerAttached) {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    }

    _flushTimer?.cancel();
    _flushTimer = null;
    if (!_hasUsedSwipe && _peekSessionsShown < maxHintSessions) {
      _flushTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => flushUsageTime(),
      );
    }
  }

  /// Returns true when the first eligible task card should play the peek hint.
  bool shouldShowPeekHint() {
    if (!_initialized || _hasUsedSwipe || _peekShownThisSession) {
      return false;
    }
    if (_peekSessionsShown >= maxHintSessions) {
      return false;
    }
    final liveSeconds = _totalUsageSeconds + _currentActiveSeconds();
    return _appOpenCount >= minAppOpens || liveSeconds >= minUsageSeconds;
  }

  /// Records that the peek hint has been played once during this session.
  Future<void> markPeekHintShownThisSession() async {
    if (_peekShownThisSession) return;
    _peekShownThisSession = true;
    _peekSessionsShown += 1;
    if (_peekSessionsShown >= maxHintSessions) {
      _flushTimer?.cancel();
      _flushTimer = null;
    }
    await _prefs?.setInt(_keySessionsShown, _peekSessionsShown);
  }

  /// Permanently disables future peek hints once the user performs a swipe.
  Future<void> markSwipeUsed() async {
    if (_hasUsedSwipe) return;
    _hasUsedSwipe = true;
    _flushTimer?.cancel();
    _flushTimer = null;
    await _prefs?.setBool(_keyHasUsedSwipe, true);
  }

  /// Persists elapsed foreground seconds since the last checkpoint.
  Future<void> flushUsageTime() async {
    if (_sessionResumedAt == null) return;
    final elapsed = _currentActiveSeconds();
    if (elapsed <= 0) return;
    _totalUsageSeconds += elapsed;
    _sessionResumedAt = DateTime.now();
    await _prefs?.setInt(_keyUsageSeconds, _totalUsageSeconds);
  }

  int _currentActiveSeconds() {
    if (_sessionResumedAt == null) return 0;
    final diff = DateTime.now().difference(_sessionResumedAt!).inSeconds;
    return diff > 0 ? diff : 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sessionResumedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(flushUsageTime());
      _sessionResumedAt = null;
    }
  }

  /// Configures deterministic in-memory state for unit and widget tests.
  @visibleForTesting
  void configureForTest({
    SharedPreferences? prefs,
    int appOpenCount = 0,
    int totalUsageSeconds = 0,
    bool hasUsedSwipe = false,
    int peekSessionsShown = 0,
    bool peekShownThisSession = false,
  }) {
    _flushTimer?.cancel();
    _flushTimer = null;
    _prefs = prefs;
    _initialized = true;
    _appOpenCount = appOpenCount;
    _totalUsageSeconds = totalUsageSeconds;
    _hasUsedSwipe = hasUsedSwipe;
    _peekSessionsShown = peekSessionsShown;
    _peekShownThisSession = peekShownThisSession;
    _sessionResumedAt = null;
  }

  /// Resets in-memory state after tests.
  @visibleForTesting
  void resetForTest() {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_observerAttached) {
      WidgetsBinding.instance.removeObserver(this);
      _observerAttached = false;
    }
    _prefs = null;
    _initialized = false;
    _peekShownThisSession = false;
    _appOpenCount = 0;
    _totalUsageSeconds = 0;
    _hasUsedSwipe = false;
    _peekSessionsShown = 0;
    _sessionResumedAt = null;
  }
}
