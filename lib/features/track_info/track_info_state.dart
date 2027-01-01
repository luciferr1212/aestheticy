import '../../audio/audio_models.dart';
import '../../audio/audio_quality_classifier.dart';
import '../../ui/l10n/number_format.dart';

/// Lossless / lossy classification for the current decoded stream.
enum TrackInfoLosslessKind {
  /// Verified lossless or DSD audio (matches [AudioQualityClassifier]).
  lossless,

  /// Known lossy / compressed encoding.
  lossy,

  /// Unknown, unavailable, or unverified format.
  unknown,
}

/// Neutral quality badges shown in the Track info QUALITY section.
enum TrackInfoQualityBadgeKind {
  /// Lossless audio (`LOSSLESS`).
  lossless,

  /// High-resolution lossless audio (`HI-RES`).
  hiRes,

  /// Direct Stream Digital audio (`DSD`).
  dsd,

  /// Lossy audio (`LOSSY`).
  lossy,
}

/// Stage kind in the Track info SIGNAL PATH timeline.
enum TrackInfoSignalStepKind {
  /// Stage 1: Source audio file format & sample rate / bit depth.
  source,

  /// Stage 2: Audio decoder engine & codec.
  decoder,

  /// Stage 3a: 10-band equalizer processing stage.
  equalizer,

  /// Stage 3b: ReplayGain normalization stage (only shown when active).
  replayGain,

  /// Stage 4: Audio output device & exclusive/shared mode.
  output,
}

/// Immutable descriptor for a single stage in the Track info Signal Path.
class TrackInfoSignalStep {
  /// Which pipeline stage this step represents.
  final TrackInfoSignalStepKind kind;

  /// Whether this stage alters the audio signal (controls indicator ring).
  final bool changesSignal;

  /// Primary stage token (e.g. codec, decoder engine, EQ preset ID, device name).
  final String? primaryValue;

  /// Optional secondary metadata (e.g. sample rate/bit depth or formatted preamp).
  final String? secondaryValue;

  /// Whether this processing stage is currently enabled (for EQ / ReplayGain).
  final bool isEnabled;

  /// Whether the output stage targets the system default device.
  final bool isSystemDefaultDevice;

  /// Whether the output stage uses exclusive mode.
  final bool isExclusiveOutput;

  /// Active ReplayGain mode when [kind] is [TrackInfoSignalStepKind.replayGain].
  final ReplayGainMode replayGainMode;

  /// Creates an immutable [TrackInfoSignalStep].
  const TrackInfoSignalStep({
    required this.kind,
    required this.changesSignal,
    this.primaryValue,
    this.secondaryValue,
    this.isEnabled = false,
    this.isSystemDefaultDevice = false,
    this.isExclusiveOutput = false,
    this.replayGainMode = ReplayGainMode.off,
  });
}

/// Immutable read-only view-model built by [TrackInfoController] from the
/// current track, `AudioEngine` stream/output info, and `EqController`.
///
/// Every nullable audio/track field represents absent or unknown data (rendered
/// via the localized unknown placeholder from `AppStrings`); no field is ever
/// invented or read from user audio files on disk.
class TrackInfoState {
  /// Whether a track is currently loaded in the playback queue.
  final bool hasTrack;

  /// Whether the current track file is missing or unavailable.
  final bool isMissingFile;

  /// Whether the current track is transient (opened outside the library).
  final bool isTransient;

  /// Raw URI / file path of the current track, if any.
  final String? trackUri;

  /// Track title from model/extras, or `null` when absent.
  final String? title;

  /// Track artist from model/extras, or `null` when absent.
  final String? artist;

  /// Album title from model/extras, or `null` when absent.
  final String? album;

  /// Release year from model/extras, or `null` when absent.
  final int? year;

  /// Cover cache key from model/extras, if any.
  final String? coverKey;

  /// Quality tier classified identically to `AudioQualityBadge`.
  final AudioQualityTier qualityTier;

  /// Lossless vs lossy vs unknown classification.
  final TrackInfoLosslessKind losslessKind;

  /// Ordered quality badges to show under QUALITY.
  final List<TrackInfoQualityBadgeKind> badges;

  /// Uppercase codec/container short name (e.g. `FLAC`, `MP3`), or `null` if unknown.
  final String? format;

  /// Bit depth in bits per sample (e.g. `16`, `24`), or `null` if unknown/lossy.
  final int? bitDepth;

  /// Sample rate in Hz (e.g. `44100`, `96000`), or `null` if unknown.
  final int? sampleRateHz;

  /// Average bitrate in kbps (e.g. `2304.0`), or `null` if unknown.
  final double? bitrateKbps;

  /// Audio channel count (e.g. `1`, `2`), or `null` if unknown.
  final int? channels;

  /// File size in bytes from the in-memory `Track` model only, or `null` if unavailable.
  final int? fileSizeBytes;

  /// Decoder engine name reported by existing signal path logic (e.g. `libmpv`).
  final String decoderEngine;

  /// Whether any DSP stage (equalizer or ReplayGain) is currently altering audio.
  final bool hasActiveProcessing;

  /// Whether equalizer processing is enabled and supported by the engine.
  final bool eqEnabled;

  /// Active equalizer preset identifier (e.g. `flat`, `warm`, `custom`, or custom name).
  final String eqPresetId;

  /// Active equalizer preamp in dB.
  final double eqPreampDb;

  /// Active ReplayGain normalization mode (always `off` when engine unsupported).
  final ReplayGainMode replayGainMode;

  /// Active ReplayGain preamp in dB.
  final double replayGainPreampDb;

  /// Selected output device identifier.
  final String outputDeviceId;

  /// Selected output device display name.
  final String outputDeviceName;

  /// Whether the output device is the system default (`AudioDevice.auto`).
  final bool isSystemDefaultDevice;

  /// Whether exclusive output mode is currently active.
  final bool isExclusiveMode;

  /// Ordered stages rendered in the SIGNAL PATH timeline.
  final List<TrackInfoSignalStep> signalPathSteps;

  /// Creates an immutable [TrackInfoState].
  const TrackInfoState({
    required this.hasTrack,
    this.isMissingFile = false,
    this.isTransient = false,
    this.trackUri,
    this.title,
    this.artist,
    this.album,
    this.year,
    this.coverKey,
    this.qualityTier = AudioQualityTier.none,
    this.losslessKind = TrackInfoLosslessKind.unknown,
    this.badges = const [],
    this.format,
    this.bitDepth,
    this.sampleRateHz,
    this.bitrateKbps,
    this.channels,
    this.fileSizeBytes,
    this.decoderEngine = 'libmpv',
    this.hasActiveProcessing = false,
    this.eqEnabled = false,
    this.eqPresetId = 'flat',
    this.eqPreampDb = 0.0,
    this.replayGainMode = ReplayGainMode.off,
    this.replayGainPreampDb = 0.0,
    this.outputDeviceId = 'auto',
    this.outputDeviceName = 'Auto',
    this.isSystemDefaultDevice = true,
    this.isExclusiveMode = false,
    this.signalPathSteps = const [],
  });

  /// Whether the path can be copied to the clipboard.
  bool get canCopyPath =>
      hasTrack && trackUri != null && trackUri!.trim().isNotEmpty;

  /// Whether the current track has a quality badge tier (`lossless`, `hiRes`, `dsd`).
  bool get hasQualityBadge =>
      hasTrack && !isMissingFile && qualityTier != AudioQualityTier.none;
}

/// Pure formatting helpers for Track info technical values and the player bar
/// quality chip, respecting the existing Arabic-Indic numeral formatter.
abstract final class TrackInfoFormatters {
  /// Formats [sampleRateHz] as `<kHz> kHz` (e.g. `96 kHz`, `44.1 kHz`) or [unknown].
  static String formatSampleRate(
    int? sampleRateHz, {
    required String unknown,
    required bool arabicIndic,
  }) {
    if (sampleRateHz == null || sampleRateHz <= 0) return unknown;
    final khz = formatKhzNumber(sampleRateHz);
    return localizeDigits('$khz kHz', arabicIndic: arabicIndic);
  }

  /// Formats [sampleRateHz] into a trimmed kHz numeric string (`96`, `44.1`, `2822.4`).
  static String formatKhzNumber(int sampleRateHz) {
    final khz = sampleRateHz / 1000.0;
    final fixed = khz.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }

  /// Formats [bitDepth] using a localized pattern (e.g. `'{bits}-bit'`), or [unknown].
  static String formatBitDepth(
    int? bitDepth, {
    required String pattern,
    required String unknown,
    required bool arabicIndic,
  }) {
    if (bitDepth == null || bitDepth <= 0) return unknown;
    final bits = localizeDigits('$bitDepth', arabicIndic: arabicIndic);
    return pattern.replaceAll('{bits}', bits);
  }

  /// Formats [bitrateKbps] with thousands separators (e.g. `2,304 kbps`), or [unknown].
  static String formatBitrate(
    double? bitrateKbps, {
    required String unknown,
    required bool arabicIndic,
  }) {
    if (bitrateKbps == null || bitrateKbps <= 0 || !bitrateKbps.isFinite) {
      return unknown;
    }
    final rounded = bitrateKbps.round();
    final grouped = formatGroupedInt(rounded);
    return localizeDigits('$grouped kbps', arabicIndic: arabicIndic);
  }

  /// Formats channel count using localized labels (`Mono`, `Stereo`, `{count} ch`), or [unknown].
  static String formatChannels(
    int? channels, {
    required String mono,
    required String stereo,
    required String multiPattern,
    required String unknown,
    required bool arabicIndic,
  }) {
    if (channels == null || channels <= 0) return unknown;
    if (channels == 1) return mono;
    if (channels == 2) return stereo;
    final count = localizeDigits('$channels', arabicIndic: arabicIndic);
    return multiPattern.replaceAll('{count}', count);
  }

  /// Formats [bytes] into `B`, `KB`, `MB`, or `GB` (decimal 1024 binary units), or [unknown].
  static String formatFileSize(
    int? bytes, {
    required String unknown,
    required bool arabicIndic,
  }) {
    if (bytes == null || bytes <= 0) return unknown;
    const kb = 1024.0;
    const mb = kb * 1024.0;
    const gb = mb * 1024.0;
    final String raw;
    if (bytes >= gb) {
      raw = '${(bytes / gb).toStringAsFixed(2)} GB';
    } else if (bytes >= mb) {
      raw = '${(bytes / mb).toStringAsFixed(1)} MB';
    } else if (bytes >= kb) {
      raw = '${(bytes / kb).toStringAsFixed(1)} KB';
    } else {
      raw = '$bytes B';
    }
    return localizeDigits(raw, arabicIndic: arabicIndic);
  }

  /// Formats a signed dB value (e.g. `+2.5 dB`, `-3.0 dB`, `0.0 dB`).
  static String formatDecibels(
    double db, {
    required bool arabicIndic,
  }) {
    final sign = db > 0 ? '+' : '';
    return localizeDigits(
      '$sign${db.toStringAsFixed(1)} dB',
      arabicIndic: arabicIndic,
    );
  }

  /// Formats a compact chip label for the player bar quality chip (e.g. `FLAC 24/96`),
  /// falling back to [fallbackTierLabel] when codec/rate details are absent.
  static String formatPlayerBarChipLabel(
    AudioStreamInfo? info, {
    required AudioQualityTier tier,
    required String fallbackTierLabel,
    required bool arabicIndic,
  }) {
    if (info == null || tier == AudioQualityTier.none) {
      return fallbackTierLabel;
    }
    final rawCodec = info.codec?.trim() ?? '';
    final normalized = rawCodec.toLowerCase();
    final hasCodec =
        rawCodec.isNotEmpty && normalized != 'fake' && normalized != 'unknown';
    if (!hasCodec) {
      return fallbackTierLabel;
    }
    final codec = tier == AudioQualityTier.dsd
        ? 'DSD'
        : rawCodec.toUpperCase();
    final bd = info.bitDepth;
    final sr = info.sampleRate;
    if (bd != null && bd > 0 && sr != null && sr > 0) {
      final khz = formatKhzNumber(sr);
      return localizeDigits('$codec $bd/$khz', arabicIndic: arabicIndic);
    }
    if (sr != null && sr > 0 && tier != AudioQualityTier.dsd) {
      final khz = formatKhzNumber(sr);
      return localizeDigits('$codec $khz kHz', arabicIndic: arabicIndic);
    }
    return codec;
  }

  /// Formats an integer with ASCII thousands commas (e.g. `2304` -> `'2,304'`).
  static String formatGroupedInt(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    if (digits.length <= 3) return negative ? '-$digits' : digits;
    final buffer = StringBuffer();
    final firstGroup = digits.length % 3;
    var index = 0;
    if (firstGroup > 0) {
      buffer.write(digits.substring(0, firstGroup));
      index = firstGroup;
    }
    while (index < digits.length) {
      if (buffer.isNotEmpty) buffer.write(',');
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }
    return negative ? '-${buffer.toString()}' : buffer.toString();
  }
}
