import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/audio_quality_classifier.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/track_info/track_info_controller.dart';
import 'package:aestheticy/features/track_info/track_info_state.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';

class _ControlledTrackInfoEngine extends FakeAudioEngine {
  final _streamCtrl = StreamController<AudioStreamInfo?>.broadcast();
  AudioStreamInfo? _overrideStreamInfo;

  @override
  Stream<AudioStreamInfo?> get streamInfoStream => _streamCtrl.stream;

  @override
  AudioStreamInfo? get currentStreamInfo => _overrideStreamInfo;

  void emitStreamInfo(AudioStreamInfo? info) {
    _overrideStreamInfo = info;
    _streamCtrl.add(info);
  }

  @override
  Future<void> dispose() async {
    await _streamCtrl.close();
    await super.dispose();
  }
}

void main() {
  group('TrackInfoController unit tests', () {
    late _ControlledTrackInfoEngine engine;
    late PlaybackController playback;
    late EqStore eqStore;
    late EqController eqController;

    setUp(() async {
      engine = _ControlledTrackInfoEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      eqStore = EqStore();
      eqController = EqController(engine: engine, store: eqStore);
    });

    tearDown(() async {
      eqController.dispose();
      eqStore.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    test('no track state exposes empty metadata, unknown placeholders, and disables copyPath', () async {
      final copied = <String>[];
      final ctrl = TrackInfoController(
        playbackController: playback,
        eqController: eqController,
        clipboardWriter: (text) async => copied.add(text),
      );
      addTearDown(ctrl.dispose);

      final s = ctrl.state;
      expect(s.hasTrack, isFalse);
      expect(s.isMissingFile, isFalse);
      expect(s.canCopyPath, isFalse);
      expect(s.hasQualityBadge, isFalse);
      expect(s.qualityTier, AudioQualityTier.none);
      expect(s.losslessKind, TrackInfoLosslessKind.unknown);
      expect(s.badges, isEmpty);
      expect(s.format, isNull);
      expect(s.bitDepth, isNull);
      expect(s.sampleRateHz, isNull);
      expect(s.bitrateKbps, isNull);
      expect(s.channels, isNull);
      expect(s.fileSizeBytes, isNull);

      final unknownEn = AppStrings.t('signalPath.unknown', language: 'en');
      final unknownAr = AppStrings.t('signalPath.unknown', language: 'ar');
      expect(
        TrackInfoFormatters.formatSampleRate(
          s.sampleRateHz,
          unknown: unknownEn,
          arabicIndic: false,
        ),
        unknownEn,
      );
      expect(
        TrackInfoFormatters.formatFileSize(
          s.fileSizeBytes,
          unknown: unknownAr,
          arabicIndic: true,
        ),
        unknownAr,
      );
      expect(await ctrl.copyPath(), isFalse);
      expect(copied, isEmpty);
    });

    test('all fields present: hi-res FLAC with Track model sizeBytes, year, EQ on, and output device/mode', () async {
      const uri = r'D:\Music\Lena Marwan\Salt & Cedar\01 Slow Tide.flac';
      final modelTrack = Track(
        id: 1,
        path: uri,
        folderId: 1,
        title: 'Slow Tide',
        artist: 'Lena Marwan',
        album: 'Salt & Cedar',
        year: 2023,
        durationMs: 252000,
        mtimeMs: 0,
        sizeBytes: 40055603, // ~38.2 MB
        coverKey: 'cov_slow_tide',
        addedAt: DateTime.utc(2026, 1, 1),
      );

      engine.simulateDevices(const [
        AudioDevice.auto,
        AudioDevice(id: 'wasapi-1', name: 'Speakers (Realtek)'),
      ]);
      await engine.selectDevice('wasapi-1');
      await engine.setExclusiveMode(true);
      await eqController.applyPreset('vocal');
      await eqController.setEnabled(true);

      await playback.playQueue([
        const AudioSource(
          uri,
          extras: {
            'title': 'Slow Tide',
            'artist': 'Lena Marwan',
            'album': 'Salt & Cedar',
            'year': '2023',
            'coverKey': 'cov_slow_tide',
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

      final copied = <String>[];
      final ctrl = TrackInfoController(
        playbackController: playback,
        eqController: eqController,
        trackLookup: (path) => path == uri ? modelTrack : null,
        clipboardWriter: (text) async => copied.add(text),
      );
      addTearDown(ctrl.dispose);

      final s = ctrl.state;
      expect(s.hasTrack, isTrue);
      expect(s.isMissingFile, isFalse);
      expect(s.title, 'Slow Tide');
      expect(s.artist, 'Lena Marwan');
      expect(s.album, 'Salt & Cedar');
      expect(s.year, 2023);
      expect(s.coverKey, 'cov_slow_tide');
      expect(s.format, 'FLAC');
      expect(s.bitDepth, 24);
      expect(s.sampleRateHz, 96000);
      expect(s.bitrateKbps, 2304);
      expect(s.channels, 2);
      expect(s.fileSizeBytes, 40055603);
      expect(s.qualityTier, AudioQualityTier.hiRes);
      expect(s.losslessKind, TrackInfoLosslessKind.lossless);
      expect(s.badges, const [
        TrackInfoQualityBadgeKind.lossless,
        TrackInfoQualityBadgeKind.hiRes,
      ]);
      expect(s.hasActiveProcessing, isTrue);
      expect(s.eqEnabled, isTrue);
      expect(s.eqPresetId, 'vocal');
      expect(s.isSystemDefaultDevice, isFalse);
      expect(s.outputDeviceName, 'Speakers (Realtek)');
      expect(s.isExclusiveMode, isTrue);

      final eqStep = s.signalPathSteps
          .firstWhere((step) => step.kind == TrackInfoSignalStepKind.equalizer);
      expect(eqStep.changesSignal, isTrue);
      final outStep = s.signalPathSteps
          .firstWhere((step) => step.kind == TrackInfoSignalStepKind.output);
      expect(outStep.changesSignal, isFalse);
      expect(outStep.isExclusiveOutput, isTrue);

      // Copy path succeeds and passes exact URI
      expect(await ctrl.copyPath(), isTrue);
      expect(copied, [uri]);
    });

    test('classification matches AudioQualityClassifier across CD lossless, Hi-Res, DSD, lossy MP3, and unknown', () async {
      await playback.playQueue(const [
        AudioSource('C:/Music/test.audio', extras: {'title': 'Test'}),
      ]);
      final ctrl = TrackInfoController(playbackController: playback);
      addTearDown(ctrl.dispose);

      // CD Lossless (16-bit / 44.1 kHz FLAC)
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'flac',
          sampleRate: 44100,
          bitDepth: 16,
          channels: 2,
          isLossless: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.qualityTier, AudioQualityTier.lossless);
      expect(ctrl.state.losslessKind, TrackInfoLosslessKind.lossless);
      expect(ctrl.state.badges, const [TrackInfoQualityBadgeKind.lossless]);

      // DSD
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'dsd_lsbf',
          sampleRate: 2822400,
          channels: 2,
          isLossless: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.qualityTier, AudioQualityTier.dsd);
      expect(ctrl.state.losslessKind, TrackInfoLosslessKind.lossless);
      expect(ctrl.state.badges, const [TrackInfoQualityBadgeKind.dsd]);

      // Lossy MP3 decoded to 24/96 must still classify as none/lossy (never lossless!)
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'mp3',
          sampleRate: 96000,
          bitDepth: 24,
          bitrateKbps: 320,
          channels: 2,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.qualityTier, AudioQualityTier.none);
      expect(ctrl.state.losslessKind, TrackInfoLosslessKind.lossy);
      expect(ctrl.state.badges, const [TrackInfoQualityBadgeKind.lossy]);
      expect(ctrl.state.hasQualityBadge, isFalse);

      // Unknown / fake stream
      engine.emitStreamInfo(
        const AudioStreamInfo(codec: 'fake', container: 'fake'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.qualityTier, AudioQualityTier.none);
      expect(ctrl.state.losslessKind, TrackInfoLosslessKind.unknown);
      expect(ctrl.state.badges, isEmpty);
      expect(ctrl.state.format, isNull);
    });

    test('partial/absent stream fields remain null and format to AppStrings unknown placeholder', () async {
      await playback.playQueue(const [
        AudioSource('C:/Music/partial.ogg', extras: {'title': 'Partial'}),
      ]);
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'opus',
          sampleRate: 48000,
          // bitDepth, bitrateKbps, channels absent
        ),
      );

      final ctrl = TrackInfoController(playbackController: playback);
      addTearDown(ctrl.dispose);

      final s = ctrl.state;
      expect(s.format, 'OPUS');
      expect(s.sampleRateHz, 48000);
      expect(s.bitDepth, isNull);
      expect(s.bitrateKbps, isNull);
      expect(s.channels, isNull);
      expect(s.fileSizeBytes, isNull);

      final unknown = AppStrings.t('signalPath.unknown', language: 'en');
      expect(
        TrackInfoFormatters.formatBitDepth(
          s.bitDepth,
          pattern: AppStrings.t('trackInfo.bitDepthValue', language: 'en'),
          unknown: unknown,
          arabicIndic: false,
        ),
        unknown,
      );
      expect(
        TrackInfoFormatters.formatBitrate(
          s.bitrateKbps,
          unknown: unknown,
          arabicIndic: false,
        ),
        unknown,
      );
      expect(
        TrackInfoFormatters.formatChannels(
          s.channels,
          mono: AppStrings.t('trackInfo.channelsMono', language: 'en'),
          stereo: AppStrings.t('trackInfo.channelsStereo', language: 'en'),
          multiPattern: AppStrings.t('trackInfo.channelsMulti', language: 'en'),
          unknown: unknown,
          arabicIndic: false,
        ),
        unknown,
      );
      expect(
        TrackInfoFormatters.formatFileSize(
          s.fileSizeBytes,
          unknown: unknown,
          arabicIndic: false,
        ),
        unknown,
      );
    });

    test('missing file suppresses stream info and badges while keeping track metadata', () async {
      const uri = 'C:/Music/missing.flac';
      await playback.playQueue(const [
        AudioSource(
          uri,
          extras: {'title': 'Missing Song', 'artist': 'Ghost Artist'},
        ),
      ]);
      engine.emitStreamInfo(
        const AudioStreamInfo(
          codec: 'flac',
          sampleRate: 96000,
          bitDepth: 24,
          isLossless: true,
        ),
      );

      final ctrl = TrackInfoController(
        playbackController: playback,
        isTrackUnavailable: (path) => path == uri,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.state.hasTrack, isTrue);
      expect(ctrl.state.isMissingFile, isTrue);
      expect(ctrl.state.title, 'Missing Song');
      expect(ctrl.state.qualityTier, AudioQualityTier.none);
      expect(ctrl.state.format, isNull);
      expect(ctrl.state.bitDepth, isNull);
      expect(ctrl.state.sampleRateHz, isNull);
      expect(ctrl.state.badges, isEmpty);
    });

    test('missing file via fatal AudioErrorCode.fileNotFound marks isMissingFile', () async {
      await playback.playQueue(const [
        AudioSource('C:/Music/gone.flac', extras: {'title': 'Gone'}),
      ]);
      final ctrl = TrackInfoController(playbackController: playback);
      addTearDown(ctrl.dispose);

      engine.simulateError(
        const AudioError(
          code: AudioErrorCode.fileNotFound,
          message: 'Missing',
          isFatal: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.state.isMissingFile, isTrue);
      expect(ctrl.state.format, isNull);
    });

    test('ReplayGain active adds replayGain step and marks hasActiveProcessing', () async {
      await playback.playQueue(const [
        AudioSource('C:/Music/rg.flac', extras: {'title': 'RG Track'}),
      ]);
      await engine.setReplayGainMode(ReplayGainMode.album);
      await engine.setReplayGainPreamp(-2.5);

      final ctrl = TrackInfoController(
        playbackController: playback,
        eqController: eqController,
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.state.hasActiveProcessing, isTrue);
      expect(ctrl.state.eqEnabled, isFalse);
      expect(ctrl.state.replayGainMode, ReplayGainMode.album);
      expect(
        ctrl.state.signalPathSteps
            .any((s) => s.kind == TrackInfoSignalStepKind.replayGain),
        isTrue,
      );
    });

    test('formatters produce EN and Arabic-Indic formatted values accurately', () {
      final unknown = AppStrings.t('signalPath.unknown', language: 'ar');

      expect(
        TrackInfoFormatters.formatSampleRate(
          96000,
          unknown: unknown,
          arabicIndic: false,
        ),
        '96 kHz',
      );
      expect(
        TrackInfoFormatters.formatSampleRate(
          44100,
          unknown: unknown,
          arabicIndic: true,
        ),
        '٤٤.١ kHz',
      );
      expect(
        TrackInfoFormatters.formatBitrate(
          2304,
          unknown: unknown,
          arabicIndic: false,
        ),
        '2,304 kbps',
      );
      expect(
        TrackInfoFormatters.formatBitrate(
          2304,
          unknown: unknown,
          arabicIndic: true,
        ),
        '٢,٣٠٤ kbps',
      );
      expect(
        TrackInfoFormatters.formatFileSize(
          40055603,
          unknown: unknown,
          arabicIndic: false,
        ),
        '38.2 MB',
      );
      expect(
        TrackInfoFormatters.formatFileSize(
          40055603,
          unknown: unknown,
          arabicIndic: true,
        ),
        '٣٨.٢ MB',
      );
      expect(
        TrackInfoFormatters.formatChannels(
          1,
          mono: 'Mono',
          stereo: 'Stereo',
          multiPattern: '{count} ch',
          unknown: unknown,
          arabicIndic: false,
        ),
        'Mono',
      );
      expect(
        TrackInfoFormatters.formatChannels(
          6,
          mono: 'Mono',
          stereo: 'Stereo',
          multiPattern: '{count} ch',
          unknown: unknown,
          arabicIndic: true,
        ),
        '٦ ch',
      );
      expect(
        TrackInfoFormatters.formatPlayerBarChipLabel(
          const AudioStreamInfo(codec: 'flac', bitDepth: 24, sampleRate: 96000),
          tier: AudioQualityTier.hiRes,
          fallbackTierLabel: 'Hi-Res',
          arabicIndic: false,
        ),
        'FLAC 24/96',
      );
      expect(
        TrackInfoFormatters.formatPlayerBarChipLabel(
          const AudioStreamInfo(codec: 'flac', bitDepth: 24, sampleRate: 96000),
          tier: AudioQualityTier.hiRes,
          fallbackTierLabel: 'دقة عالية',
          arabicIndic: true,
        ),
        'FLAC ٢٤/٩٦',
      );
    });

    test('copyPath returns false and logs safely when clipboardWriter throws', () async {
      await playback.playQueue(const [
        AudioSource('C:/Music/fail.flac', extras: {'title': 'Fail'}),
      ]);
      final ctrl = TrackInfoController(
        playbackController: playback,
        clipboardWriter: (_) async => throw StateError('clipboard unavailable'),
      );
      addTearDown(ctrl.dispose);

      expect(await ctrl.copyPath(), isFalse);
    });
  });
}
