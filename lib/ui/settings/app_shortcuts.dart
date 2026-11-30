import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Scope in which a shortcut is active.
enum AppShortcutScope {
  /// Active globally across the entire application window.
  global,

  /// Active when Now Playing or Full Screen views are focused.
  nowPlaying,

  /// Active only in Full Screen or Mini Player views.
  fullScreenAndMini,

  /// Active only when the Queue view is focused.
  queue,
}

/// Identifiers for all supported shortcuts in Aestheticy.
enum AppShortcutId {
  /// Toggle play and pause.
  playPause,

  /// Navigate back or dismiss current view.
  back,

  /// Seek backward 5 seconds.
  seekBackward,

  /// Seek forward 5 seconds.
  seekForward,

  /// Open developer Design Gallery.
  gallery,

  /// Open quick search overlay (Ctrl+K).
  quickSearch,

  /// Global media key: toggle play and pause.
  mediaPlayPause,

  /// Global media key: skip to next track.
  mediaNext,

  /// Global media key: skip to previous track.
  mediaPrevious,

  /// Global shortcut: skip to next track (Ctrl + Right).
  nextTrack,

  /// Global shortcut: skip to previous track (Ctrl + Left).
  previousTrack,

  /// Global shortcut: increase volume by 5% (Ctrl + Up).
  volumeUp,

  /// Global shortcut: decrease volume by 5% (Ctrl + Down).
  volumeDown,

  /// Overlay shortcut: increase volume by 5% with Up arrow in Full Screen or Mini Player.
  overlayVolumeUp,

  /// Overlay shortcut: decrease volume by 5% with Down arrow in Full Screen or Mini Player.
  overlayVolumeDown,

  /// Move selected track up in queue (Alt + Up).
  queueMoveUp,

  /// Move selected track down in queue (Alt + Down).
  queueMoveDown,

  /// Global shortcut: open the keyboard shortcuts cheat sheet (? / Shift + /).
  shortcutsHelp,

  /// Global shortcut: open the keyboard shortcuts cheat sheet (Ctrl + /).
  shortcutsHelpCtrl,

  /// Space chord: skip to next track (Space + ->).
  chordNext,

  /// Space chord: skip to previous track (Space + <-).
  chordPrevious,

  /// Global shortcut: enter mini player mode (Ctrl + M).
  miniPlayer,

  /// Global shortcut: toggle native full screen (F11).
  toggleFullScreen,

  /// Global shortcut: toggle the docked Queue side panel (Ctrl + Shift + Q).
  toggleQueuePanel,

  /// Global shortcut: toggle the docked Lyrics side panel (Ctrl + Shift + L).
  toggleLyricsPanel,

  /// Global shortcut: toggle stop after current track (Ctrl + Shift + S).
  stopAfterCurrent,
}

/// Representation of an active keyboard shortcut in Aestheticy.
class AppShortcutItem {
  /// Unique identifier of the shortcut.
  final AppShortcutId id;

  /// Visual representation of the keys (e.g. 'Space', 'Ctrl + Shift + G').
  final String keyCombination;

  /// Localization key for the shortcut's function.
  final String descriptionKey;

  /// Activator used for runtime bindings where applicable.
  final ShortcutActivator activator;

  /// Optional extra activators mapped to the same shortcut item.
  final List<ShortcutActivator> extraActivators;

  /// Scope in which this shortcut is active.
  final AppShortcutScope scope;

  /// Whether holding down the key repeats this shortcut cleanly.
  final bool allowRepeat;

  /// Creates an [AppShortcutItem].
  const AppShortcutItem({
    required this.id,
    required this.keyCombination,
    required this.descriptionKey,
    required this.activator,
    this.extraActivators = const [],
    required this.scope,
    this.allowRepeat = false,
  });
}

/// Canonical, single source of truth for all implemented shortcuts in Aestheticy.
///
/// Every shortcut listed here corresponds to real key event or shortcut handlers
/// in the app. No unimplemented shortcuts are ever listed.
const List<AppShortcutItem> kAppShortcuts = [
  AppShortcutItem(
    id: AppShortcutId.playPause,
    keyCombination: 'Space',
    descriptionKey: 'shortcuts.playPause',
    activator: SingleActivator(LogicalKeyboardKey.space),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.back,
    keyCombination: 'Esc',
    descriptionKey: 'shortcuts.back',
    activator: SingleActivator(LogicalKeyboardKey.escape),
    scope: AppShortcutScope.nowPlaying,
  ),
  AppShortcutItem(
    id: AppShortcutId.seekBackward,
    keyCombination: '←',
    descriptionKey: 'shortcuts.seekBackward',
    activator: SingleActivator(LogicalKeyboardKey.arrowLeft),
    scope: AppShortcutScope.global,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.seekForward,
    keyCombination: '→',
    descriptionKey: 'shortcuts.seekForward',
    activator: SingleActivator(LogicalKeyboardKey.arrowRight),
    scope: AppShortcutScope.global,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.chordNext,
    keyCombination: 'Space + →',
    descriptionKey: 'shortcuts.chordNext',
    activator: SingleActivator(LogicalKeyboardKey.arrowRight),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.chordPrevious,
    keyCombination: 'Space + ←',
    descriptionKey: 'shortcuts.chordPrevious',
    activator: SingleActivator(LogicalKeyboardKey.arrowLeft),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.gallery,
    keyCombination: 'Ctrl + Shift + G',
    descriptionKey: 'shortcuts.gallery',
    activator: SingleActivator(
      LogicalKeyboardKey.keyG,
      control: true,
      shift: true,
    ),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.quickSearch,
    keyCombination: 'Ctrl + K',
    descriptionKey: 'shortcuts.quickSearch',
    activator: SingleActivator(
      LogicalKeyboardKey.keyK,
      control: true,
    ),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.mediaPlayPause,
    keyCombination: 'Media Play/Pause',
    descriptionKey: 'shortcuts.mediaPlayPause',
    activator: SingleActivator(LogicalKeyboardKey.mediaPlayPause),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.mediaNext,
    keyCombination: 'Media Next',
    descriptionKey: 'shortcuts.mediaNext',
    activator: SingleActivator(LogicalKeyboardKey.mediaTrackNext),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.mediaPrevious,
    keyCombination: 'Media Previous',
    descriptionKey: 'shortcuts.mediaPrevious',
    activator: SingleActivator(LogicalKeyboardKey.mediaTrackPrevious),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.nextTrack,
    keyCombination: 'Ctrl + Right',
    descriptionKey: 'shortcuts.nextTrack',
    activator: SingleActivator(LogicalKeyboardKey.arrowRight, control: true),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.previousTrack,
    keyCombination: 'Ctrl + Left',
    descriptionKey: 'shortcuts.previousTrack',
    activator: SingleActivator(LogicalKeyboardKey.arrowLeft, control: true),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.volumeUp,
    keyCombination: 'Ctrl + Up',
    descriptionKey: 'shortcuts.volumeUp',
    activator: SingleActivator(LogicalKeyboardKey.arrowUp, control: true),
    scope: AppShortcutScope.global,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.volumeDown,
    keyCombination: 'Ctrl + Down',
    descriptionKey: 'shortcuts.volumeDown',
    activator: SingleActivator(LogicalKeyboardKey.arrowDown, control: true),
    scope: AppShortcutScope.global,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.overlayVolumeUp,
    keyCombination: '↑',
    descriptionKey: 'shortcuts.volumeUp',
    activator: SingleActivator(LogicalKeyboardKey.arrowUp),
    scope: AppShortcutScope.fullScreenAndMini,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.overlayVolumeDown,
    keyCombination: '↓',
    descriptionKey: 'shortcuts.volumeDown',
    activator: SingleActivator(LogicalKeyboardKey.arrowDown),
    scope: AppShortcutScope.fullScreenAndMini,
    allowRepeat: true,
  ),
  AppShortcutItem(
    id: AppShortcutId.miniPlayer,
    keyCombination: 'Ctrl + M',
    descriptionKey: 'shortcuts.miniPlayer',
    activator: SingleActivator(LogicalKeyboardKey.keyM, control: true),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.toggleFullScreen,
    keyCombination: 'F11',
    descriptionKey: 'shortcuts.toggleFullScreen',
    activator: SingleActivator(LogicalKeyboardKey.f11),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.toggleQueuePanel,
    keyCombination: 'Ctrl + Shift + Q',
    descriptionKey: 'shortcuts.toggleQueuePanel',
    activator: SingleActivator(
      LogicalKeyboardKey.keyQ,
      control: true,
      shift: true,
    ),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.toggleLyricsPanel,
    keyCombination: 'Ctrl + Shift + L',
    descriptionKey: 'shortcuts.toggleLyricsPanel',
    activator: SingleActivator(
      LogicalKeyboardKey.keyL,
      control: true,
      shift: true,
    ),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.stopAfterCurrent,
    keyCombination: 'Ctrl + Shift + S',
    descriptionKey: 'shortcuts.stopAfterCurrent',
    activator: SingleActivator(
      LogicalKeyboardKey.keyS,
      control: true,
      shift: true,
    ),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.shortcutsHelp,
    keyCombination: '?',
    descriptionKey: 'shortcuts.help',
    activator: SingleActivator(LogicalKeyboardKey.slash, shift: true),
    extraActivators: [
      SingleActivator(LogicalKeyboardKey.question),
      SingleActivator(LogicalKeyboardKey.question, shift: true),
    ],
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.shortcutsHelpCtrl,
    keyCombination: 'Ctrl + /',
    descriptionKey: 'shortcuts.help',
    activator: SingleActivator(LogicalKeyboardKey.slash, control: true),
    scope: AppShortcutScope.global,
  ),
  AppShortcutItem(
    id: AppShortcutId.queueMoveUp,
    keyCombination: 'Alt + Up',
    descriptionKey: 'shortcuts.queueMoveUp',
    activator: SingleActivator(LogicalKeyboardKey.arrowUp, alt: true),
    scope: AppShortcutScope.queue,
  ),
  AppShortcutItem(
    id: AppShortcutId.queueMoveDown,
    keyCombination: 'Alt + Down',
    descriptionKey: 'shortcuts.queueMoveDown',
    activator: SingleActivator(LogicalKeyboardKey.arrowDown, alt: true),
    scope: AppShortcutScope.queue,
  ),
];

/// Looks up an [AppShortcutItem] by its [id].
AppShortcutItem shortcutById(AppShortcutId id) {
  return kAppShortcuts.firstWhere((s) => s.id == id);
}

/// Returns the localization key for a shortcut [scope].
String shortcutScopeLabelKey(AppShortcutScope scope) {
  return switch (scope) {
    AppShortcutScope.global => 'shortcuts.scopeGlobal',
    AppShortcutScope.nowPlaying => 'shortcuts.scopeNowPlaying',
    AppShortcutScope.fullScreenAndMini => 'shortcuts.scopeFullScreenAndMini',
    AppShortcutScope.queue => 'shortcuts.scopeQueue',
  };
}

/// Splits [keyCombination] into normalized key-chip tokens with Western digits
/// and standard `'Ctrl'` casing.
List<String> formatShortcutKeyChips(String keyCombination) {
  final parts = keyCombination.split(' + ');
  final out = <String>[];
  for (final raw in parts) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final western = _toWesternDigits(trimmed);
    out.add(western.toLowerCase() == 'ctrl' ? 'Ctrl' : western);
  }
  return out;
}

String _toWesternDigits(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final code = input.codeUnitAt(i);
    if (code >= 0x0660 && code <= 0x0669) {
      buffer.writeCharCode(0x30 + (code - 0x0660));
    } else if (code >= 0x06F0 && code <= 0x06F9) {
      buffer.writeCharCode(0x30 + (code - 0x06F0));
    } else {
      buffer.writeCharCode(code);
    }
  }
  return buffer.toString();
}

/// Checks whether a [KeyEvent] matches the shortcut identified by [id].
bool matchesShortcut(KeyEvent event, AppShortcutId id) {
  for (final item in kAppShortcuts) {
    if (item.id != id) continue;
    if (event is KeyRepeatEvent && !item.allowRepeat) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (item.activator.accepts(event, HardwareKeyboard.instance)) {
      return true;
    }
    for (final extra in item.extraActivators) {
      if (extra.accepts(event, HardwareKeyboard.instance)) {
        return true;
      }
    }
    return false;
  }
  return false;
}

/// Checks whether a [KeyEvent] represents the Space key.
bool isSpaceKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.space;
}

/// Checks whether a [KeyEvent] represents the Left arrow key.
bool isArrowLeftKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.arrowLeft;
}

/// Checks whether a [KeyEvent] represents the Right arrow key.
bool isArrowRightKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.arrowRight;
}

/// Checks whether a [KeyEvent] represents the Up arrow key.
bool isArrowUpKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.arrowUp;
}

/// Checks whether a [KeyEvent] represents the Down arrow key.
bool isArrowDownKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.arrowDown;
}

/// Checks whether a [KeyEvent] represents the Enter key.
bool isEnterKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.enter ||
      event.logicalKey == LogicalKeyboardKey.numpadEnter;
}

/// Checks whether a [KeyEvent] represents the Delete key.
bool isDeleteKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.delete;
}

/// Checks whether a [KeyEvent] represents the A key (e.g. Ctrl+A select all).
bool isSelectAllKey(KeyEvent event) {
  return event.logicalKey == LogicalKeyboardKey.keyA;
}

/// Checks whether an Alt modifier key is pressed.
bool isAltModifierPressed() {
  return HardwareKeyboard.instance.isAltPressed ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.altLeft) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.altRight);
}

/// Checks whether a Control modifier key is pressed.
bool isCtrlModifierPressed() {
  return HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.controlLeft) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.controlRight);
}

/// Checks whether a Shift modifier key is pressed.
bool isShiftModifierPressed() {
  return HardwareKeyboard.instance.isShiftPressed ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.shiftRight);
}
