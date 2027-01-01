import 'package:flutter/foundation.dart';

import 'window_chrome.dart';

/// Deterministic in-memory [WindowChrome] fake for unit, widget, and gallery
/// tests without touching native OS windows.
class FakeWindowChrome implements WindowChrome {
  /// Ordered log of method invocations recorded by this fake.
  final List<String> calls = [];

  /// Optional callback invoked when [close] is called.
  final Future<void> Function()? onClose;

  final ValueNotifier<bool> _isMaximized;
  final ValueNotifier<bool> _isFullScreen;
  final ValueNotifier<bool> _isFocused;
  bool _disposed = false;

  /// Creates a [FakeWindowChrome].
  FakeWindowChrome({
    bool initialMaximized = false,
    bool initialFullScreen = false,
    bool initialFocused = true,
    this.onClose,
  })  : _isMaximized = ValueNotifier<bool>(initialMaximized),
        _isFullScreen = ValueNotifier<bool>(initialFullScreen),
        _isFocused = ValueNotifier<bool>(initialFocused);

  @override
  ValueListenable<bool> get isMaximized => _isMaximized;

  @override
  ValueListenable<bool> get isFullScreen => _isFullScreen;

  @override
  ValueListenable<bool> get isFocused => _isFocused;

  /// Test helper to update maximized state directly.
  void setMaximized(bool value) {
    if (_disposed) return;
    _isMaximized.value = value;
  }

  /// Test helper to update fullscreen state directly.
  void setFullScreen(bool value) {
    if (_disposed) return;
    _isFullScreen.value = value;
  }

  /// Test helper to update window focus state directly.
  void setFocused(bool value) {
    if (_disposed) return;
    _isFocused.value = value;
  }

  @override
  Future<void> minimize() async {
    calls.add('minimize');
  }

  @override
  Future<void> toggleMaximize() async {
    calls.add('toggleMaximize');
    if (!_disposed) {
      _isMaximized.value = !_isMaximized.value;
    }
  }

  @override
  Future<void> close() async {
    calls.add('close');
    if (onClose != null) {
      await onClose!();
    }
  }

  @override
  Future<void> toggleFullScreen() async {
    calls.add('toggleFullScreen');
    if (!_disposed) {
      _isFullScreen.value = !_isFullScreen.value;
    }
  }

  @override
  Future<void> startDragging() async {
    calls.add('startDragging');
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    calls.add('dispose');
    _isMaximized.dispose();
    _isFullScreen.dispose();
    _isFocused.dispose();
  }
}
