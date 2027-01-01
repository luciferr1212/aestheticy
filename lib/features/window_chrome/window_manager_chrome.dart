import 'package:flutter/foundation.dart';

import '../../diagnostics/app_logger.dart';
import '../../platform/window_service.dart';
import '../integration/tray_window_controller.dart';
import 'window_chrome.dart';

/// Production [WindowChrome] implementation backed by the existing
/// [WindowService] (`WindowsWindowService` / `NoopWindowService`) and
/// [TrayWindowController] close-to-tray coordinator.
///
/// Reuses the existing platform window integration without importing
/// `package:window_manager` directly outside `lib/platform/windows/`.
class WindowManagerChrome implements WindowChrome {
  /// Underlying platform window service.
  final WindowService windowService;

  /// Optional tray/close coordinator owning close-to-tray behaviour.
  final TrayWindowController? trayWindowController;

  /// Optional fallback close callback when [trayWindowController] is absent.
  final Future<void> Function()? onCloseRequested;

  final AppLogger _logger;

  final ValueNotifier<bool> _isMaximized;
  final ValueNotifier<bool> _isFullScreen;
  final ValueNotifier<bool> _isFocused;
  bool _disposed = false;

  /// Creates a [WindowManagerChrome].
  ///
  /// When [trayWindowController] is provided, [close] delegates to
  /// `trayWindowController.handleCloseRequested()` so close-to-tray and quit
  /// behaviour remain identical to the legacy native title bar.
  WindowManagerChrome({
    required this.windowService,
    this.trayWindowController,
    this.onCloseRequested,
    bool initialMaximized = false,
    bool initialFullScreen = false,
    bool initialFocused = true,
    AppLogger? logger,
  })  : _logger = logger ?? AppLogger.instance,
        _isMaximized = ValueNotifier<bool>(initialMaximized),
        _isFullScreen = ValueNotifier<bool>(initialFullScreen),
        _isFocused = ValueNotifier<bool>(initialFocused);

  @override
  ValueListenable<bool> get isMaximized => _isMaximized;

  @override
  ValueListenable<bool> get isFullScreen => _isFullScreen;

  @override
  ValueListenable<bool> get isFocused => _isFocused;

  /// Synchronizes [isMaximized] and [isFullScreen] from [WindowService].
  Future<void> refreshState() async {
    if (_disposed) return;
    try {
      final geo = await windowService.getGeometry();
      if (_disposed) return;
      _isMaximized.value = geo.isMaximized;
      _isFullScreen.value = geo.isFullScreen;
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed refreshing window geometry: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  /// Updates the window foreground focus flag (e.g. from OS focus events).
  void setFocused(bool focused) {
    if (_disposed) return;
    _isFocused.value = focused;
  }

  @override
  Future<void> minimize() async {
    if (_disposed) return;
    try {
      await windowService.minimize();
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed minimizing window: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  @override
  Future<void> toggleMaximize() async {
    if (_disposed) return;
    final nextMaximized = !_isMaximized.value;
    try {
      if (nextMaximized) {
        await windowService.maximize();
      } else {
        await windowService.unmaximize();
      }
      if (!_disposed) {
        _isMaximized.value = nextMaximized;
      }
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed toggling maximize($nextMaximized): ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  @override
  Future<void> close() async {
    if (_disposed) return;
    try {
      final tray = trayWindowController;
      if (tray != null) {
        await tray.handleCloseRequested();
        return;
      }
      final closeCallback = onCloseRequested;
      if (closeCallback != null) {
        await closeCallback();
        return;
      }
      await windowService.destroy();
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed closing window: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  @override
  Future<void> toggleFullScreen() async {
    if (_disposed) return;
    final nextFullScreen = !_isFullScreen.value;
    try {
      await windowService.setFullScreen(nextFullScreen);
      if (!_disposed) {
        _isFullScreen.value = nextFullScreen;
      }
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed toggling fullScreen($nextFullScreen): ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  @override
  Future<void> startDragging() async {
    if (_disposed) return;
    try {
      await windowService.startDragging();
    } catch (e, st) {
      _logger.warning(
        'WindowChrome',
        'Failed starting window drag: ${e.runtimeType}',
        e,
        st,
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _isMaximized.dispose();
    _isFullScreen.dispose();
    _isFocused.dispose();
  }
}
