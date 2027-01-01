import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/window_chrome/fake_window_chrome.dart';
import 'package:aestheticy/features/window_chrome/window_chrome.dart';
import 'package:aestheticy/features/window_chrome/window_manager_chrome.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/platform/window_service.dart';

void main() {
  group('FakeWindowChrome', () {
    test('maximize, fullscreen, focus, minimize, drag, and close update state cleanly', () async {
      var closeHandlerCalls = 0;
      final chrome = FakeWindowChrome(
        onClose: () async => closeHandlerCalls++,
      );
      addTearDown(chrome.dispose);

      expect(chrome.isMaximized.value, isFalse);
      expect(chrome.isFullScreen.value, isFalse);
      expect(chrome.isFocused.value, isTrue);

      await chrome.toggleMaximize();
      expect(chrome.isMaximized.value, isTrue);
      await chrome.toggleMaximize();
      expect(chrome.isMaximized.value, isFalse);

      await chrome.toggleFullScreen();
      expect(chrome.isFullScreen.value, isTrue);
      await chrome.toggleFullScreen();
      expect(chrome.isFullScreen.value, isFalse);

      var focusNotifications = 0;
      chrome.isFocused.addListener(() => focusNotifications++);
      chrome.setFocused(false);
      expect(chrome.isFocused.value, isFalse);
      expect(focusNotifications, 1);

      await chrome.minimize();
      await chrome.startDragging();
      await chrome.close();

      expect(closeHandlerCalls, 1);
      expect(
        chrome.calls,
        [
          'toggleMaximize',
          'toggleMaximize',
          'toggleFullScreen',
          'toggleFullScreen',
          'minimize',
          'startDragging',
          'close',
        ],
      );
    });
  });

  group('WindowManagerChrome', () {
    test('delegates maximize, fullscreen, minimize, drag, and close to WindowService/close callback', () async {
      final windowService = FakeWindowService();
      addTearDown(windowService.dispose);

      var closeHookCalls = 0;
      final chrome = WindowManagerChrome(
        windowService: windowService,
        onCloseRequested: () async => closeHookCalls++,
      );
      addTearDown(chrome.dispose);

      await chrome.toggleMaximize();
      expect(chrome.isMaximized.value, isTrue);
      expect(windowService.calls, contains('maximize'));

      await chrome.toggleMaximize();
      expect(chrome.isMaximized.value, isFalse);
      expect(windowService.calls, contains('unmaximize'));

      await chrome.toggleFullScreen();
      expect(chrome.isFullScreen.value, isTrue);
      expect(windowService.calls, contains('setFullScreen(true)'));

      await chrome.minimize();
      expect(windowService.isMinimizedState, isTrue);

      await chrome.startDragging();
      expect(windowService.calls, contains('startDragging'));

      await chrome.close();
      expect(closeHookCalls, 1);
      expect(windowService.isDestroyed, isFalse);

      chrome.setFocused(false);
      expect(chrome.isFocused.value, isFalse);
    });

    test('refreshState hydrates isMaximized and isFullScreen from WindowService', () async {
      final windowService = FakeWindowService(
        initialGeometry: const WindowGeometry(
          position: Offset(20, 40),
          size: Size(1440, 900),
          isMaximized: true,
          isFullScreen: false,
        ),
      );
      addTearDown(windowService.dispose);

      final chrome = WindowManagerChrome(windowService: windowService);
      addTearDown(chrome.dispose);

      await chrome.refreshState();
      expect(chrome.isMaximized.value, isTrue);
      expect(chrome.isFullScreen.value, isFalse);
    });
  });

  group('applyV2WindowChrome', () {
    test('hides native title bar, sets min size, and restores geometry/maximized state', () async {
      final windowService = FakeWindowService();
      addTearDown(windowService.dispose);

      const saved = WindowGeometry(
        position: Offset(80, 60),
        size: Size(1440, 900),
        isMaximized: true,
        isFullScreen: false,
      );

      await applyV2WindowChrome(
        windowService: windowService,
        restoreGeometry: saved,
      );

      expect(windowService.calls, contains('setFrameless(true)'));
      expect(windowService.minimumSize, kV2DefaultWindowMinSize);
      expect(windowService.minimumSize, const Size(1000.0, 600.0));
      expect(windowService.currentGeometry.position, const Offset(80, 60));
      expect(windowService.currentGeometry.size, const Size(1440, 900));
      expect(windowService.calls, contains('maximize'));
    });
  });
}
