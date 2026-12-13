import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/ui/settings/shortcut_registry.dart';

void main() {
  group('ShortcutRegistry Unit Tests', () {
    test('all default customizable bindings are unique and pass validation', () {
      final seen = <ShortcutBinding, String>{};
      for (final action in ShortcutRegistry.actions) {
        if (!action.customizable) continue;
        final binding = action.defaultBinding;
        if (binding == null) continue;
        expect(
          ShortcutRegistry.validateBinding(binding).isValid,
          isTrue,
          reason: 'Default binding for ${action.id} must be valid',
        );
        expect(
          seen.containsKey(binding),
          isFalse,
          reason: 'Duplicate default binding $binding on ${action.id} and ${seen[binding]}',
        );
        seen[binding] = action.id;
      }
    });

    test('rejects all reserved combinations and bare modifiers', () {
      final reservedCases = <(ShortcutBinding, ShortcutReservedReason)>[
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.f4, alt: true),
          ShortcutReservedReason.altF4,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.keyK, meta: true),
          ShortcutReservedReason.windowsKey,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.metaLeft),
          ShortcutReservedReason.windowsKey,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.delete, control: true, alt: true),
          ShortcutReservedReason.ctrlAltDelete,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.tab),
          ShortcutReservedReason.tabNavigation,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.tab, shift: true),
          ShortcutReservedReason.tabNavigation,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.tab, alt: true),
          ShortcutReservedReason.altTab,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.controlLeft),
          ShortcutReservedReason.bareModifier,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.shiftLeft),
          ShortcutReservedReason.bareModifier,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.altLeft),
          ShortcutReservedReason.bareModifier,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.capsLock),
          ShortcutReservedReason.bareModifier,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.escape),
          ShortcutReservedReason.escapeKey,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.mediaPlayPause),
          ShortcutReservedReason.mediaKey,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.mediaTrackNext),
          ShortcutReservedReason.mediaKey,
        ),
        (
          ShortcutBinding(trigger: LogicalKeyboardKey.mediaTrackPrevious),
          ShortcutReservedReason.mediaKey,
        ),
      ];

      for (final (binding, expectedReason) in reservedCases) {
        final res = ShortcutRegistry.validateBinding(binding);
        expect(res.isValid, isFalse, reason: '$binding should be rejected');
        expect(res.reservedReason, equals(expectedReason));
      }
    });

    test('storage string round-trip normalizes and parses valid combinations', () {
      final binding = ShortcutBinding(
        trigger: LogicalKeyboardKey.keyP,
        control: true,
        shift: true,
      );
      final raw = binding.toStorageString();
      expect(raw, equals('Ctrl+Shift+KeyP'));
      expect(ShortcutBinding.tryParse(raw), equals(binding));
      expect(ShortcutBinding.tryParse('  '), isNull);
      expect(ShortcutBinding.tryParse('Ctrl+Ctrl+KeyP'), isNull);
      expect(ShortcutBinding.tryParse('Ctrl+UnknownKey'), isNull);
    });

    test('findConflict, withBinding reassign, withReset, and cheatSheetEntries', () {
      final defaults = ShortcutRegistry.defaults;
      final spaceBinding = defaults.bindingFor('playback.togglePause')!;

      final conflict = defaults.findConflict('volume.mute', spaceBinding);
      expect(conflict?.id, equals('playback.togglePause'));
      expect(defaults.findConflict('playback.togglePause', spaceBinding), isNull);

      // Reassign Space to volume.mute and clear playback.togglePause
      final reassignedMap = defaults.withBinding(
        'volume.mute',
        spaceBinding,
        clearActionId: 'playback.togglePause',
      );
      expect(reassignedMap, equals({
        'playback.togglePause': '',
        'volume.mute': 'Space',
      }));

      final updated = ShortcutRegistry.fromOverrides(reassignedMap, logWarnings: false);
      expect(updated.bindingFor('volume.mute'), equals(spaceBinding));
      expect(updated.bindingFor('playback.togglePause'), isNull);
      expect(updated.isSpacePlayPauseActive, isFalse);

      // Cheat sheet omits cleared playback.togglePause AND Space+Arrow chords,
      // and includes volume.mute with Space.
      final entries = updated.cheatSheetEntries();
      expect(entries.any((e) => e.id == 'playback.togglePause'), isFalse);
      expect(entries.any((e) => e.id == 'playback.chordNext'), isFalse);
      expect(entries.any((e) => e.id == 'playback.chordPrev'), isFalse);
      expect(
        entries.firstWhere((e) => e.id == 'volume.mute').keyCombination,
        equals('Space'),
      );

      // Reset playback.togglePause back to Space while clearing volume.mute
      final resetMap = updated.withReset(
        'playback.togglePause',
        clearActionId: 'volume.mute',
      );
      expect(resetMap, isEmpty);
    });

    test('sanitizeRawOverrides ignores bad types, unknown ids, reserved combos, and collisions with single log per error', () {
      final buffer = StringBuffer();
      final prevLogger = AppLogger.instance;
      AppLogger.instance = AppLogger(customSink: buffer);
      addTearDown(() => AppLogger.instance = prevLogger);

      expect(ShortcutRegistry.sanitizeRawOverrides('not-a-map'), isEmpty);

      final sanitized = ShortcutRegistry.sanitizeRawOverrides({
        'does.not.exist': 'KeyK',
        'media.next': 'KeyN',
        'navigation.dismiss': 'KeyQ',
        'playback.togglePause': 42,
        'playback.next': 'Alt+F4',
        'playback.prev': 'Tab',
        'volume.up': 'Win+KeyU',
        'volume.down': 'Ctrl+Alt+Delete',
        'search.quick': 'Bad+Token',
        // Collides with untouched default of playback.togglePause (Space):
        'volume.mute': 'Space',
        // Valid override:
        'view.fullScreen': 'Ctrl+Shift+F11',
      });

      expect(sanitized, equals({'view.fullScreen': 'Ctrl+Shift+F11'}));

      final shortcutLines = buffer
          .toString()
          .trim()
          .split('\n')
          .where((l) => l.contains('[Shortcuts]'))
          .toList();
      // 1 for 'not-a-map' + 10 invalid entries = 11 warnings total
      expect(shortcutLines, hasLength(11));
    });
  });
}
