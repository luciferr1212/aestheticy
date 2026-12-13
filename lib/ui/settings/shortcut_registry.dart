import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../diagnostics/app_logger.dart';
import 'app_shortcuts.dart';

export 'app_shortcuts.dart' show ShortcutBinding;

/// Logical grouping areas for the Settings -> Shortcuts customization screen.
enum ShortcutArea {
  /// Play/pause, skip, seek, and stop-after-current controls.
  playback,

  /// Global and overlay volume and mute controls.
  volume,

  /// Full screen, mini player, side panels, and design gallery.
  viewsAndPanels,

  /// Quick search, history navigation, and shortcut help.
  navigationAndSearch,

  /// Queue reordering shortcuts.
  queue,
}

/// Returns the localization key for a [ShortcutArea] heading.
String shortcutAreaLabelKey(ShortcutArea area) {
  return switch (area) {
    ShortcutArea.playback => 'shortcuts.areaPlayback',
    ShortcutArea.volume => 'shortcuts.areaVolume',
    ShortcutArea.viewsAndPanels => 'shortcuts.areaViewsAndPanels',
    ShortcutArea.navigationAndSearch => 'shortcuts.areaNavigation',
    ShortcutArea.queue => 'shortcuts.areaQueue',
  };
}

/// Reasons a key combination is reserved and cannot be assigned.
enum ShortcutReservedReason {
  /// Windows close-window shortcut (`Alt + F4`).
  altF4,

  /// Any combination involving the Windows / Meta key.
  windowsKey,

  /// Windows secure attention sequence (`Ctrl + Alt + Delete`).
  ctrlAltDelete,

  /// Focus traversal (`Tab` / `Shift + Tab`).
  tabNavigation,

  /// OS window switcher (`Alt + Tab`).
  altTab,

  /// Bare modifier or lock keys.
  bareModifier,

  /// `Esc` is reserved for dismissing dialogs, overlays, and recording.
  escapeKey,

  /// Hardware media keys are handled by SMTC and are non-customizable.
  mediaKey,
}

/// Result of validating a candidate [ShortcutBinding].
class ShortcutValidationResult {
  /// Reserved reason when rejected as system-reserved, or `null`.
  final ShortcutReservedReason? reservedReason;

  /// Whether the key is unsupported for assignment.
  final bool isUnsupported;

  const ShortcutValidationResult._({
    this.reservedReason,
    this.isUnsupported = false,
  });

  /// Valid assignable shortcut binding.
  static const ShortcutValidationResult valid = ShortcutValidationResult._();

  /// Reserved shortcut rejection.
  const ShortcutValidationResult.reserved(ShortcutReservedReason reason)
      : this._(reservedReason: reason);

  /// Unsupported key rejection.
  static const ShortcutValidationResult unsupported =
      ShortcutValidationResult._(isUnsupported: true);

  /// Whether the binding is valid for assignment.
  bool get isValid => reservedReason == null && !isUnsupported;
}

/// Outcome of interpreting a [KeyEvent] while recording a shortcut in Settings.
sealed class ShortcutRecordKeyResult {
  const ShortcutRecordKeyResult();
}

/// Ignore this key event (e.g. KeyUpEvent or bare Ctrl/Alt/Shift down).
class ShortcutRecordIgnore extends ShortcutRecordKeyResult {
  const ShortcutRecordIgnore();
}

/// Bare Esc cancels recording.
class ShortcutRecordCancel extends ShortcutRecordKeyResult {
  const ShortcutRecordCancel();
}

/// Bare Backspace clears the shortcut binding.
class ShortcutRecordClear extends ShortcutRecordKeyResult {
  const ShortcutRecordClear();
}

/// Candidate key combination is reserved and cannot be assigned.
class ShortcutRecordReserved extends ShortcutRecordKeyResult {
  /// Why the key combination was rejected.
  final ShortcutReservedReason reason;

  const ShortcutRecordReserved(this.reason);
}

/// Key is not supported as an assignable shortcut trigger.
class ShortcutRecordUnsupported extends ShortcutRecordKeyResult {
  const ShortcutRecordUnsupported();
}

/// Valid shortcut combination captured from the user.
class ShortcutRecordCaptured extends ShortcutRecordKeyResult {
  /// Captured normalized binding.
  final ShortcutBinding binding;

  const ShortcutRecordCaptured(this.binding);
}

/// Static metadata and default binding for an in-app shortcut action.
@immutable
class ShortcutActionDefinition {
  /// Stable serialized action id (e.g. `'playback.togglePause'`).
  final String id;

  /// Corresponding legacy [AppShortcutId].
  final AppShortcutId legacyId;

  /// UI grouping area in Settings -> Shortcuts.
  final ShortcutArea area;

  /// Runtime scope shown in the cheat sheet.
  final AppShortcutScope scope;

  /// Localization key in `AppStrings`.
  final String descriptionKey;

  /// Default binding (`null` when unbound by default or fixed non-binding).
  final ShortcutBinding? defaultBinding;

  /// Extra activators active when the action uses its default binding.
  final List<SingleActivator> extraDefaultActivators;

  /// Whether holding the key repeats this shortcut.
  final bool allowRepeat;

  /// Whether users can rebind or clear this shortcut in Settings.
  final bool customizable;

  /// Fixed display string for non-customizable entries (e.g. chords / SMTC).
  final String? fixedDisplayLabel;

  /// Creates a [ShortcutActionDefinition].
  const ShortcutActionDefinition({
    required this.id,
    required this.legacyId,
    required this.area,
    required this.scope,
    required this.descriptionKey,
    this.defaultBinding,
    this.extraDefaultActivators = const [],
    this.allowRepeat = false,
    this.customizable = true,
    this.fixedDisplayLabel,
  });
}

/// Entry rendered by [ShortcutsCheatSheetDialog].
@immutable
class ShortcutCheatSheetEntry {
  /// Stable action ID.
  final String id;

  /// Runtime scope section.
  final AppShortcutScope scope;

  /// Localization key for the action description.
  final String descriptionKey;

  /// Active visual key combination string.
  final String keyCombination;

  /// Creates a [ShortcutCheatSheetEntry].
  const ShortcutCheatSheetEntry({
    required this.id,
    required this.scope,
    required this.descriptionKey,
    required this.keyCombination,
  });
}

/// Single source of truth for customizable and non-customizable shortcuts,
/// reserved-key validation, conflict resolution, and persistent overrides.
class ShortcutRegistry {
  static const String _logTag = 'Shortcuts';

  /// Canonical list of all in-app actions.
  static const List<ShortcutActionDefinition> actions = [
    // Playback
    ShortcutActionDefinition(
      id: 'playback.togglePause',
      legacyId: AppShortcutId.playPause,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.playPause',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.space),
    ),
    ShortcutActionDefinition(
      id: 'playback.next',
      legacyId: AppShortcutId.nextTrack,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.nextTrack',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowRight,
        control: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'playback.prev',
      legacyId: AppShortcutId.previousTrack,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.previousTrack',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowLeft,
        control: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'playback.seekBackward',
      legacyId: AppShortcutId.seekBackward,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.seekBackward',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.arrowLeft),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'playback.seekForward',
      legacyId: AppShortcutId.seekForward,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.seekForward',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.arrowRight),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'playback.stopAfterCurrent',
      legacyId: AppShortcutId.stopAfterCurrent,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.stopAfterCurrent',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyS,
        control: true,
        shift: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'playback.chordNext',
      legacyId: AppShortcutId.chordNext,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.chordNext',
      customizable: false,
      fixedDisplayLabel: 'Space + →',
    ),
    ShortcutActionDefinition(
      id: 'playback.chordPrev',
      legacyId: AppShortcutId.chordPrevious,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.chordPrevious',
      customizable: false,
      fixedDisplayLabel: 'Space + ←',
    ),

    // Volume
    ShortcutActionDefinition(
      id: 'volume.up',
      legacyId: AppShortcutId.volumeUp,
      area: ShortcutArea.volume,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.volumeUp',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowUp,
        control: true,
      ),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'volume.down',
      legacyId: AppShortcutId.volumeDown,
      area: ShortcutArea.volume,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.volumeDown',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowDown,
        control: true,
      ),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'volume.mute',
      legacyId: AppShortcutId.volumeMute,
      area: ShortcutArea.volume,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.volumeMute',
      defaultBinding: null,
    ),
    ShortcutActionDefinition(
      id: 'volume.overlayUp',
      legacyId: AppShortcutId.overlayVolumeUp,
      area: ShortcutArea.volume,
      scope: AppShortcutScope.fullScreenAndMini,
      descriptionKey: 'shortcuts.volumeUp',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.arrowUp),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'volume.overlayDown',
      legacyId: AppShortcutId.overlayVolumeDown,
      area: ShortcutArea.volume,
      scope: AppShortcutScope.fullScreenAndMini,
      descriptionKey: 'shortcuts.volumeDown',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.arrowDown),
      allowRepeat: true,
    ),

    // Views & Panels
    ShortcutActionDefinition(
      id: 'view.fullScreen',
      legacyId: AppShortcutId.toggleFullScreen,
      area: ShortcutArea.viewsAndPanels,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.toggleFullScreen',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.f11),
    ),
    ShortcutActionDefinition(
      id: 'view.miniPlayer',
      legacyId: AppShortcutId.miniPlayer,
      area: ShortcutArea.viewsAndPanels,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.miniPlayer',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyM,
        control: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'panel.queue',
      legacyId: AppShortcutId.toggleQueuePanel,
      area: ShortcutArea.viewsAndPanels,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.toggleQueuePanel',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyQ,
        control: true,
        shift: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'panel.lyrics',
      legacyId: AppShortcutId.toggleLyricsPanel,
      area: ShortcutArea.viewsAndPanels,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.toggleLyricsPanel',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyL,
        control: true,
        shift: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'view.designGallery',
      legacyId: AppShortcutId.gallery,
      area: ShortcutArea.viewsAndPanels,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.gallery',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyG,
        control: true,
        shift: true,
      ),
    ),

    // Navigation & Search
    ShortcutActionDefinition(
      id: 'search.quick',
      legacyId: AppShortcutId.quickSearch,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.quickSearch',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.keyK,
        control: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'navigation.back',
      legacyId: AppShortcutId.navBack,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.navBack',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowLeft,
        alt: true,
      ),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'navigation.forward',
      legacyId: AppShortcutId.navForward,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.navForward',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowRight,
        alt: true,
      ),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'help.shortcuts',
      legacyId: AppShortcutId.shortcutsHelp,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.help',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.slash,
        shift: true,
      ),
      extraDefaultActivators: [
        SingleActivator(LogicalKeyboardKey.question),
        SingleActivator(LogicalKeyboardKey.question, shift: true),
      ],
    ),
    ShortcutActionDefinition(
      id: 'help.shortcutsAlt',
      legacyId: AppShortcutId.shortcutsHelpCtrl,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.help',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.slash,
        control: true,
      ),
    ),
    ShortcutActionDefinition(
      id: 'navigation.dismiss',
      legacyId: AppShortcutId.back,
      area: ShortcutArea.navigationAndSearch,
      scope: AppShortcutScope.nowPlaying,
      descriptionKey: 'shortcuts.back',
      defaultBinding: ShortcutBinding.raw(trigger: LogicalKeyboardKey.escape),
      customizable: false,
      fixedDisplayLabel: 'Esc',
    ),

    // Queue
    ShortcutActionDefinition(
      id: 'queue.moveUp',
      legacyId: AppShortcutId.queueMoveUp,
      area: ShortcutArea.queue,
      scope: AppShortcutScope.queue,
      descriptionKey: 'shortcuts.queueMoveUp',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowUp,
        alt: true,
      ),
      allowRepeat: true,
    ),
    ShortcutActionDefinition(
      id: 'queue.moveDown',
      legacyId: AppShortcutId.queueMoveDown,
      area: ShortcutArea.queue,
      scope: AppShortcutScope.queue,
      descriptionKey: 'shortcuts.queueMoveDown',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.arrowDown,
        alt: true,
      ),
      allowRepeat: true,
    ),

    // Hardware media keys (SMTC-backed, not customizable)
    ShortcutActionDefinition(
      id: 'media.playPause',
      legacyId: AppShortcutId.mediaPlayPause,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.mediaPlayPause',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.mediaPlayPause,
      ),
      customizable: false,
      fixedDisplayLabel: 'Media Play/Pause',
    ),
    ShortcutActionDefinition(
      id: 'media.next',
      legacyId: AppShortcutId.mediaNext,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.mediaNext',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.mediaTrackNext,
      ),
      customizable: false,
      fixedDisplayLabel: 'Media Next',
    ),
    ShortcutActionDefinition(
      id: 'media.prev',
      legacyId: AppShortcutId.mediaPrevious,
      area: ShortcutArea.playback,
      scope: AppShortcutScope.global,
      descriptionKey: 'shortcuts.mediaPrevious',
      defaultBinding: ShortcutBinding.raw(
        trigger: LogicalKeyboardKey.mediaTrackPrevious,
      ),
      customizable: false,
      fixedDisplayLabel: 'Media Previous',
    ),
  ];

  static final Map<String, ShortcutActionDefinition> _actionsById = {
    for (final action in actions) action.id: action,
  };

  static final Map<AppShortcutId, ShortcutActionDefinition> _actionsByLegacyId = {
    for (final action in actions) action.legacyId: action,
  };

  /// Default registry with zero user overrides.
  static final ShortcutRegistry defaults = ShortcutRegistry.fromOverrides(
    const {},
    logWarnings: false,
  );

  final Map<String, ShortcutBinding?> _effectiveBindings;
  final Map<String, String> _overrides;

  ShortcutRegistry._(this._effectiveBindings, this._overrides);

  /// Creates a [ShortcutRegistry] applying validated user [overrides].
  factory ShortcutRegistry.fromOverrides(
    Map<String, String> overrides, {
    bool logWarnings = true,
  }) {
    final sanitized = sanitizeRawOverrides(overrides, logWarnings: logWarnings);
    final effective = <String, ShortcutBinding?>{};
    for (final action in actions) {
      if (!action.customizable) {
        effective[action.id] = action.defaultBinding;
        continue;
      }
      if (sanitized.containsKey(action.id)) {
        final raw = sanitized[action.id]!;
        effective[action.id] =
            raw.isEmpty ? null : ShortcutBinding.tryParse(raw);
      } else {
        effective[action.id] = action.defaultBinding;
      }
    }
    return ShortcutRegistry._(
      Map.unmodifiable(effective),
      Map.unmodifiable(sanitized),
    );
  }

  /// Validates a [ShortcutBinding] against reserved OS/navigation keys and the
  /// assignable key allowlist.
  static ShortcutValidationResult validateBinding(ShortcutBinding binding) {
    final key = binding.trigger;
    if (ShortcutBinding.isMetaKey(key) || binding.meta) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.windowsKey,
      );
    }
    if (ShortcutBinding.isModifierOnlyKey(key)) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.bareModifier,
      );
    }
    if (ShortcutBinding.isMediaKey(key)) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.mediaKey,
      );
    }
    if (key == LogicalKeyboardKey.f4 && binding.alt) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.altF4,
      );
    }
    if (key == LogicalKeyboardKey.delete && binding.control && binding.alt) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.ctrlAltDelete,
      );
    }
    if (key == LogicalKeyboardKey.tab && binding.alt) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.altTab,
      );
    }
    if (key == LogicalKeyboardKey.tab && !binding.control && !binding.alt) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.tabNavigation,
      );
    }
    if (key == LogicalKeyboardKey.escape &&
        !binding.control &&
        !binding.alt &&
        !binding.shift) {
      return const ShortcutValidationResult.reserved(
        ShortcutReservedReason.escapeKey,
      );
    }
    if (!binding.isAssignableTrigger) {
      return ShortcutValidationResult.unsupported;
    }
    return ShortcutValidationResult.valid;
  }

  /// Interprets a [KeyEvent] during interactive shortcut recording without
  /// requiring UI widgets to reference [LogicalKeyboardKey].
  static ShortcutRecordKeyResult interpretRecordKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return const ShortcutRecordIgnore();
    }

    final key = event.logicalKey;
    final ctrl = isCtrlModifierPressed();
    final alt = isAltModifierPressed();
    final shift = isShiftModifierPressed();
    final meta = isMetaModifierPressed();

    if (ShortcutBinding.isMetaKey(key) || meta) {
      return const ShortcutRecordReserved(ShortcutReservedReason.windowsKey);
    }

    if (ShortcutBinding.isHoldableModifierKey(key)) {
      return const ShortcutRecordIgnore();
    }

    if (ShortcutBinding.isLockOrExtraModifierKey(key)) {
      return const ShortcutRecordReserved(ShortcutReservedReason.bareModifier);
    }

    if (key == LogicalKeyboardKey.escape && !ctrl && !alt && !shift) {
      return const ShortcutRecordCancel();
    }

    if (key == LogicalKeyboardKey.backspace && !ctrl && !alt && !shift) {
      return const ShortcutRecordClear();
    }

    final candidate = ShortcutBinding(
      trigger: key,
      control: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    );
    final validation = validateBinding(candidate);
    if (validation.reservedReason != null) {
      return ShortcutRecordReserved(validation.reservedReason!);
    }
    if (validation.isUnsupported) {
      return const ShortcutRecordUnsupported();
    }
    return ShortcutRecordCaptured(candidate);
  }

  /// Sanitizes raw JSON `shortcutOverrides`, ignoring unknown action IDs,
  /// non-customizable IDs, malformed/reserved bindings, and collisions.
  /// Logs once per invalid entry when [logWarnings] is `true`.
  static Map<String, String> sanitizeRawOverrides(
    Object? raw, {
    bool logWarnings = true,
  }) {
    if (raw == null) return const {};
    if (raw is! Map) {
      if (logWarnings) {
        AppLogger.instance.warn(
          _logTag,
          'Ignoring invalid shortcutOverrides value (expected JSON object)',
        );
      }
      return const {};
    }

    final parsedOverrides = <String, ShortcutBinding?>{};
    for (final entry in raw.entries) {
      final rawKey = entry.key;
      final rawVal = entry.value;
      if (rawKey is! String) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring non-string shortcut action key in shortcutOverrides',
          );
        }
        continue;
      }

      final def = _actionsById[rawKey];
      if (def == null) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring unknown shortcut action id: $rawKey',
          );
        }
        continue;
      }

      if (!def.customizable) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring non-customizable shortcut action id: $rawKey',
          );
        }
        continue;
      }

      if (rawVal is! String) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring non-string shortcut binding for $rawKey',
          );
        }
        continue;
      }

      final trimmed = rawVal.trim();
      if (trimmed.isEmpty) {
        parsedOverrides[rawKey] = null;
        continue;
      }

      final binding = ShortcutBinding.tryParse(trimmed);
      if (binding == null) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring invalid shortcut binding "$trimmed" for $rawKey',
          );
        }
        continue;
      }

      final validation = validateBinding(binding);
      if (!validation.isValid) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring reserved/unsupported shortcut "$trimmed" for $rawKey',
          );
        }
        continue;
      }

      parsedOverrides[rawKey] = binding;
    }

    // Reserve defaults of actions that were NOT overridden first so a hand-edited
    // override cannot silently collide with an untouched default action.
    final claimedBindings = <ShortcutBinding, String>{};
    for (final action in actions) {
      if (!action.customizable) continue;
      if (parsedOverrides.containsKey(action.id)) continue;
      final defBinding = action.defaultBinding;
      if (defBinding != null) {
        claimedBindings[defBinding] = action.id;
      }
    }

    final clean = <String, String>{};
    for (final entry in parsedOverrides.entries) {
      final actionId = entry.key;
      final binding = entry.value;
      final def = _actionsById[actionId]!;

      if (binding == null) {
        if (def.defaultBinding != null) {
          clean[actionId] = '';
        }
        continue;
      }

      final existingOwner = claimedBindings[binding];
      if (existingOwner != null && existingOwner != actionId) {
        if (logWarnings) {
          AppLogger.instance.warn(
            _logTag,
            'Ignoring colliding shortcut "${binding.toStorageString()}" on $actionId (already used by $existingOwner)',
          );
        }
        continue;
      }

      claimedBindings[binding] = actionId;
      if (binding != def.defaultBinding) {
        clean[actionId] = binding.toStorageString();
      }
    }

    return clean.isEmpty ? const {} : Map.unmodifiable(clean);
  }

  /// Active sanitized override map.
  Map<String, String> get overrides => _overrides;

  /// Whether any action differs from its default binding.
  bool get hasAnyOverride => _overrides.isNotEmpty;

  /// Whether `playback.togglePause` currently uses bare `Space` (enabling the
  /// `Space + Arrow` chord skips).
  bool get isSpacePlayPauseActive =>
      bindingFor('playback.togglePause')?.isBareSpace == true;

  /// Returns the [ShortcutActionDefinition] for [actionId], or `null`.
  ShortcutActionDefinition? actionById(String actionId) =>
      _actionsById[actionId];

  /// Returns the [ShortcutActionDefinition] for [legacyId].
  ShortcutActionDefinition actionByLegacyId(AppShortcutId legacyId) =>
      _actionsByLegacyId[legacyId]!;

  /// Returns the active [ShortcutBinding] for [actionId], or `null` if unbound.
  ShortcutBinding? bindingFor(String actionId) => _effectiveBindings[actionId];

  /// Returns the active [ShortcutBinding] for [legacyId], or `null` if unbound.
  ShortcutBinding? bindingForLegacyId(AppShortcutId legacyId) =>
      _effectiveBindings[_actionsByLegacyId[legacyId]!.id];

  /// Whether [actionId] currently differs from its default binding.
  bool isCustomized(String actionId) {
    final def = _actionsById[actionId];
    if (def == null || !def.customizable) return false;
    return _effectiveBindings[actionId] != def.defaultBinding;
  }

  /// Visual display label for [actionId] (or `null` if unbound).
  String? displayLabelFor(String actionId) {
    final def = _actionsById[actionId];
    if (def == null) return null;
    if (def.fixedDisplayLabel != null) return def.fixedDisplayLabel;
    return _effectiveBindings[actionId]?.displayLabel;
  }

  /// Checks whether [event] triggers [actionId] in this registry.
  bool matches(KeyEvent event, String actionId) {
    final def = _actionsById[actionId];
    if (def == null) return false;
    final binding = _effectiveBindings[actionId];
    if (binding == null) return false;
    final useExtras = binding == def.defaultBinding;
    return binding.matchesKeyEvent(
      event,
      allowRepeat: def.allowRepeat,
      extraActivators: useExtras ? def.extraDefaultActivators : const [],
    );
  }

  /// Checks whether [event] triggers [legacyId] in this registry.
  bool matchesLegacyId(KeyEvent event, AppShortcutId legacyId) {
    final def = _actionsByLegacyId[legacyId];
    if (def == null) return false;
    return matches(event, def.id);
  }

  /// Returns another customizable action currently assigned [candidate], or `null`.
  ShortcutActionDefinition? findConflict(
    String targetActionId,
    ShortcutBinding candidate,
  ) {
    for (final action in actions) {
      if (!action.customizable) continue;
      if (action.id == targetActionId) continue;
      if (_effectiveBindings[action.id] == candidate) {
        return action;
      }
    }
    return null;
  }

  /// Produces an updated override map setting [actionId] to [binding] (or
  /// unbound when `null`), optionally clearing [clearActionId] on conflict
  /// reassignment.
  Map<String, String> withBinding(
    String actionId,
    ShortcutBinding? binding, {
    String? clearActionId,
  }) {
    final def = _actionsById[actionId];
    if (def == null || !def.customizable) return _overrides;

    final next = Map<String, String>.from(_overrides);
    if (clearActionId != null && clearActionId != actionId) {
      final clearedDef = _actionsById[clearActionId];
      if (clearedDef != null && clearedDef.customizable) {
        if (clearedDef.defaultBinding == null) {
          next.remove(clearActionId);
        } else {
          next[clearActionId] = '';
        }
      }
    }

    if (binding == null) {
      if (def.defaultBinding == null) {
        next.remove(actionId);
      } else {
        next[actionId] = '';
      }
    } else if (binding == def.defaultBinding) {
      next.remove(actionId);
    } else {
      next[actionId] = binding.toStorageString();
    }

    return sanitizeRawOverrides(next, logWarnings: false);
  }

  /// Produces an updated override map resetting [actionId] to its default,
  /// optionally clearing [clearActionId] if the default was assigned elsewhere.
  Map<String, String> withReset(
    String actionId, {
    String? clearActionId,
  }) {
    final def = _actionsById[actionId];
    if (def == null || !def.customizable) return _overrides;
    return withBinding(
      actionId,
      def.defaultBinding,
      clearActionId: clearActionId,
    );
  }

  /// Returns customizable actions belonging to [area] in display order.
  List<ShortcutActionDefinition> customizableActionsForArea(ShortcutArea area) {
    return actions
        .where((a) => a.customizable && a.area == area)
        .toList(growable: false);
  }

  /// Returns all currently active entries for [ShortcutsCheatSheetDialog].
  List<ShortcutCheatSheetEntry> cheatSheetEntries() {
    final spaceChordActive = isSpacePlayPauseActive;
    final out = <ShortcutCheatSheetEntry>[];
    for (final action in actions) {
      if ((action.id == 'playback.chordNext' ||
              action.id == 'playback.chordPrev') &&
          !spaceChordActive) {
        continue;
      }
      final label = displayLabelFor(action.id);
      if (label == null || label.isEmpty) continue;
      out.add(
        ShortcutCheatSheetEntry(
          id: action.id,
          scope: action.scope,
          descriptionKey: action.descriptionKey,
          keyCombination: label,
        ),
      );
    }
    return out;
  }
}
