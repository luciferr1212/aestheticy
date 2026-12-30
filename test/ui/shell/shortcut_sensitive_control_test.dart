import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/ui/common/shortcut_sensitive_control.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/global_playback_keys.dart';

class _CustomShortcutSensitiveButton extends StatelessWidget
    implements ShortcutSensitiveControl {
  final FocusNode focusNode;
  final VoidCallback onPressed;

  const _CustomShortcutSensitiveButton({
    required this.focusNode,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      child: GestureDetector(
        onTap: onPressed,
        child: const SizedBox(width: 48, height: 32, child: Text('Custom')),
      ),
    );
  }
}

void main() {
  testWidgets(
    'custom widget implementing ShortcutSensitiveControl blocks bare Space',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final engine = FakeAudioEngine();
      await engine.init();
      final queue = PlaybackQueue();
      final controller = PlaybackController(engine: engine, queue: queue);
      await controller.init();
      final settingsStore = SettingsStore(
        initialSettings: const AppSettings(language: 'en'),
      );
      final handler = GlobalPlaybackKeysHandler(
        controller: controller,
        engine: engine,
        settingsStore: settingsStore,
        volumeHudProvider: () => null,
        isInFullScreenOrMini: () => false,
      );
      final buttonFocus = FocusNode();
      final plainFocus = FocusNode();

      addTearDown(() async {
        handler.dispose();
        buttonFocus.dispose();
        plainFocus.dispose();
        settingsStore.dispose();
        await controller.dispose();
        await engine.dispose();
      });

      await controller.playQueue([
        const AudioSource(
          'file:///music/1.mp3',
          extras: {'durationMs': '30000'},
        ),
      ]);
      expect(controller.currentState, PlaybackState.playing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Focus(
              onKeyEvent: handler.handleKeyEvent,
              child: Column(
                children: [
                  _CustomShortcutSensitiveButton(
                    focusNode: buttonFocus,
                    onPressed: () {},
                  ),
                  Focus(
                    focusNode: plainFocus,
                    child: const SizedBox(width: 48, height: 32),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Focusing the custom ShortcutSensitiveControl blocks bare Space.
      buttonFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.currentState, PlaybackState.playing);

      // 2. Focusing a plain non-marker widget allows bare Space to pause.
      plainFocus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.currentState, PlaybackState.paused);
    },
  );
}
