import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/now_playing/widgets/audio_quality_badge.dart';
import 'package:aestheticy/ui/now_playing/widgets/now_playing_controls.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/bottom_now_playing_bar.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

class _ControlledStreamInfoEngine extends FakeAudioEngine {
  final _ctrl = StreamController<AudioStreamInfo?>.broadcast();
  AudioStreamInfo? _overrideInfo;

  @override
  Stream<AudioStreamInfo?> get streamInfoStream => _ctrl.stream;

  @override
  AudioStreamInfo? get currentStreamInfo => _overrideInfo;

  void emitInfo(AudioStreamInfo? info) {
    _overrideInfo = info;
    _ctrl.add(info);
  }

  @override
  Future<void> dispose() async {
    await _ctrl.close();
    await super.dispose();
  }
}

void main() {
  const sampleTrack = AudioSource(
    'file:///music/hi_res.flac',
    extras: {'title': 'Clarity', 'artist': 'Artist', 'album': 'Album'},
  );

  group('AudioQualityBadge & BottomNowPlayingBar integration', () {
    testWidgets(
      'AudioQualityBadge renders Lossless, Hi-Res, DSD with localized tooltips in English and Arabic RTL',
      (tester) async {
        final enStore = SettingsStore(
          initialSettings: const AppSettings(language: 'en'),
        );
        addTearDown(enStore.dispose);

        await tester.pumpWidget(
          SettingsScope(
            store: enStore,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const Scaffold(
                body: Row(
                  children: [
                    AudioQualityBadge(
                      streamInfo: AudioStreamInfo(
                        codec: 'flac',
                        sampleRate: 44100,
                        bitDepth: 16,
                      ),
                    ),
                    AudioQualityBadge(
                      streamInfo: AudioStreamInfo(
                        codec: 'flac',
                        sampleRate: 96000,
                        bitDepth: 24,
                      ),
                    ),
                    AudioQualityBadge(
                      streamInfo: AudioStreamInfo(
                        codec: 'dsd_lsbf',
                        sampleRate: 2822400,
                      ),
                    ),
                    AudioQualityBadge(
                      streamInfo: AudioStreamInfo(
                        codec: 'mp3',
                        sampleRate: 44100,
                        bitDepth: 32,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Lossless'), findsOneWidget);
        expect(find.text('Hi-Res'), findsOneWidget);
        expect(find.text('DSD'), findsOneWidget);
        expect(find.byType(Tooltip), findsNWidgets(3));

        final hiResTooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('Hi-Res'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(
          hiResTooltip.message,
          contains('High-resolution lossless audio'),
        );
        expect(hiResTooltip.message, contains('FLAC'));
        expect(hiResTooltip.message, contains('96 kHz'));

        // Switch to Arabic RTL with Arabic-Indic digits
        final arStore = SettingsStore(
          initialSettings: const AppSettings(
            language: 'ar',
            arabicNumerals: true,
          ),
        );
        addTearDown(arStore.dispose);

        await tester.pumpWidget(
          SettingsScope(
            store: arStore,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: Row(
                    children: [
                      AudioQualityBadge(
                        streamInfo: AudioStreamInfo(
                          codec: 'flac',
                          sampleRate: 44100,
                          bitDepth: 16,
                        ),
                      ),
                      AudioQualityBadge(
                        streamInfo: AudioStreamInfo(
                          codec: 'flac',
                          sampleRate: 96000,
                          bitDepth: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('بدون فقدان'), findsOneWidget);
        expect(find.text('دقة عالية'), findsOneWidget);
        final arTooltip = tester.widget<Tooltip>(
          find.ancestor(
            of: find.text('دقة عالية'),
            matching: find.byType(Tooltip),
          ),
        );
        expect(arTooltip.message, contains('٩٦'));
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'BottomNowPlayingBar shows badge on wide widths, hides on narrow widths without overflow or TrackInfo rebuilds',
      (tester) async {
        final engine = _ControlledStreamInfoEngine();
        await engine.init();
        final controller = PlaybackController(
          engine: engine,
          queue: PlaybackQueue(),
        );
        await controller.init();
        await controller.playQueue([sampleTrack]);
        engine.emitInfo(
          const AudioStreamInfo(
            codec: 'flac',
            sampleRate: 96000,
            bitDepth: 24,
            isLossless: true,
          ),
        );

        final settingsStore = SettingsStore(
          initialSettings: const AppSettings(reduceMotion: true),
        );
        final glassController = GlassController();
        settingsStore.bindGlassController(glassController);

        addTearDown(() async {
          settingsStore.dispose();
          await controller.dispose();
          await engine.dispose();
        });

        int trackInfoBuilds = 0;

        Future<void> pumpWidth(double width) async {
          tester.view.physicalSize = Size(width, 200);
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            SettingsScope(
              store: settingsStore,
              child: GlassScope(
                controller: glassController,
                child: MaterialApp(
                  theme: buildAppTheme(),
                  home: Scaffold(
                    body: BottomNowPlayingBar(
                      controller: controller,
                      settingsStore: settingsStore,
                      onTrackInfoBuild: () => trackInfoBuilds++,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
        }

        addTearDown(tester.view.resetPhysicalSize);

        await pumpWidth(1200);
        expect(
          find.byKey(const Key('audio_quality_badge_hiRes')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Emit seek/stream updates and ensure BottomBarTrackInfo does not rebuild.
        final baselineBuilds = trackInfoBuilds;
        await controller.seek(const Duration(seconds: 12));
        engine.emitInfo(
          const AudioStreamInfo(
            codec: 'dsf',
            sampleRate: 2822400,
            isLossless: true,
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('audio_quality_badge_dsd')),
          findsOneWidget,
        );
        expect(trackInfoBuilds, baselineBuilds);

        // Narrow width hides badge cleanly with zero overflow.
        await pumpWidth(600);
        expect(
          find.byKey(const Key('audio_quality_badge_dsd')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'NowPlayingStreamInfoPill handles narrow width in RTL without overflow',
      (tester) async {
        final engine = _ControlledStreamInfoEngine();
        await engine.init();
        final settingsStore = SettingsStore(
          initialSettings: const AppSettings(language: 'ar'),
        );
        addTearDown(() async {
          settingsStore.dispose();
          await engine.dispose();
        });

        await tester.pumpWidget(
          SettingsScope(
            store: settingsStore,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SizedBox(
                    width: 240,
                    child: NowPlayingStreamInfoPill(engine: engine),
                  ),
                ),
              ),
            ),
          ),
        );
        engine.emitInfo(
          const AudioStreamInfo(
            codec: 'flac',
            sampleRate: 192000,
            bitDepth: 24,
            channels: 2,
            bitrateKbps: 4608,
            isLossless: true,
          ),
        );
        await tester.pump();

        expect(find.text('دقة عالية'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });
}
