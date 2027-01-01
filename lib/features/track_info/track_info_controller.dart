import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../audio/audio_models.dart';
import '../../audio/audio_quality_classifier.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../library/models.dart';
import '../../ui/audio_panels/eq_controller.dart';
import 'track_info_state.dart';

/// Optional in-memory lookup resolving a library [Track] for a URI without disk I/O.
typedef TrackInfoLookup = Track? Function(String uri);

/// Injectable clipboard writer so [TrackInfoController] stays pure and testable.
typedef TrackInfoClipboardWriter = Future<void> Function(String text);

/// UI-agnostic read-only view-model controller for the `ui_v2` Track info
/// popover (`lib/ui_v2/track_info/`).
///
/// Composes existing data strictly from [PlaybackController], its `AudioEngine`,
/// optional [EqController], and optional in-memory [trackLookup] (`Track` model).
/// Never performs filesystem reads, tag scanning, or writes to user audio files.
class TrackInfoController extends ChangeNotifier {
  static const Set<String> _lossyCodecs = {
    'mp3',
    'mp2',
    'mp1',
    'aac',
    'mp4a',
    'm4a',
    'opus',
    'vorbis',
    'ogg',
    'wma',
    'wmav1',
    'wmav2',
    'wmapro',
    'ac3',
    'eac3',
    'dts',
    'dca',
    'amr',
    'amr_nb',
    'amr_wb',
    'speex',
    'sbc',
    'g722',
    'g726',
  };

  /// Core playback coordinator.
  final PlaybackController playbackController;

  /// Optional equalizer controller for live preset / enabled status.
  final EqController? eqController;

  /// Optional in-memory track lookup (e.g. from `LibraryDataCache`) supplying
  /// model fields like `sizeBytes` and `year` without any disk I/O.
  final TrackInfoLookup? trackLookup;

  /// Optional predicate indicating whether a track URI is currently unavailable.
  final bool Function(String uri)? isTrackUnavailable;

  /// Optional clipboard writer invoked by [copyPath].
  final TrackInfoClipboardWriter? clipboardWriter;

  /// Decoder engine label matching legacy `signal_path_model.dart`.
  final String decoderEngineName;

  final List<StreamSubscription<Object?>> _subs = [];
  late TrackInfoState _state;
  AudioError? _lastError;
  bool _disposed = false;

  /// Creates a [TrackInfoController].
  TrackInfoController({
    required this.playbackController,
    this.eqController,
    this.trackLookup,
    this.isTrackUnavailable,
    this.clipboardWriter,
    this.decoderEngineName = 'libmpv',
  }) {
    _state = _buildState();
    _subscribe();
  }

  /// Current read-only snapshot of Track info and Signal Path state.
  TrackInfoState get state => _state;

  void _subscribe() {
    final engine = playbackController.engine;

    _subs.add(playbackController.currentStream.listen((nextSource) {
      if (nextSource != null) {
        _lastError = null;
      }
      _recompute();
    }));
    _subs.add(playbackController.stateStream.listen((nextState) {
      if (nextState == PlaybackState.playing ||
          nextState == PlaybackState.loading) {
        _lastError = null;
      }
      _recompute();
    }));
    _subs.add(playbackController.errorStream.listen((err) {
      if (err.isFatal) {
        _lastError = err;
        _recompute();
      }
    }));
    _subs.add(engine.streamInfoStream.listen((_) => _recompute()));
    _subs.add(engine.devicesStream.listen((_) => _recompute()));
    _subs.add(engine.errorStream.listen((err) {
      if (err.isFatal) {
        _lastError = err;
        _recompute();
      }
    }));

    eqController?.addListener(_recompute);
  }

  /// Recomputes the view-model from the latest engine/controller properties
  /// (useful when properties without dedicated streams such as exclusive mode
  /// or ReplayGain change).
  void refresh() {
    _recompute();
  }

  /// Copies the current track URI/path via [clipboardWriter] when available.
  ///
  /// Returns `true` if a path was copied, `false` otherwise.
  Future<bool> copyPath() async {
    if (_disposed || !_state.canCopyPath) return false;
    final writer = clipboardWriter;
    final uri = _state.trackUri;
    if (writer == null || uri == null || uri.trim().isEmpty) return false;
    try {
      await writer(uri);
      return true;
    } catch (e, st) {
      AppLogger.instance.warn(
        'TrackInfoController',
        'copyPath failed: ${e.runtimeType}',
        e,
        st,
      );
      return false;
    }
  }

  void _recompute() {
    if (_disposed) return;
    _state = _buildState();
    notifyListeners();
  }

  TrackInfoState _buildState() {
    final current = playbackController.queue.current;
    final hasTrack = current != null;
    final uri = current?.uri;
    final extras = current?.extras;
    final engine = playbackController.engine;
    final capabilities = engine.capabilities;

    final Track? modelTrack =
        (hasTrack && uri != null) ? trackLookup?.call(uri) : null;

    final isMissingFromProvider =
        hasTrack && uri != null && (isTrackUnavailable?.call(uri) ?? false);
    final isMissingFromError = _lastError?.code == AudioErrorCode.fileNotFound;
    final isMissingFile = isMissingFromProvider || isMissingFromError;

    final title = _cleanString(extras?['title']) ?? _cleanString(modelTrack?.title);
    final artist =
        _cleanString(extras?['artist']) ?? _cleanString(modelTrack?.artist);
    final album = _cleanString(extras?['album']) ?? _cleanString(modelTrack?.album);
    final coverKey =
        _cleanString(extras?['coverKey']) ?? _cleanString(modelTrack?.coverKey);

    final int? year = _parsePositiveInt(extras?['year']) ??
        (modelTrack?.year != null && modelTrack!.year! > 0
            ? modelTrack.year
            : null);

    final int? fileSizeBytes = (modelTrack != null && modelTrack.sizeBytes > 0)
        ? modelTrack.sizeBytes
        : _parsePositiveInt(extras?['sizeBytes']);

    // Do not expose stale engine stream info when no track is loaded or file is missing.
    final AudioStreamInfo? streamInfo =
        (hasTrack && !isMissingFile) ? engine.currentStreamInfo : null;

    final qualityTier = AudioQualityClassifier.classifyStreamInfo(streamInfo);
    final losslessKind = _classifyLosslessKind(streamInfo, qualityTier);
    final badges = _buildBadges(qualityTier, losslessKind);

    final format = _resolveFormat(streamInfo);
    final bitDepth =
        (streamInfo?.bitDepth != null && streamInfo!.bitDepth! > 0)
            ? streamInfo.bitDepth
            : null;
    final sampleRateHz =
        (streamInfo?.sampleRate != null && streamInfo!.sampleRate! > 0)
            ? streamInfo.sampleRate
            : null;
    final bitrateKbps = (streamInfo?.bitrateKbps != null &&
            streamInfo!.bitrateKbps! > 0 &&
            streamInfo.bitrateKbps!.isFinite)
        ? streamInfo.bitrateKbps
        : null;
    final channels =
        (streamInfo?.channels != null && streamInfo!.channels! > 0)
            ? streamInfo.channels
            : null;

    // Processing stage: read live EQ + ReplayGain state from existing controllers.
    final eqEnabled =
        capabilities.equalizer && (eqController?.enabled ?? engine.isEqEnabled);
    final eqPresetId = eqController?.presetId ?? 'flat';
    final eqPreampDb = eqController?.preampDb ?? engine.preamp;
    final replayGainMode =
        capabilities.replayGain ? engine.replayGainMode : ReplayGainMode.off;
    final replayGainPreampDb = engine.replayGainPreamp;

    final hasReplayGain = replayGainMode != ReplayGainMode.off;
    final hasActiveProcessing = eqEnabled || hasReplayGain;

    // Output stage: device & mode already exposed by AudioEngine.
    final currentDevice = engine.currentDevice;
    final isSystemDefaultDevice = currentDevice.id == AudioDevice.auto.id;
    final isExclusiveMode = engine.isExclusiveMode;

    final steps = <TrackInfoSignalStep>[
      TrackInfoSignalStep(
        kind: TrackInfoSignalStepKind.source,
        changesSignal: false,
        primaryValue: format,
      ),
      TrackInfoSignalStep(
        kind: TrackInfoSignalStepKind.decoder,
        changesSignal: false,
        primaryValue: decoderEngineName,
        secondaryValue: format,
      ),
      TrackInfoSignalStep(
        kind: TrackInfoSignalStepKind.equalizer,
        changesSignal: eqEnabled,
        primaryValue: eqPresetId,
        isEnabled: eqEnabled,
      ),
      if (hasReplayGain)
        TrackInfoSignalStep(
          kind: TrackInfoSignalStepKind.replayGain,
          changesSignal: true,
          isEnabled: true,
          replayGainMode: replayGainMode,
        ),
      TrackInfoSignalStep(
        kind: TrackInfoSignalStepKind.output,
        changesSignal: false,
        primaryValue: currentDevice.name,
        isSystemDefaultDevice: isSystemDefaultDevice,
        isExclusiveOutput: isExclusiveMode,
      ),
    ];

    return TrackInfoState(
      hasTrack: hasTrack,
      isMissingFile: isMissingFile,
      isTransient: current?.isTransient ?? false,
      trackUri: uri,
      title: title,
      artist: artist,
      album: album,
      year: year,
      coverKey: coverKey,
      qualityTier: qualityTier,
      losslessKind: losslessKind,
      badges: List<TrackInfoQualityBadgeKind>.unmodifiable(badges),
      format: format,
      bitDepth: bitDepth,
      sampleRateHz: sampleRateHz,
      bitrateKbps: bitrateKbps,
      channels: channels,
      fileSizeBytes: fileSizeBytes,
      decoderEngine: decoderEngineName,
      hasActiveProcessing: hasActiveProcessing,
      eqEnabled: eqEnabled,
      eqPresetId: eqPresetId,
      eqPreampDb: eqPreampDb,
      replayGainMode: replayGainMode,
      replayGainPreampDb: replayGainPreampDb,
      outputDeviceId: currentDevice.id,
      outputDeviceName: currentDevice.name,
      isSystemDefaultDevice: isSystemDefaultDevice,
      isExclusiveMode: isExclusiveMode,
      signalPathSteps: List<TrackInfoSignalStep>.unmodifiable(steps),
    );
  }

  static TrackInfoLosslessKind _classifyLosslessKind(
    AudioStreamInfo? info,
    AudioQualityTier tier,
  ) {
    if (info == null) return TrackInfoLosslessKind.unknown;
    if (tier == AudioQualityTier.lossless ||
        tier == AudioQualityTier.hiRes ||
        tier == AudioQualityTier.dsd) {
      return TrackInfoLosslessKind.lossless;
    }
    if (info.isLossless == false) {
      return TrackInfoLosslessKind.lossy;
    }
    final normalized = info.codec?.trim().toLowerCase() ?? '';
    if (normalized.isEmpty || normalized == 'unknown' || normalized == 'fake') {
      return TrackInfoLosslessKind.unknown;
    }
    if (_lossyCodecs.contains(normalized) ||
        normalized.contains('adpcm') ||
        normalized.contains('alaw') ||
        normalized.contains('mulaw')) {
      return TrackInfoLosslessKind.lossy;
    }
    return TrackInfoLosslessKind.unknown;
  }

  static List<TrackInfoQualityBadgeKind> _buildBadges(
    AudioQualityTier tier,
    TrackInfoLosslessKind losslessKind,
  ) {
    switch (tier) {
      case AudioQualityTier.hiRes:
        return const [
          TrackInfoQualityBadgeKind.lossless,
          TrackInfoQualityBadgeKind.hiRes,
        ];
      case AudioQualityTier.lossless:
        return const [TrackInfoQualityBadgeKind.lossless];
      case AudioQualityTier.dsd:
        return const [TrackInfoQualityBadgeKind.dsd];
      case AudioQualityTier.none:
        return losslessKind == TrackInfoLosslessKind.lossy
            ? const [TrackInfoQualityBadgeKind.lossy]
            : const [];
    }
  }

  static String? _resolveFormat(AudioStreamInfo? info) {
    if (info == null) return null;
    final codec = _cleanAudioToken(info.codec);
    if (codec != null) return codec.toUpperCase();
    final container = _cleanAudioToken(info.container);
    if (container != null) return container.toUpperCase();
    return null;
  }

  static String? _cleanAudioToken(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower == 'unknown' || lower == 'fake') return null;
    return trimmed;
  }

  static String? _cleanString(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _parsePositiveInt(String? raw) {
    if (raw == null) return null;
    final parsed = int.tryParse(raw.trim());
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    eqController?.removeListener(_recompute);
    super.dispose();
  }
}
