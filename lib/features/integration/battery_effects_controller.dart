import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../diagnostics/app_logger.dart';
import '../../platform/power_status_service.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/settings/settings_store.dart';

/// Timer factory signature used by [BatteryEffectsController] (injectable for tests).
typedef BatteryPollTimerFactory = Timer Function(
  Duration duration,
  void Function(Timer timer) callback,
);

/// Coordinates battery-aware runtime visual quality reduction without ever
/// overwriting or persisting the user's chosen `AppSettings.glassQuality`.
///
/// Polls [PowerStatusService] every [pollInterval] (default 30 s) ONLY while
/// `AppSettings.reduceEffectsOnBattery` is `true` and the window is visible.
class BatteryEffectsController {
  /// Default battery polling interval while active and visible.
  static const Duration defaultPollInterval = Duration(seconds: 30);

  final PowerStatusService powerStatusService;
  final SettingsStore settingsStore;
  final GlassController glassController;
  final Duration pollInterval;
  final BatteryPollTimerFactory _timerFactory;
  final AppLogger _logger;

  Timer? _pollTimer;
  bool _isWindowVisible;
  bool _lastSettingEnabled;
  bool _isOnBattery = false;
  bool _loggedErrorOnce = false;
  bool _isQuerying = false;
  bool _disposed = false;
  Future<void>? _inFlightRefresh;
  int _epoch = 0;

  /// Creates a [BatteryEffectsController].
  BatteryEffectsController({
    required this.powerStatusService,
    required this.settingsStore,
    required this.glassController,
    this._isWindowVisible = true,
    this.pollInterval = defaultPollInterval,
    BatteryPollTimerFactory? timerFactory,
    AppLogger? logger,
  })  : _lastSettingEnabled = settingsStore.settings.reduceEffectsOnBattery,
        _timerFactory = timerFactory ?? Timer.periodic,
        _logger = logger ?? AppLogger.instance {
    settingsStore.addListener(_onSettingsChanged);
    _syncLifecycle(triggerCheckIfActive: true);
  }

  /// Whether the controller currently detects battery power.
  bool get isOnBattery => _isOnBattery;

  /// Whether periodic battery polling is currently active.
  @visibleForTesting
  bool get isPollingActive => _pollTimer != null;

  /// Future for any active refresh in progress (for deterministic tests).
  @visibleForTesting
  Future<void>? get pendingRefresh => _inFlightRefresh;

  /// Updates whether the main/mini window is visible to the user.
  void setWindowVisible(bool visible) {
    if (_disposed || _isWindowVisible == visible) return;
    _isWindowVisible = visible;
    _syncLifecycle(triggerCheckIfActive: visible);
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final enabled = settingsStore.settings.reduceEffectsOnBattery;
    if (enabled == _lastSettingEnabled) return;
    _lastSettingEnabled = enabled;
    _syncLifecycle(triggerCheckIfActive: enabled);
  }

  void _syncLifecycle({required bool triggerCheckIfActive}) {
    final enabled = settingsStore.settings.reduceEffectsOnBattery;
    final shouldPoll = !_disposed && enabled && _isWindowVisible;

    if (!enabled) {
      _epoch++;
      _stopTimer();
      _isOnBattery = false;
      glassController.reduceEffectsForBattery = false;
      return;
    }

    if (!shouldPoll) {
      _epoch++;
      _stopTimer();
      return;
    }

    _startTimerIfNeeded();
    if (triggerCheckIfActive) {
      unawaited(refreshNow());
    }
  }

  void _startTimerIfNeeded() {
    if (_pollTimer != null || _disposed) return;
    _pollTimer = _timerFactory(pollInterval, _onPollTick);
  }

  void _stopTimer() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _onPollTick([Timer? _]) {
    if (_disposed) return;
    if (!settingsStore.settings.reduceEffectsOnBattery || !_isWindowVisible) {
      _stopTimer();
      return;
    }
    unawaited(refreshNow());
  }

  /// Queries [powerStatusService] once and updates [glassController] runtime
  /// battery reduction state without modifying [SettingsStore].
  Future<void> refreshNow() {
    if (_disposed || !settingsStore.settings.reduceEffectsOnBattery) {
      return Future<void>.value();
    }
    final existing = _inFlightRefresh;
    if (existing != null && _isQuerying) {
      return existing;
    }

    final future = _performRefresh();
    _inFlightRefresh = future;
    return future;
  }

  Future<void> _performRefresh() async {
    final callEpoch = _epoch;
    _isQuerying = true;
    PowerSourceStatus status = PowerSourceStatus.pluggedIn;
    try {
      status = await powerStatusService.getPowerStatus();
    } catch (e, st) {
      if (!_loggedErrorOnce) {
        _loggedErrorOnce = true;
        _logger.warn(
          'PowerStatus',
          'Power status query failed (${e.runtimeType}); treating as plugged in',
          e,
          st,
        );
      }
      status = PowerSourceStatus.pluggedIn;
    } finally {
      _isQuerying = false;
    }

    if (_disposed ||
        callEpoch != _epoch ||
        !settingsStore.settings.reduceEffectsOnBattery) {
      return;
    }

    _isOnBattery = status == PowerSourceStatus.onBattery;
    glassController.reduceEffectsForBattery = _isOnBattery;
  }

  /// Cancels any active polling timer and detaches listeners.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _epoch++;
    _stopTimer();
    settingsStore.removeListener(_onSettingsChanged);
  }
}
