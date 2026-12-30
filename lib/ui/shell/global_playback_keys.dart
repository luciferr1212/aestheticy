import 'dart:async';

import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart';

import '../../audio/audio_engine.dart';
import '../../audio/playback_controller.dart';
import '../common/shortcut_sensitive_control.dart';
import '../now_playing/seek_bar_helper.dart';
import '../settings/app_shortcuts.dart';
import '../settings/settings_store.dart';
import 'volume_hud.dart';

/// Shared keyboard shortcut & playback-key handler for [AppShell] and [MiniPlayerView].
///
/// Centralizes media keys, Space/arrow chords, Ctrl+Up/Down global volume,
/// plain Up/Down volume in Full Screen & Mini Player, throttled repeat rates
/// (60 ms volume, 120 ms seek), editable-text guards, and cheat-sheet triggers.
class GlobalPlaybackKeysHandler {
  /// Active playback controller.
  final PlaybackController controller;

  /// Underlying audio engine.
  final AudioEngine engine;

  /// Persistent settings store.
  final SettingsStore settingsStore;

  /// Resolves the shared transient volume HUD controller, if mounted.
  final VolumeHudController? Function() volumeHudProvider;

  /// Returns `true` when Full Screen or Mini Player is active.
  final bool Function() isInFullScreenOrMini;

  /// Handles `Esc` when applicable; returns `true` if handled.
  final bool Function()? onEscape;

  /// Handles native full screen toggle (`F11`).
  final VoidCallback? onToggleFullScreen;

  /// Handles entering mini player (`Ctrl + M`).
  final VoidCallback? onEnterMiniPlayer;

  /// Opens the keyboard shortcuts cheat sheet (`?` / `Ctrl + /`).
  final VoidCallback? onShowShortcutsCheatSheet;

  /// Returns `true` if a modal dialog or bottom sheet is currently open above
  /// the host route.
  final bool Function()? isModalOpen;

  /// Returns `true` if the cheat sheet dialog is currently open.
  final bool Function()? isShortcutsCheatSheetOpen;

  bool _isSpaceDown = false;
  bool _spaceChordUsed = false;
  /// Handles navigation back (`Alt + Left`).
  final VoidCallback? onNavigateBack;

  /// Handles navigation forward (`Alt + Right`).
  final VoidCallback? onNavigateForward;

  /// Handles toggling the docked Queue side panel (`Ctrl + Shift + Q`).
  final VoidCallback? onToggleQueuePanel;

  /// Handles toggling the docked Lyrics side panel (`Ctrl + Shift + L`).
  final VoidCallback? onToggleLyricsPanel;

  /// Handles toggling the quick search overlay (`Ctrl + K`).
  final VoidCallback? onToggleQuickSearch;

  int _arrowHeldDirection = 0;
  bool _volumeHeldActive = false;
  double? _fallbackMutedRestoreVolume;
  Timer? _seekCooldownTimer;
  Timer? _volumeCooldownTimer;

  /// Creates a [GlobalPlaybackKeysHandler].
  GlobalPlaybackKeysHandler({
    required this.controller,
    required this.engine,
    required this.settingsStore,
    required this.volumeHudProvider,
    required this.isInFullScreenOrMini,
    this.onEscape,
    this.onToggleFullScreen,
    this.onEnterMiniPlayer,
    this.onShowShortcutsCheatSheet,
    this.isModalOpen,
    this.isShortcutsCheatSheetOpen,
    this.onNavigateBack,
    this.onNavigateForward,
    this.onToggleQueuePanel,
    this.onToggleLyricsPanel,
    this.onToggleQuickSearch,
  });

  /// Clears held key state and cancels active repeat timers.
  void reset() {
    _resetSpaceState();
    _arrowHeldDirection = 0;
    _volumeHeldActive = false;
    _seekCooldownTimer?.cancel();
    _seekCooldownTimer = null;
    _volumeCooldownTimer?.cancel();
    _volumeCooldownTimer = null;
  }

  /// Releases all timers when the owning widget disposes.
  void dispose() {
    reset();
  }

  void _resetSpaceState() {
    _isSpaceDown = false;
    _spaceChordUsed = false;
  }

  bool _isEditableTextFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _isPopupOrDialogFocused() {
    if (isModalOpen?.call() == true) return true;
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    final route = ModalRoute.of(focusContext);
    return route is PopupRoute ||
        focusContext.findAncestorWidgetOfExactType<Dialog>() != null;
  }

  bool _isSpaceConsumingButtonFocused(BuildContext focusContext) {
    final widget = focusContext.widget;
    if (widget is ButtonStyleButton ||
        widget is IconButton ||
        widget is ShortcutSensitiveControl ||
        focusContext.findAncestorWidgetOfExactType<ButtonStyleButton>() !=
            null ||
        focusContext.findAncestorWidgetOfExactType<IconButton>() != null) {
      return true;
    }
    var found = false;
    focusContext.visitAncestorElements((element) {
      if (element.widget is ShortcutSensitiveControl) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  static const Set<String> _blockedInEditableTextEvenWithModifiers = {
    'panel.queue',
    'panel.lyrics',
    'playback.stopAfterCurrent',
    'help.shortcuts',
    'help.shortcutsAlt',
    'navigation.back',
    'navigation.forward',
    'volume.overlayUp',
    'volume.overlayDown',
  };

  static const Set<String> _popupTolerantActions = {
    'volume.up',
    'volume.down',
    'volume.mute',
    'playback.next',
    'playback.prev',
  };

  /// Enforces focus & widget-guard rules uniformly for both default and
  /// user-customized bindings:
  /// - In an `EditableText`, single-key and Shift-only non-function shortcuts
  ///   NEVER fire, and panel/help/nav shortcuts stay blocked; `Ctrl` combos
  ///   (and `F11`) keep today's global behavior.
  /// - Bare `Space`/`Enter` never triggers global actions while a Glass or
  ///   Material button holds focus.
  /// - Unmodified arrow keys yield to focused `Slider` controls.
  /// - Popups/dialogs block non-transport/overlay actions as today.
  bool _canTriggerAction(String actionId, ShortcutBinding binding) {
    final focusContext = FocusManager.instance.primaryFocus?.context;

    if (_isEditableTextFocused()) {
      if (binding.isSingleKeyOrShiftOnly) return false;
      if (_blockedInEditableTextEvenWithModifiers.contains(actionId)) {
        return false;
      }
      return true;
    }

    if (focusContext != null) {
      if ((binding.isBareSpace || binding.isBareEnter) &&
          _isSpaceConsumingButtonFocused(focusContext)) {
        return false;
      }
      if (binding.isArrowKey &&
          !binding.control &&
          !binding.alt &&
          focusContext.findAncestorWidgetOfExactType<Slider>() != null) {
        return false;
      }
    }

    if (_isPopupOrDialogFocused() && !_popupTolerantActions.contains(actionId)) {
      return false;
    }

    return true;
  }

  void _toggleMute() {
    final hud = volumeHudProvider();
    if (hud != null) {
      toggleVolumeMute(
        engine: engine,
        currentVolume: settingsStore.settings.volume,
        settingsStore: settingsStore,
        hudController: hud,
      );
      return;
    }
    final current = settingsStore.settings.volume.clamp(0.0, 1.0);
    final double target;
    if (current > 0.0) {
      _fallbackMutedRestoreVolume = current;
      target = 0.0;
    } else {
      final backup = _fallbackMutedRestoreVolume;
      target = (backup != null && backup > 0.0) ? backup : 0.5;
      _fallbackMutedRestoreVolume = null;
    }
    engine.setVolume(target);
    settingsStore.update((s) => s.copyWith(volume: target));
  }

  void _performSeek(Duration delta) {
    final currentPos = controller.currentPosition;
    final totalDuration = controller.currentDuration;
    final target = clampSeekTarget(
      currentPos + delta,
      totalDuration,
      endGuard: delta > Duration.zero ? kSeekEndGuard : null,
    );
    controller.seek(target);
  }

  void _armSeekCooldown() {
    _seekCooldownTimer?.cancel();
    _seekCooldownTimer = Timer(const Duration(milliseconds: 120), () {
      _seekCooldownTimer = null;
    });
  }

  void _armVolumeCooldown() {
    _volumeCooldownTimer?.cancel();
    _volumeCooldownTimer = Timer(const Duration(milliseconds: 60), () {
      _volumeCooldownTimer = null;
    });
  }

  void _stepVolume(double delta) {
    adjustVolumeByStep(
      engine: engine,
      currentVolume: settingsStore.settings.volume,
      delta: delta,
      settingsStore: settingsStore,
      hudController: volumeHudProvider(),
    );
  }

  /// Processes a desktop [KeyEvent] across all playback & overlay shortcuts.
  KeyEventResult handleKeyEvent(FocusNode node, KeyEvent event) {
    final registry = settingsStore.shortcutRegistry;

    bool matchesAllowed(String actionId) {
      final binding = registry.bindingFor(actionId);
      if (binding == null) return false;
      if (!registry.matches(event, actionId)) return false;
      return _canTriggerAction(actionId, binding);
    }

    // 0. Alt + Left / Alt + Right history navigation (customizable)
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      if (matchesAllowed('navigation.back')) {
        if (onNavigateBack != null) {
          onNavigateBack!.call();
          return KeyEventResult.handled;
        }
      } else if (matchesAllowed('navigation.forward')) {
        if (onNavigateForward != null) {
          onNavigateForward!.call();
          return KeyEventResult.handled;
        }
      }
    }

    // 1. Esc (Back / Exit overlay or mini mode — fixed)
    if (event is KeyDownEvent && matchesShortcut(event, AppShortcutId.back)) {
      if (!_isPopupOrDialogFocused() &&
          isShortcutsCheatSheetOpen?.call() != true &&
          onEscape?.call() == true) {
        return KeyEventResult.handled;
      }
    }

    // 2. Window mode & quick search shortcuts (F11 / Ctrl+M / Ctrl+K)
    if (event is KeyDownEvent && matchesAllowed('view.fullScreen')) {
      if (onToggleFullScreen != null) {
        onToggleFullScreen!();
        return KeyEventResult.handled;
      }
    }

    if (event is KeyDownEvent && matchesAllowed('view.miniPlayer')) {
      if (onEnterMiniPlayer != null) {
        onEnterMiniPlayer!();
        return KeyEventResult.handled;
      }
    }

    if (event is KeyDownEvent &&
        onToggleQuickSearch != null &&
        matchesAllowed('search.quick')) {
      onToggleQuickSearch!();
      return KeyEventResult.handled;
    }

    // 2b. Docked side panel & stop-after-current toggles
    if (event is KeyDownEvent) {
      if (matchesAllowed('panel.queue')) {
        if (onToggleQueuePanel != null) {
          onToggleQueuePanel!();
          return KeyEventResult.handled;
        }
      }
      if (matchesAllowed('panel.lyrics')) {
        if (onToggleLyricsPanel != null) {
          onToggleLyricsPanel!();
          return KeyEventResult.handled;
        }
      }
      if (matchesAllowed('playback.stopAfterCurrent')) {
        unawaited(controller.toggleStopAfterCurrent());
        return KeyEventResult.handled;
      }
    }

    // 3. Shortcuts cheat sheet (? or Ctrl + /), ignored in text fields & dialogs
    if (event is KeyDownEvent &&
        isShortcutsCheatSheetOpen?.call() != true &&
        (matchesAllowed('help.shortcuts') ||
            matchesAllowed('help.shortcutsAlt'))) {
      if (onShowShortcutsCheatSheet != null) {
        onShowShortcutsCheatSheet!();
        return KeyEventResult.handled;
      }
    }

    // 4. Global volume & mute controls (60ms repeat throttle for step)
    if (event is KeyDownEvent && matchesAllowed('volume.mute')) {
      _toggleMute();
      return KeyEventResult.handled;
    }

    final isCtrlVolUp = matchesAllowed('volume.up');
    final isCtrlVolDown = matchesAllowed('volume.down');
    if (isCtrlVolUp || isCtrlVolDown) {
      final delta = isCtrlVolUp ? 0.05 : -0.05;
      if (event is KeyDownEvent) {
        _volumeHeldActive = true;
        _stepVolume(delta);
        _armVolumeCooldown();
        return KeyEventResult.handled;
      }
      if (event is KeyRepeatEvent) {
        if (_volumeCooldownTimer == null) {
          _stepVolume(delta);
          _armVolumeCooldown();
        }
        return KeyEventResult.handled;
      }
    }

    // 5. Overlay volume control ONLY in Full Screen & Mini Player
    if (isInFullScreenOrMini()) {
      final isPlainUp = matchesAllowed('volume.overlayUp');
      final isPlainDown = matchesAllowed('volume.overlayDown');
      if (isPlainUp || isPlainDown) {
        final delta = isPlainUp ? 0.05 : -0.05;
        if (event is KeyDownEvent) {
          _volumeHeldActive = true;
          _stepVolume(delta);
          _armVolumeCooldown();
          return KeyEventResult.handled;
        }
        if (event is KeyRepeatEvent) {
          if (_volumeCooldownTimer == null) {
            _stepVolume(delta);
            _armVolumeCooldown();
          }
          return KeyEventResult.handled;
        }
      }
    }

    if (event is KeyUpEvent && _volumeHeldActive) {
      final matchesVolTrigger =
          (registry.bindingFor('volume.up')?.matchesTriggerKey(event) ?? false) ||
          (registry.bindingFor('volume.down')?.matchesTriggerKey(event) ?? false) ||
          (registry.bindingFor('volume.overlayUp')?.matchesTriggerKey(event) ?? false) ||
          (registry.bindingFor('volume.overlayDown')?.matchesTriggerKey(event) ?? false);
      if (matchesVolTrigger) {
        _volumeHeldActive = false;
        _volumeCooldownTimer?.cancel();
        _volumeCooldownTimer = null;
      }
    }

    // 6. Media keys (non-customizable) & Next / Previous track
    if (event is KeyDownEvent) {
      if (matchesShortcut(event, AppShortcutId.mediaPlayPause)) {
        controller.togglePlayPause();
        return KeyEventResult.handled;
      }
      if (matchesAllowed('playback.next') ||
          matchesShortcut(event, AppShortcutId.mediaNext)) {
        controller.skipNext();
        return KeyEventResult.handled;
      }
      if (matchesAllowed('playback.prev') ||
          matchesShortcut(event, AppShortcutId.mediaPrevious)) {
        controller.skipPrevious();
        return KeyEventResult.handled;
      }
    }

    // 7. Play/Pause toggle
    final playPauseBinding = registry.bindingFor('playback.togglePause');
    if (registry.isSpacePlayPauseActive && playPauseBinding != null) {
      if (isSpaceKey(event)) {
        if (!_canTriggerAction('playback.togglePause', playPauseBinding)) {
          _resetSpaceState();
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) {
          _isSpaceDown = true;
          _spaceChordUsed = false;
          return KeyEventResult.handled;
        } else if (event is KeyRepeatEvent) {
          return KeyEventResult.handled;
        } else if (event is KeyUpEvent) {
          final wasDown = _isSpaceDown;
          final chordUsed = _spaceChordUsed;
          _resetSpaceState();
          if (wasDown && !chordUsed) {
            controller.togglePlayPause();
          }
          return KeyEventResult.handled;
        }
      }
    } else if (event is KeyDownEvent && matchesAllowed('playback.togglePause')) {
      controller.togglePlayPause();
      return KeyEventResult.handled;
    }

    // 8. Space + Left/Right chord skip, or 120ms-throttled seek
    if (_isSpaceDown && (isArrowLeftKey(event) || isArrowRightKey(event))) {
      final isRight = isArrowRightKey(event);
      if (event is KeyDownEvent) {
        if (isRight) {
          controller.skipNext();
        } else {
          controller.skipPrevious();
        }
        _spaceChordUsed = true;
        return KeyEventResult.handled;
      } else if (event is KeyRepeatEvent || event is KeyUpEvent) {
        return KeyEventResult.handled;
      }
    }

    final isSeekForward = matchesAllowed('playback.seekForward');
    final isSeekBackward = matchesAllowed('playback.seekBackward');
    if (isSeekForward || isSeekBackward) {
      final direction = isSeekForward ? 1 : -1;
      final stepSeconds = settingsStore.settings.seekStepSeconds;
      final delta = Duration(seconds: direction * stepSeconds);

      if (event is KeyDownEvent) {
        _arrowHeldDirection = direction;
        _performSeek(delta);
        _armSeekCooldown();
        return KeyEventResult.handled;
      } else if (event is KeyRepeatEvent) {
        if (_seekCooldownTimer == null) {
          _performSeek(delta);
          _armSeekCooldown();
        }
        return KeyEventResult.handled;
      }
    }

    if (event is KeyUpEvent && _arrowHeldDirection != 0) {
      final matchesSeekTrigger =
          (registry.bindingFor('playback.seekForward')?.matchesTriggerKey(event) ?? false) ||
          (registry.bindingFor('playback.seekBackward')?.matchesTriggerKey(event) ?? false);
      if (matchesSeekTrigger) {
        _arrowHeldDirection = 0;
        _seekCooldownTimer?.cancel();
        _seekCooldownTimer = null;
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }
}
