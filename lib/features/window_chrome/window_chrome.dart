import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';

import '../../platform/window_service.dart';

/// Default minimum desktop window dimensions for UI v2 (`layout.windowMinWidth`
/// × `layout.windowMinHeight` from `aestheticy-tokens.json`).
const Size kV2DefaultWindowMinSize = Size(1100.0, 700.0);

/// UI-agnostic abstraction over desktop window chrome operations and state.
///
/// Decouples custom title-bar widgets (`lib/ui_v2/shell/title_bar/`) from
/// platform-specific window services so widgets can be tested deterministically
/// with [FakeWindowChrome] and wired cleanly at the entry-point switch (P13).
abstract interface class WindowChrome {
  /// Whether the window is currently maximized.
  ValueListenable<bool> get isMaximized;

  /// Whether the window is currently in fullscreen mode (hides the title bar).
  ValueListenable<bool> get isFullScreen;

  /// Whether the window currently holds OS foreground focus.
  ValueListenable<bool> get isFocused;

  /// Minimizes the window to the taskbar.
  Future<void> minimize();

  /// Maximizes the window if restored, or restores it if maximized.
  Future<void> toggleMaximize();

  /// Requests closing the window, respecting existing close-to-tray behaviour.
  Future<void> close();

  /// Toggles fullscreen mode on/off.
  Future<void> toggleFullScreen();

  /// Begins an interactive OS window drag from the custom title bar.
  Future<void> startDragging();

  /// Releases listeners and resources owned by this chrome controller.
  Future<void> dispose();
}

/// Applies the UI v2 custom window chrome configuration: hides the native
/// title bar, sets the minimum window size, and restores saved window state.
///
/// **IMPORTANT:** Must NOT be called anywhere in the app until the P13
/// entry-point switch (enforced by static guard tests).
Future<void> applyV2WindowChrome({
  required WindowService windowService,
  Size minSize = kV2DefaultWindowMinSize,
  WindowGeometry? restoreGeometry,
}) async {
  await windowService.setFrameless(true);
  await windowService.setMinimumSize(minSize);
  if (restoreGeometry != null) {
    await windowService.applyGeometry(
      restoreGeometry.position,
      restoreGeometry.size,
    );
    if (restoreGeometry.isFullScreen) {
      await windowService.setFullScreen(true);
    } else if (restoreGeometry.isMaximized) {
      await windowService.maximize();
    }
  }
}
