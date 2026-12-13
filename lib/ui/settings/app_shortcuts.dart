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

  /// Global shortcut: toggle mute (unbound by default).
  volumeMute,

  /// Global shortcut: navigate back (Alt + Left).
  navBack,

  /// Global shortcut: navigate forward (Alt + Right).
  navForward,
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

/// Checks whether a Meta/Windows modifier key is pressed.
bool isMetaModifierPressed() {
  return HardwareKeyboard.instance.isMetaPressed ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.metaLeft) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.metaRight) ||
      HardwareKeyboard.instance.logicalKeysPressed.contains(LogicalKeyboardKey.superKey);
}

/// Immutable keyboard shortcut combination (trigger key + modifiers).
@immutable
class ShortcutBinding {
  /// Primary normalized trigger key.
  final LogicalKeyboardKey trigger;

  /// Whether Control is required.
  final bool control;

  /// Whether Shift is required.
  final bool shift;

  /// Whether Alt is required.
  final bool alt;

  /// Whether Meta / Windows key is required.
  final bool meta;

  /// Creates a [ShortcutBinding] with normalized trigger keys.
  ShortcutBinding({
    required LogicalKeyboardKey trigger,
    this.control = false,
    bool shift = false,
    this.alt = false,
    this.meta = false,
  })  : trigger = normalizeTriggerKey(trigger),
        shift = trigger == LogicalKeyboardKey.question ? true : shift;

  /// Const constructor for canonical default bindings.
  const ShortcutBinding.raw({
    required this.trigger,
    this.control = false,
    this.shift = false,
    this.alt = false,
  }) : meta = false;

  /// Normalizes equivalent trigger keys (e.g. `numpadEnter -> enter`).
  static LogicalKeyboardKey normalizeTriggerKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.numpadEnter) return LogicalKeyboardKey.enter;
    if (key == LogicalKeyboardKey.question) return LogicalKeyboardKey.slash;
    return key;
  }

  /// Whether [trigger] is a function key (`F1`..`F12`).
  bool get isFunctionKey => _functionKeys.contains(trigger);

  /// Whether this is bare `Space` with no modifiers.
  bool get isBareSpace =>
      trigger == LogicalKeyboardKey.space &&
      !control &&
      !alt &&
      !shift &&
      !meta;

  /// Whether this is bare `Enter` with no modifiers.
  bool get isBareEnter =>
      trigger == LogicalKeyboardKey.enter &&
      !control &&
      !alt &&
      !shift &&
      !meta;

  /// Whether [trigger] is one of the four arrow keys.
  bool get isArrowKey =>
      trigger == LogicalKeyboardKey.arrowLeft ||
      trigger == LogicalKeyboardKey.arrowRight ||
      trigger == LogicalKeyboardKey.arrowUp ||
      trigger == LogicalKeyboardKey.arrowDown;

  /// True for bare or Shift-only non-function keys that collide with typing in
  /// an `EditableText` (never fired while a text field has focus).
  bool get isSingleKeyOrShiftOnly =>
      !control && !alt && !meta && !isFunctionKey;

  /// Whether [trigger] is an assignable shortcut key.
  bool get isAssignableTrigger => _keySpecByKey.containsKey(trigger);

  /// Whether [trigger] is a Meta/Windows key.
  static bool isMetaKey(LogicalKeyboardKey key) => _metaKeys.contains(key);

  /// Whether [trigger] is a holdable modifier (Ctrl/Alt/Shift).
  static bool isHoldableModifierKey(LogicalKeyboardKey key) =>
      _holdableModifierKeys.contains(key);

  /// Whether [trigger] is a lock/extra modifier key (CapsLock/NumLock/etc.).
  static bool isLockOrExtraModifierKey(LogicalKeyboardKey key) =>
      _lockOrExtraModifierKeys.contains(key);

  /// Whether [trigger] is any modifier-only key.
  static bool isModifierOnlyKey(LogicalKeyboardKey key) =>
      _modifierOnlyKeys.contains(key);

  /// Whether [trigger] is a hardware media key.
  static bool isMediaKey(LogicalKeyboardKey key) => _mediaKeys.contains(key);

  /// Builds a Flutter [SingleActivator] for this binding.
  SingleActivator toActivator() {
    return SingleActivator(
      trigger,
      control: control,
      shift: shift,
      alt: alt,
      meta: meta,
    );
  }

  /// Checks whether [event] matches this binding.
  bool matchesKeyEvent(
    KeyEvent event, {
    required bool allowRepeat,
    List<SingleActivator> extraActivators = const [],
  }) {
    if (event is KeyRepeatEvent && !allowRepeat) return false;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

    final keyboard = HardwareKeyboard.instance;
    if (toActivator().accepts(event, keyboard)) {
      return true;
    }

    // Support shifted '?' key layouts when bound to Shift+Slash.
    if (trigger == LogicalKeyboardKey.slash &&
        shift &&
        event.logicalKey == LogicalKeyboardKey.question &&
        control == isCtrlModifierPressed() &&
        alt == isAltModifierPressed() &&
        meta == isMetaModifierPressed()) {
      return true;
    }

    for (final extra in extraActivators) {
      if (extra.accepts(event, keyboard)) {
        return true;
      }
    }
    return false;
  }

  /// Whether [event] targets this binding's trigger key (used on `KeyUpEvent`).
  bool matchesTriggerKey(KeyEvent event) =>
      normalizeTriggerKey(event.logicalKey) == trigger;

  /// Canonical storage string (e.g. `'Ctrl+Shift+KeyS'`, `'Space'`).
  String toStorageString() {
    final spec = _keySpecByKey[trigger];
    if (spec == null) {
      throw StateError('Unsupported ShortcutBinding trigger: $trigger');
    }
    final parts = <String>[
      if (control) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      if (meta) 'Meta',
      spec.token,
    ];
    return parts.join('+');
  }

  /// Parses a canonical storage string back into a [ShortcutBinding], or `null`
  /// if malformed or unknown.
  static ShortcutBinding? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final rawParts = trimmed.split('+');
    var ctrl = false;
    var alt = false;
    var shift = false;
    var meta = false;
    LogicalKeyboardKey? trigger;

    for (var i = 0; i < rawParts.length; i++) {
      final token = rawParts[i].trim();
      if (token.isEmpty) return null;

      final isLast = i == rawParts.length - 1;
      if (!isLast) {
        switch (token.toLowerCase()) {
          case 'ctrl':
          case 'control':
            if (ctrl) return null;
            ctrl = true;
          case 'alt':
            if (alt) return null;
            alt = true;
          case 'shift':
            if (shift) return null;
            shift = true;
          case 'meta':
          case 'win':
          case 'windows':
            if (meta) return null;
            meta = true;
          default:
            return null;
        }
      } else {
        trigger = _tokenToKey[token];
        if (trigger == null) return null;
      }
    }

    if (trigger == null) return null;
    return ShortcutBinding(
      trigger: trigger,
      control: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    );
  }

  /// User-facing key combination string matching existing chip conventions.
  String get displayLabel {
    final hasModifiers = control || alt || shift || meta;
    if (!control && !alt && !meta && shift && trigger == LogicalKeyboardKey.slash) {
      return '?';
    }
    final spec = _keySpecByKey[trigger];
    final keyLabel = spec == null
        ? ''
        : (hasModifiers ? (spec.modLabel ?? spec.label) : spec.label);
    final parts = <String>[
      if (control) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      if (meta) 'Win',
      if (keyLabel.isNotEmpty) keyLabel,
    ];
    return parts.join(' + ');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ShortcutBinding &&
          runtimeType == other.runtimeType &&
          trigger == other.trigger &&
          control == other.control &&
          shift == other.shift &&
          alt == other.alt &&
          meta == other.meta;

  @override
  int get hashCode => Object.hash(trigger, control, shift, alt, meta);

  @override
  String toString() => displayLabel;
}

final Set<LogicalKeyboardKey> _functionKeys = {
  LogicalKeyboardKey.f1, LogicalKeyboardKey.f2, LogicalKeyboardKey.f3,
  LogicalKeyboardKey.f4, LogicalKeyboardKey.f5, LogicalKeyboardKey.f6,
  LogicalKeyboardKey.f7, LogicalKeyboardKey.f8, LogicalKeyboardKey.f9,
  LogicalKeyboardKey.f10, LogicalKeyboardKey.f11, LogicalKeyboardKey.f12,
};

final Set<LogicalKeyboardKey> _holdableModifierKeys = {
  LogicalKeyboardKey.control, LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.shift, LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftRight,
  LogicalKeyboardKey.alt, LogicalKeyboardKey.altLeft, LogicalKeyboardKey.altRight,
};

final Set<LogicalKeyboardKey> _lockOrExtraModifierKeys = {
  LogicalKeyboardKey.capsLock, LogicalKeyboardKey.numLock, LogicalKeyboardKey.scrollLock,
  LogicalKeyboardKey.fn, LogicalKeyboardKey.hyper,
};

final Set<LogicalKeyboardKey> _modifierOnlyKeys = {
  ..._holdableModifierKeys,
  ..._lockOrExtraModifierKeys,
};

final Set<LogicalKeyboardKey> _metaKeys = {
  LogicalKeyboardKey.meta, LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight, LogicalKeyboardKey.superKey,
};

final Set<LogicalKeyboardKey> _mediaKeys = {
  LogicalKeyboardKey.mediaPlayPause, LogicalKeyboardKey.mediaTrackNext,
  LogicalKeyboardKey.mediaTrackPrevious, LogicalKeyboardKey.mediaStop,
  LogicalKeyboardKey.mediaPlay, LogicalKeyboardKey.mediaPause,
  LogicalKeyboardKey.audioVolumeUp, LogicalKeyboardKey.audioVolumeDown,
  LogicalKeyboardKey.audioVolumeMute,
};

typedef _KeySpec = ({
  LogicalKeyboardKey key,
  String token,
  String label,
  String? modLabel,
});

final List<_KeySpec> _keySpecs = [
  (key: LogicalKeyboardKey.space, token: 'Space', label: 'Space', modLabel: null),
  (key: LogicalKeyboardKey.arrowLeft, token: 'ArrowLeft', label: '←', modLabel: 'Left'),
  (key: LogicalKeyboardKey.arrowRight, token: 'ArrowRight', label: '→', modLabel: 'Right'),
  (key: LogicalKeyboardKey.arrowUp, token: 'ArrowUp', label: '↑', modLabel: 'Up'),
  (key: LogicalKeyboardKey.arrowDown, token: 'ArrowDown', label: '↓', modLabel: 'Down'),
  (key: LogicalKeyboardKey.enter, token: 'Enter', label: 'Enter', modLabel: null),
  (key: LogicalKeyboardKey.home, token: 'Home', label: 'Home', modLabel: null),
  (key: LogicalKeyboardKey.end, token: 'End', label: 'End', modLabel: null),
  (key: LogicalKeyboardKey.pageUp, token: 'PageUp', label: 'Page Up', modLabel: null),
  (key: LogicalKeyboardKey.pageDown, token: 'PageDown', label: 'Page Down', modLabel: null),
  (key: LogicalKeyboardKey.insert, token: 'Insert', label: 'Insert', modLabel: null),
  (key: LogicalKeyboardKey.delete, token: 'Delete', label: 'Delete', modLabel: null),
  (key: LogicalKeyboardKey.slash, token: 'Slash', label: '/', modLabel: null),
  (key: LogicalKeyboardKey.backslash, token: 'Backslash', label: r'\', modLabel: null),
  (key: LogicalKeyboardKey.bracketLeft, token: 'BracketLeft', label: '[', modLabel: null),
  (key: LogicalKeyboardKey.bracketRight, token: 'BracketRight', label: ']', modLabel: null),
  (key: LogicalKeyboardKey.semicolon, token: 'Semicolon', label: ';', modLabel: null),
  (key: LogicalKeyboardKey.quote, token: 'Quote', label: "'", modLabel: null),
  (key: LogicalKeyboardKey.comma, token: 'Comma', label: ',', modLabel: null),
  (key: LogicalKeyboardKey.period, token: 'Period', label: '.', modLabel: null),
  (key: LogicalKeyboardKey.minus, token: 'Minus', label: '-', modLabel: null),
  (key: LogicalKeyboardKey.equal, token: 'Equal', label: '=', modLabel: null),
  (key: LogicalKeyboardKey.backquote, token: 'Backquote', label: '`', modLabel: null),
  (key: LogicalKeyboardKey.keyA, token: 'KeyA', label: 'A', modLabel: null),
  (key: LogicalKeyboardKey.keyB, token: 'KeyB', label: 'B', modLabel: null),
  (key: LogicalKeyboardKey.keyC, token: 'KeyC', label: 'C', modLabel: null),
  (key: LogicalKeyboardKey.keyD, token: 'KeyD', label: 'D', modLabel: null),
  (key: LogicalKeyboardKey.keyE, token: 'KeyE', label: 'E', modLabel: null),
  (key: LogicalKeyboardKey.keyF, token: 'KeyF', label: 'F', modLabel: null),
  (key: LogicalKeyboardKey.keyG, token: 'KeyG', label: 'G', modLabel: null),
  (key: LogicalKeyboardKey.keyH, token: 'KeyH', label: 'H', modLabel: null),
  (key: LogicalKeyboardKey.keyI, token: 'KeyI', label: 'I', modLabel: null),
  (key: LogicalKeyboardKey.keyJ, token: 'KeyJ', label: 'J', modLabel: null),
  (key: LogicalKeyboardKey.keyK, token: 'KeyK', label: 'K', modLabel: null),
  (key: LogicalKeyboardKey.keyL, token: 'KeyL', label: 'L', modLabel: null),
  (key: LogicalKeyboardKey.keyM, token: 'KeyM', label: 'M', modLabel: null),
  (key: LogicalKeyboardKey.keyN, token: 'KeyN', label: 'N', modLabel: null),
  (key: LogicalKeyboardKey.keyO, token: 'KeyO', label: 'O', modLabel: null),
  (key: LogicalKeyboardKey.keyP, token: 'KeyP', label: 'P', modLabel: null),
  (key: LogicalKeyboardKey.keyQ, token: 'KeyQ', label: 'Q', modLabel: null),
  (key: LogicalKeyboardKey.keyR, token: 'KeyR', label: 'R', modLabel: null),
  (key: LogicalKeyboardKey.keyS, token: 'KeyS', label: 'S', modLabel: null),
  (key: LogicalKeyboardKey.keyT, token: 'KeyT', label: 'T', modLabel: null),
  (key: LogicalKeyboardKey.keyU, token: 'KeyU', label: 'U', modLabel: null),
  (key: LogicalKeyboardKey.keyV, token: 'KeyV', label: 'V', modLabel: null),
  (key: LogicalKeyboardKey.keyW, token: 'KeyW', label: 'W', modLabel: null),
  (key: LogicalKeyboardKey.keyX, token: 'KeyX', label: 'X', modLabel: null),
  (key: LogicalKeyboardKey.keyY, token: 'KeyY', label: 'Y', modLabel: null),
  (key: LogicalKeyboardKey.keyZ, token: 'KeyZ', label: 'Z', modLabel: null),
  (key: LogicalKeyboardKey.digit0, token: 'Digit0', label: '0', modLabel: null),
  (key: LogicalKeyboardKey.digit1, token: 'Digit1', label: '1', modLabel: null),
  (key: LogicalKeyboardKey.digit2, token: 'Digit2', label: '2', modLabel: null),
  (key: LogicalKeyboardKey.digit3, token: 'Digit3', label: '3', modLabel: null),
  (key: LogicalKeyboardKey.digit4, token: 'Digit4', label: '4', modLabel: null),
  (key: LogicalKeyboardKey.digit5, token: 'Digit5', label: '5', modLabel: null),
  (key: LogicalKeyboardKey.digit6, token: 'Digit6', label: '6', modLabel: null),
  (key: LogicalKeyboardKey.digit7, token: 'Digit7', label: '7', modLabel: null),
  (key: LogicalKeyboardKey.digit8, token: 'Digit8', label: '8', modLabel: null),
  (key: LogicalKeyboardKey.digit9, token: 'Digit9', label: '9', modLabel: null),
  (key: LogicalKeyboardKey.numpad0, token: 'Numpad0', label: 'Num 0', modLabel: null),
  (key: LogicalKeyboardKey.numpad1, token: 'Numpad1', label: 'Num 1', modLabel: null),
  (key: LogicalKeyboardKey.numpad2, token: 'Numpad2', label: 'Num 2', modLabel: null),
  (key: LogicalKeyboardKey.numpad3, token: 'Numpad3', label: 'Num 3', modLabel: null),
  (key: LogicalKeyboardKey.numpad4, token: 'Numpad4', label: 'Num 4', modLabel: null),
  (key: LogicalKeyboardKey.numpad5, token: 'Numpad5', label: 'Num 5', modLabel: null),
  (key: LogicalKeyboardKey.numpad6, token: 'Numpad6', label: 'Num 6', modLabel: null),
  (key: LogicalKeyboardKey.numpad7, token: 'Numpad7', label: 'Num 7', modLabel: null),
  (key: LogicalKeyboardKey.numpad8, token: 'Numpad8', label: 'Num 8', modLabel: null),
  (key: LogicalKeyboardKey.numpad9, token: 'Numpad9', label: 'Num 9', modLabel: null),
  (key: LogicalKeyboardKey.numpadAdd, token: 'NumpadAdd', label: 'Num +', modLabel: null),
  (key: LogicalKeyboardKey.numpadSubtract, token: 'NumpadSubtract', label: 'Num -', modLabel: null),
  (key: LogicalKeyboardKey.numpadMultiply, token: 'NumpadMultiply', label: 'Num *', modLabel: null),
  (key: LogicalKeyboardKey.numpadDivide, token: 'NumpadDivide', label: 'Num /', modLabel: null),
  (key: LogicalKeyboardKey.numpadDecimal, token: 'NumpadDecimal', label: 'Num .', modLabel: null),
  (key: LogicalKeyboardKey.f1, token: 'F1', label: 'F1', modLabel: null),
  (key: LogicalKeyboardKey.f2, token: 'F2', label: 'F2', modLabel: null),
  (key: LogicalKeyboardKey.f3, token: 'F3', label: 'F3', modLabel: null),
  (key: LogicalKeyboardKey.f4, token: 'F4', label: 'F4', modLabel: null),
  (key: LogicalKeyboardKey.f5, token: 'F5', label: 'F5', modLabel: null),
  (key: LogicalKeyboardKey.f6, token: 'F6', label: 'F6', modLabel: null),
  (key: LogicalKeyboardKey.f7, token: 'F7', label: 'F7', modLabel: null),
  (key: LogicalKeyboardKey.f8, token: 'F8', label: 'F8', modLabel: null),
  (key: LogicalKeyboardKey.f9, token: 'F9', label: 'F9', modLabel: null),
  (key: LogicalKeyboardKey.f10, token: 'F10', label: 'F10', modLabel: null),
  (key: LogicalKeyboardKey.f11, token: 'F11', label: 'F11', modLabel: null),
  (key: LogicalKeyboardKey.f12, token: 'F12', label: 'F12', modLabel: null),
];

final Map<LogicalKeyboardKey, _KeySpec> _keySpecByKey = {
  for (final spec in _keySpecs) spec.key: spec,
};

final Map<String, LogicalKeyboardKey> _tokenToKey = {
  for (final spec in _keySpecs) spec.token: spec.key,
  'Tab': LogicalKeyboardKey.tab,
  'Escape': LogicalKeyboardKey.escape,
  'Backspace': LogicalKeyboardKey.backspace,
  'NumpadEnter': LogicalKeyboardKey.enter,
};
