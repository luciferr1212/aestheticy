import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/player_bar/player_bar_controller.dart';
import 'package:aestheticy/features/track_info/track_info_controller.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/player_bar/v2_player_bar.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import 'package:aestheticy/ui_v2/track_info/v2_track_info_popover.dart';

class _ControlledWidgetTrackInfoEngine extends FakeAudioEngine {
  final _streamCtrl = StreamController<AudioStreamInfo?>.broadcast();
  AudioStreamInfo? _overrideInfo;

  @override
  Stream<AudioStreamInfo?> get streamInfoStream => _streamCtrl.stream;

  @override
  AudioStreamInfo? get currentStreamInfo => _overrideInfo;

  void emitStreamInfo(AudioStreamInfo? info) {
    _overrideInfo = info;
    _streamCtrl.add(info);
  }

  @override
  Future<void> dispose() async {
    await _streamCtrl.close();
    await super.dispose();
  }
}

class _TrackInfoHostHarness extends StatefulWidget {
  final PlayerBarController playerBarController;
  final TrackInfoController trackInfoController;
  final SettingsStore settingsStore;
  final V2ThemeId themeId;
  final String language;
  final GlassQuality glassQuality;
  final bool initiallyOpen;
  final ValueChanged<String>? onCopyFeedback;

  const _TrackInfoHostHarness({
    required this.playerBarController,
    required this.trackInfoController,
    required this.settingsStore,
    this.themeId = V2ThemeId.defaultTheme,
    this.language = 'en',
    this.glassQuality = GlassQuality.light,
    this.initiallyOpen = false,
    this.onCopyFeedback,
  });

  @override
  State<_TrackInfoHostHarness> createState() => _TrackInfoHostHarnessState();
}

class _TrackInfoHostHarnessState extends State<_TrackInfoHostHarness> {
  final FocusNode _chipFocusNode = FocusNode(debugLabel: 'TestQualityChip');
  late bool _isOpen;

  @override
  void initState() {
    super.initState();
    _isOpen = widget.initiallyOpen;
  }

  @override
  void dispose() {
    _chipFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.language == 'ar';
    final theme = buildV2Theme(
      themeId: widget.themeId,
      language: widget.language,
      hue: widget.themeId.isDynamic
          ? V2DynamicThemeTokens.songSampleTealHue
          : null,
    );
    return SettingsScope(
      store: widget.settingsStore,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: GlassScope(
            controller: GlassController(
              quality: widget.glassQuality,
              reduceMotion: true,
            ),
            child: Scaffold(
              body: Stack(
                children: [
                  Align(
                    alignment: AlignmentDirectional.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(24.0),
                      child: V2PlayerBar(
                        controller: widget.playerBarController,
                        qualityChipFocusNode: _chipFocusNode,
                        onQualityTap: () => setState(() => _isOpen = !_isOpen),
                      ),
                    ),
                  ),
                  V2TrackInfoOverlay(
                    isOpen: _isOpen,
                    controller: widget.trackInfoController,
                    anchorFocusNode: _chipFocusNode,
                    onCopyFeedback: widget.onCopyFeedback,
                    onClose: () => setState(() => _isOpen = false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void main() {
  group('V2TrackInfoPopover & V2PlayerBar quality chip widget tests', () {
    late _ControlledWidgetTrackInfoEngine engine;
    late PlaybackController playback;
    late EqStore eqStore;
    late EqController eqController;
    late SettingsStore settingsStore;

    const sampleUri = r'D:\Music\Lena Marwan\Salt & Cedar\01 Slow Tide.flac';
    final sampleModel = Track(
      id: 1,
      path: sampleUri,
      folderId: 1,
      title: 'Slow Tide',
      artist: 'Lena Marwan',
      album: 'Salt & Cedar',
      year: 2023,
      durationMs: 252000,
      mtimeMs: 0,
      sizeBytes: 40055603,
      addedAt: DateTime.utc(2026, 1, 1),
    );

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      engine = _ControlledWidgetTrackInfoEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      eqStore = EqStore();
      eqController = EqController(engine: engine, store: eqStore);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(language: 'en'),
      );
    });

    tearDown(() async {
      settingsStore.dispose();
      eqController.dispose();
      eqStore.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    Future<void> seedHiResTrack() async {
      engine.simulateDevices(const [
        AudioDevice.auto,
        AudioDevice(id: 'speakers', name: 'Speakers (Realtek)'),
      ]);
      await engine.selectDevice('speakers');
      await engine.setExclusiveMode(true);
      await eqController.applyPreset('vocal');
      await eqController.setEnabled(true);
      await eqStore.flush();
      await playback.playQueue(const [
        AudioSource(
          sampleUri,
          extras: {
            'title': 'Slow Tide',
            'artist': 'Lena Marwan',
            'album': 'Salt & Cedar',
            'year': '2023',
          },
        ),
      ]);
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'flac',
          container: 'flac',
          sampleRate: 96000,
          bitDepth: 24,
          channels: 2,
          bitrateKbps: 2304,
          isLossless: true,
        ),
      );
    }

    testWidgets(
      'quality chip opens popover without triggering onOpenNowPlaying, shows all board rows, and copies path',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedHiResTrack();

        var nowPlayingOpens = 0;
        final copied = <String>[];
        final feedbacks = <String>[];

        final barCtrl = PlayerBarController(
          playbackController: playback,
          onOpenNowPlaying: () => nowPlayingOpens++,
        );
        final infoCtrl = TrackInfoController(
          playbackController: playback,
          eqController: eqController,
          trackLookup: (uri) => uri == sampleUri ? sampleModel : null,
          clipboardWriter: (text) async => copied.add(text),
        );
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        await tester.pumpWidget(
          _TrackInfoHostHarness(
            playerBarController: barCtrl,
            trackInfoController: infoCtrl,
            settingsStore: settingsStore,
            onCopyFeedback: feedbacks.add,
          ),
        );
        await tester.pump();

        // Quality chip displays FLAC 24/96 and tapping opens popover only
        expect(find.byKey(const Key('v2_player_quality_chip')), findsOneWidget);
        expect(find.text('FLAC 24/96'), findsOneWidget);
        expect(find.byKey(const Key('v2_track_info_popover')), findsNothing);

        await tester.tap(find.byKey(const Key('v2_player_quality_chip')));
        await tester.pumpAndSettle();

        expect(nowPlayingOpens, 0);
        expect(find.byKey(const Key('v2_track_info_popover')), findsOneWidget);

        // Badges & quality rows
        expect(
          find.byKey(const ValueKey('v2_track_info_badge_lossless')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('v2_track_info_badge_hiRes')),
          findsOneWidget,
        );
        expect(find.text('FLAC'), findsOneWidget);
        expect(find.text('24-bit'), findsOneWidget);
        expect(find.text('96 kHz'), findsOneWidget);
        expect(find.text('2,304 kbps'), findsOneWidget);
        expect(find.text('Stereo'), findsOneWidget);
        expect(find.text('38.2 MB'), findsOneWidget);

        // Signal path steps & verdict
        expect(
          find.byKey(const ValueKey('v2_track_info_step_source')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('v2_track_info_step_decoder')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('v2_track_info_step_equalizer')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('v2_track_info_step_output')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('v2_track_info_verdict')), findsOneWidget);
        expect(find.text('Exclusive · Speakers (Realtek)'), findsOneWidget);

        // Footer path + Copy path (and NO "Show in folder" button)
        expect(find.text(sampleUri), findsOneWidget);
        expect(find.text('Show in folder'), findsNothing);

        await tester.tap(find.byKey(const Key('v2_track_info_copy_path_button')));
        await tester.pump();
        expect(copied, [sampleUri]);
        expect(feedbacks, [AppStrings.t('signalPath.copied', language: 'en')]);
      },
    );

    testWidgets(
      'keyboard: Esc closes popover and restores focus to quality chip; Tab traverses Close -> Copy path; outside click closes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedHiResTrack();

        final barCtrl = PlayerBarController(playbackController: playback);
        final infoCtrl = TrackInfoController(
          playbackController: playback,
          eqController: eqController,
          trackLookup: (uri) => uri == sampleUri ? sampleModel : null,
          clipboardWriter: (_) async {},
        );
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        await tester.pumpWidget(
          _TrackInfoHostHarness(
            playerBarController: barCtrl,
            trackInfoController: infoCtrl,
            settingsStore: settingsStore,
          ),
        );
        await tester.pump();

        // Open via chip
        await tester.tap(find.byKey(const Key('v2_player_quality_chip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsOneWidget);

        // Close button starts focused; Tab moves focus to Copy path button
        final closeNode = Focus.of(
          tester.element(find.byKey(const Key('v2_track_info_close_button'))),
        );
        expect(closeNode.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final copyNode = Focus.of(
          tester.element(find.byKey(const Key('v2_track_info_copy_path_button'))),
        );
        expect(copyNode.hasFocus, isTrue);

        // Esc closes popover and returns focus to quality chip
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsNothing);

        final chipFocus = FocusManager.instance.primaryFocus;
        expect(chipFocus?.debugLabel, 'TestQualityChip');

        // Re-open and verify outside click closes
        await tester.tap(find.byKey(const Key('v2_player_quality_chip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsOneWidget);

        await tester.tapAt(const Offset(1350, 100));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsNothing);
      },
    );

    testWidgets(
      'RTL mirrors anchor & formats numbers with Arabic-Indic digits while keeping path LTR',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedHiResTrack();
        final arStore = SettingsStore(
          initialSettings: const AppSettings(
            language: 'ar',
            arabicNumerals: true,
          ),
        );
        addTearDown(arStore.dispose);

        final barCtrl = PlayerBarController(playbackController: playback);
        final infoCtrl = TrackInfoController(
          playbackController: playback,
          eqController: eqController,
          trackLookup: (uri) => uri == sampleUri ? sampleModel : null,
        );
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        await tester.pumpWidget(
          _TrackInfoHostHarness(
            playerBarController: barCtrl,
            trackInfoController: infoCtrl,
            settingsStore: arStore,
            language: 'ar',
            initiallyOpen: true,
          ),
        );
        await tester.pumpAndSettle();

        // Popover is mirrored toward the right half of the 1440px viewport in RTL
        final rect =
            tester.getRect(find.byKey(const Key('v2_track_info_popover')));
        expect(rect.center.dx, greaterThan(720.0));

        // Arabic-Indic formatted numbers appear in rows & chip
        expect(find.text('FLAC ٢٤/٩٦'), findsOneWidget);
        expect(find.text('٩٦ kHz'), findsOneWidget);
        expect(find.text('٢,٣٠٤ kbps'), findsOneWidget);
        expect(find.text('٣٨.٢ MB'), findsOneWidget);

        // Path stays strictly LTR
        final pathDir = Directionality.of(
          tester.element(find.byKey(const Key('v2_track_info_path'))),
        );
        expect(pathDir, TextDirection.ltr);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'empty/no-track and missing-file states render unknown placeholders cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final barCtrl = PlayerBarController(playbackController: playback);
        final infoCtrl = TrackInfoController(playbackController: playback);
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        await tester.pumpWidget(
          _TrackInfoHostHarness(
            playerBarController: barCtrl,
            trackInfoController: infoCtrl,
            settingsStore: settingsStore,
            initiallyOpen: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(AppStrings.t('player.noTrack', language: 'en')),
          findsWidgets,
        );
        expect(
          find.text(AppStrings.t('signalPath.unknown', language: 'en')),
          findsNWidgets(6),
        );
        expect(
          find.byKey(const Key('v2_track_info_copy_path_button')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'popover uses at most one BackdropFilter under GlassQuality.full and renders cleanly across all 5 themes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedHiResTrack();
        final barCtrl = PlayerBarController(playbackController: playback);
        final infoCtrl = TrackInfoController(
          playbackController: playback,
          eqController: eqController,
          trackLookup: (uri) => uri == sampleUri ? sampleModel : null,
        );
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        for (final themeId in V2ThemeId.values) {
          GlassBlurBudget.instance.resetForTesting();
          await tester.pumpWidget(
            _TrackInfoHostHarness(
              playerBarController: barCtrl,
              trackInfoController: infoCtrl,
              settingsStore: settingsStore,
              themeId: themeId,
              glassQuality: GlassQuality.full,
              initiallyOpen: true,
            ),
          );
          await tester.pump();

          final popoverBlurs = tester
              .widgetList(
                find.descendant(
                  of: find.byKey(const Key('v2_track_info_popover')),
                  matching: find.byType(BackdropFilter),
                ),
              )
              .length;
          expect(
            popoverBlurs,
            lessThanOrEqualTo(1),
            reason: 'Expected <= 1 BackdropFilter in popover for $themeId',
          );
          expect(tester.takeException(), isNull, reason: 'Theme $themeId failed');
        }
      },
    );

    testWidgets(
      'no overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN and AR',
      (tester) async {
        const sizes = [
          Size(1000, 600),
          Size(1280, 720),
          Size(1440, 900),
          Size(1920, 1080),
        ];
        const languages = ['en', 'ar'];

        await seedHiResTrack();
        final barCtrl = PlayerBarController(playbackController: playback);
        final infoCtrl = TrackInfoController(
          playbackController: playback,
          eqController: eqController,
          trackLookup: (uri) => uri == sampleUri ? sampleModel : null,
        );
        addTearDown(() {
          barCtrl.dispose();
          infoCtrl.dispose();
        });

        for (final lang in languages) {
          final store = SettingsStore(
            initialSettings: AppSettings(
              language: lang,
              arabicNumerals: lang == 'ar',
            ),
          );
          addTearDown(store.dispose);

          for (final size in sizes) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              _TrackInfoHostHarness(
                playerBarController: barCtrl,
                trackInfoController: infoCtrl,
                settingsStore: store,
                language: lang,
                initiallyOpen: true,
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow at $size ($lang)',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'V2ShellGallery wires player bar quality chip to open and close Track info popover',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: V2ShellGallery(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('v2_player_quality_chip')), findsOneWidget);
        expect(find.byKey(const Key('v2_track_info_popover')), findsNothing);

        await tester.tap(find.byKey(const Key('v2_player_quality_chip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_info_popover')), findsNothing);
      },
    );
  });
}
