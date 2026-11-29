import 'package:flutter/material.dart';

import '../../../audio/audio_engine.dart';
import '../../../audio/audio_models.dart';
import '../../../audio/audio_quality_classifier.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/number_format.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Compact calm badge showing `Lossless`, `Hi-Res`, or `DSD` with a localized
/// tooltip explaining the format, codec, and sample rate.
class AudioQualityBadge extends StatelessWidget {
  /// Stream metadata used for classification and tooltip formatting.
  final AudioStreamInfo? streamInfo;

  /// Optional margin around the pill badge.
  final EdgeInsetsGeometry margin;

  /// Creates an [AudioQualityBadge].
  const AudioQualityBadge({
    super.key,
    required this.streamInfo,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final tier = AudioQualityClassifier.classifyStreamInfo(streamInfo);
    if (tier == AudioQualityTier.none) {
      return const SizedBox.shrink();
    }

    final (labelKey, descKey) = switch (tier) {
      AudioQualityTier.lossless => (
          'audio.quality.lossless',
          'audio.quality.descLossless',
        ),
      AudioQualityTier.hiRes => (
          'audio.quality.hiRes',
          'audio.quality.descHiRes',
        ),
      AudioQualityTier.dsd => (
          'audio.quality.dsd',
          'audio.quality.descDsd',
        ),
      AudioQualityTier.none => ('', ''),
    };

    final label = context.t(labelKey);
    final tooltip = _buildTooltip(context, context.t(descKey), streamInfo!);
    final accentColor = tier == AudioQualityTier.hiRes || tier == AudioQualityTier.dsd
        ? AppColors.accentSoft
        : AppColors.accent;
    final bgColor = tier == AudioQualityTier.hiRes || tier == AudioQualityTier.dsd
        ? AppColors.accentFill
        : AppColors.fillControl;

    return Semantics(
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Container(
          key: Key('audio_quality_badge_${tier.name}'),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          margin: margin,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Text(
            label,
            style: AppTypography.caption.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w600,
              fontSize: 10,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  static String _buildTooltip(
    BuildContext context,
    String description,
    AudioStreamInfo info,
  ) {
    final codec = (info.codec ?? '').trim().toUpperCase();
    final sampleRate = info.sampleRate;
    if (sampleRate != null && sampleRate > 0) {
      final khz = (sampleRate / 1000.0)
          .toStringAsFixed(1)
          .replaceAll('.0', '');
      final rawRate = info.bitDepth != null && info.bitDepth! > 0
          ? '$khz kHz / ${info.bitDepth}-bit'
          : '$khz kHz';
      final rate = context.localizeDigitsText(rawRate);
      return context.t(
        'audio.quality.tooltipFull',
        args: {
          'desc': description,
          'codec': codec.isNotEmpty ? codec : '-',
          'rate': rate,
        },
      );
    }
    return context.t(
      'audio.quality.tooltipCodecOnly',
      args: {
        'desc': description,
        'codec': codec.isNotEmpty ? codec : '-',
      },
    );
  }
}

/// Isolated stream listener for rendering [AudioQualityBadge] inside tight
/// player bars without rebuilding sibling track-info or seekbar subtrees.
class BottomBarQualityBadge extends StatelessWidget {
  /// Audio engine providing live stream info updates.
  final AudioEngine engine;

  /// Creates a [BottomBarQualityBadge].
  const BottomBarQualityBadge({
    super.key,
    required this.engine,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AudioStreamInfo?>(
      stream: engine.streamInfoStream,
      initialData: engine.currentStreamInfo,
      builder: (context, snapshot) {
        final tier = AudioQualityClassifier.classifyStreamInfo(snapshot.data);
        if (tier == AudioQualityTier.none) {
          return const SizedBox.shrink();
        }
        return AudioQualityBadge(
          streamInfo: snapshot.data,
          margin: const EdgeInsetsDirectional.only(end: 8),
        );
      },
    );
  }
}
