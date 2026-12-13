import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/ui/settings/app_shortcuts.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/shortcut_registry.dart';
import 'package:aestheticy/ui/shell/global_playback_keys.dart';

void main() {
  group('Shortcut Characterization (Today Baseline)', () {
    test('records every kAppShortcuts entry: id, keyCombination, scope, allowRepeat', () {
      final recorded = kAppShortcuts
          .map(
            (s) => (
              s.id,
              s.keyCombination,
              s.scope,
              s.allowRepeat,
              s.descriptionKey,
            ),
          )
          .toList();

      expect(recorded, equals([
        (AppShortcutId.playPause, 'Space', AppShortcutScope.global, false, 'shortcuts.playPause'),
        (AppShortcutId.back, 'Esc', AppShortcutScope.nowPlaying, false, 'shortcuts.back'),
        (AppShortcutId.seekBackward, '←', AppShortcutScope.global, true, 'shortcuts.seekBackward'),
        (AppShortcutId.seekForward, '→', AppShortcutScope.global, true, 'shortcuts.seekForward'),
        (AppShortcutId.chordNext, 'Space + →', AppShortcutScope.global, false, 'shortcuts.chordNext'),
        (AppShortcutId.chordPrevious, 'Space + ←', AppShortcutScope.global, false, 'shortcuts.chordPrevious'),
        (AppShortcutId.gallery, 'Ctrl + Shift + G', AppShortcutScope.global, false, 'shortcuts.gallery'),
        (AppShortcutId.quickSearch, 'Ctrl + K', AppShortcutScope.global, false, 'shortcuts.quickSearch'),
        (AppShortcutId.mediaPlayPause, 'Media Play/Pause', AppShortcutScope.global, false, 'shortcuts.mediaPlayPause'),
        (AppShortcutId.mediaNext, 'Media Next', AppShortcutScope.global, false, 'shortcuts.mediaNext'),
        (AppShortcutId.mediaPrevious, 'Media Previous', AppShortcutScope.global, false, 'shortcuts.mediaPrevious'),
        (AppShortcutId.nextTrack, 'Ctrl + Right', AppShortcutScope.global, false, 'shortcuts.nextTrack'),
        (AppShortcutId.previousTrack, 'Ctrl + Left', AppShortcutScope.global, false, 'shortcuts.previousTrack'),
        (AppShortcutId.volumeUp, 'Ctrl + Up', AppShortcutScope.global, true, 'shortcuts.volumeUp'),
        (AppShortcutId.volumeDown, 'Ctrl + Down', AppShortcutScope.global, true, 'shortcuts.volumeDown'),
        (AppShortcutId.overlayVolumeUp, '↑', AppShortcutScope.fullScreenAndMini, true, 'shortcuts.volumeUp'),
        (AppShortcutId.overlayVolumeDown, '↓', AppShortcutScope.fullScreenAndMini, true, 'shortcuts.volumeDown'),
        (AppShortcutId.miniPlayer, 'Ctrl + M', AppShortcutScope.global, false, 'shortcuts.miniPlayer'),
        (AppShortcutId.toggleFullScreen, 'F11', AppShortcutScope.global, false, 'shortcuts.toggleFullScreen'),
        (AppShortcutId.toggleQueuePanel, 'Ctrl + Shift + Q', AppShortcutScope.global, false, 'shortcuts.toggleQueuePanel'),
        (AppShortcutId.toggleLyricsPanel, 'Ctrl + Shift + L', AppShortcutScope.global, false, 'shortcuts.toggleLyricsPanel'),
        (AppShortcutId.stopAfterCurrent, 'Ctrl + Shift + S', AppShortcutScope.global, false, 'shortcuts.stopAfterCurrent'),
        (AppShortcutId.shortcutsHelp, '?', AppShortcutScope.global, false, 'shortcuts.help'),
        (AppShortcutId.shortcutsHelpCtrl, 'Ctrl + /', AppShortcutScope.global, false, 'shortcuts.help'),
        (AppShortcutId.queueMoveUp, 'Alt + Up', AppShortcutScope.queue, false, 'shortcuts.queueMoveUp'),
        (AppShortcutId.queueMoveDown, 'Alt + Down', AppShortcutScope.queue, false, 'shortcuts.queueMoveDown'),
      ]));
    });

    testWidgets('matchesShortcut accepts today default key events', (tester) async {
      Future<void> expectMatch(
        AppShortcutId id,
        LogicalKeyboardKey trigger, {
        List<LogicalKeyboardKey> modifiers = const [],
      }) async {
        var matched = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Focus(
              autofocus: true,
              onKeyEvent: (_, event) {
                if (matchesShortcut(event, id)) {
                  matched = true;
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pump();
        for (final mod in modifiers) {
          await tester.sendKeyDownEvent(mod);
        }
        await tester.sendKeyEvent(trigger);
        for (final mod in modifiers.reversed) {
          await tester.sendKeyUpEvent(mod);
        }
        await tester.pump();
        expect(matched, isTrue, reason: 'Expected $id to match $modifiers + $trigger');
      }

      await expectMatch(AppShortcutId.playPause, LogicalKeyboardKey.space);
      await expectMatch(AppShortcutId.back, LogicalKeyboardKey.escape);
      await expectMatch(AppShortcutId.seekBackward, LogicalKeyboardKey.arrowLeft);
      await expectMatch(AppShortcutId.seekForward, LogicalKeyboardKey.arrowRight);
      await expectMatch(
        AppShortcutId.gallery,
        LogicalKeyboardKey.keyG,
        modifiers: [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
      );
      await expectMatch(
        AppShortcutId.quickSearch,
        LogicalKeyboardKey.keyK,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(AppShortcutId.mediaPlayPause, LogicalKeyboardKey.mediaPlayPause);
      await expectMatch(AppShortcutId.mediaNext, LogicalKeyboardKey.mediaTrackNext);
      await expectMatch(AppShortcutId.mediaPrevious, LogicalKeyboardKey.mediaTrackPrevious);
      await expectMatch(
        AppShortcutId.nextTrack,
        LogicalKeyboardKey.arrowRight,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(
        AppShortcutId.previousTrack,
        LogicalKeyboardKey.arrowLeft,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(
        AppShortcutId.volumeUp,
        LogicalKeyboardKey.arrowUp,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(
        AppShortcutId.volumeDown,
        LogicalKeyboardKey.arrowDown,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(AppShortcutId.overlayVolumeUp, LogicalKeyboardKey.arrowUp);
      await expectMatch(AppShortcutId.overlayVolumeDown, LogicalKeyboardKey.arrowDown);
      await expectMatch(
        AppShortcutId.miniPlayer,
        LogicalKeyboardKey.keyM,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(AppShortcutId.toggleFullScreen, LogicalKeyboardKey.f11);
      await expectMatch(
        AppShortcutId.toggleQueuePanel,
        LogicalKeyboardKey.keyQ,
        modifiers: [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
      );
      await expectMatch(
        AppShortcutId.toggleLyricsPanel,
        LogicalKeyboardKey.keyL,
        modifiers: [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
      );
      await expectMatch(
        AppShortcutId.stopAfterCurrent,
        LogicalKeyboardKey.keyS,
        modifiers: [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft],
      );
      await expectMatch(
        AppShortcutId.shortcutsHelp,
        LogicalKeyboardKey.slash,
        modifiers: [LogicalKeyboardKey.shiftLeft],
      );
      expect(
        matchesShortcut(
          const KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.slash,
            logicalKey: LogicalKeyboardKey.question,
            timeStamp: Duration.zero,
          ),
          AppShortcutId.shortcutsHelp,
        ),
        isTrue,
      );
      await expectMatch(
        AppShortcutId.shortcutsHelpCtrl,
        LogicalKeyboardKey.slash,
        modifiers: [LogicalKeyboardKey.controlLeft],
      );
      await expectMatch(
        AppShortcutId.queueMoveUp,
        LogicalKeyboardKey.arrowUp,
        modifiers: [LogicalKeyboardKey.altLeft],
      );
      await expectMatch(
        AppShortcutId.queueMoveDown,
        LogicalKeyboardKey.arrowDown,
        modifiers: [LogicalKeyboardKey.altLeft],
      );
    });

    testWidgets('GlobalPlaybackKeysHandler handles Alt+ArrowLeft and Alt+ArrowRight navigation',
        (tester) async {
      final engine = FakeAudioEngine();
      await engine.init();
      final controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      final settingsStore = SettingsStore();
      var backCalls = 0;
      var forwardCalls = 0;
      final handler = GlobalPlaybackKeysHandler(
        controller: controller,
        engine: engine,
        settingsStore: settingsStore,
        volumeHudProvider: () => null,
        isInFullScreenOrMini: () => false,
        onNavigateBack: () => backCalls++,
        onNavigateForward: () => forwardCalls++,
      );
      addTearDown(() async {
        handler.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Focus(
            autofocus: true,
            onKeyEvent: handler.handleKeyEvent,
            child: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(backCalls, 1);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(forwardCalls, 1);
    });

    test('ShortcutRegistry.defaults reproduces every recorded kAppShortcuts binding exactly', () {
      final defaults = ShortcutRegistry.defaults;

      for (final legacyItem in kAppShortcuts) {
        final def = defaults.actionByLegacyId(legacyItem.id);
        expect(def.scope, equals(legacyItem.scope), reason: '${legacyItem.id}');
        expect(
          defaults.displayLabelFor(def.id),
          equals(legacyItem.keyCombination),
          reason: '${legacyItem.id} label mismatch',
        );
        expect(
          def.descriptionKey,
          equals(legacyItem.descriptionKey),
          reason: '${legacyItem.id} descriptionKey mismatch',
        );
        if (legacyItem.allowRepeat) {
          expect(def.allowRepeat, isTrue, reason: '${legacyItem.id} allowRepeat');
        }
        if (def.defaultBinding != null && legacyItem.activator is SingleActivator) {
          final expectedAct = legacyItem.activator as SingleActivator;
          final actualAct = def.defaultBinding!.toActivator();
          expect(actualAct.trigger, equals(expectedAct.trigger), reason: '${legacyItem.id}');
          expect(actualAct.control, equals(expectedAct.control), reason: '${legacyItem.id}');
          expect(actualAct.shift, equals(expectedAct.shift), reason: '${legacyItem.id}');
          expect(actualAct.alt, equals(expectedAct.alt), reason: '${legacyItem.id}');
          expect(actualAct.meta, equals(expectedAct.meta), reason: '${legacyItem.id}');
        }
      }

      // Navigation defaults match GlobalPlaybackKeysHandler Alt+Left / Alt+Right
      expect(defaults.displayLabelFor('navigation.back'), equals('Alt + Left'));
      expect(defaults.displayLabelFor('navigation.forward'), equals('Alt + Right'));
      // Mute starts unbound by default so no existing key is stolen
      expect(defaults.bindingFor('volume.mute'), isNull);
    });
  });
}
