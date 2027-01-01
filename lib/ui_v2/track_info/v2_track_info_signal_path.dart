import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../features/track_info/track_info_state.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Non-token Signal Path geometry constants from `TrackInfo.dc.html`.
const double kV2TrackInfoStepBottomPadding = 14.0;
const double kV2TrackInfoStepIndent = V2Space.s6; // 24 px
const double kV2TrackInfoDotSize = 12.0;
const double kV2TrackInfoDotTopOffset = V2Space.s1; // 4 px
const double kV2TrackInfoDotBorderWidth = 2.0;
const double kV2TrackInfoConnectorWidth = 2.0;
const double kV2TrackInfoConnectorRadius = 1.0;
const double kV2TrackInfoVerdictPaddingV = 10.0;

/// Signal Path timeline and recessed verdict box rendered inside
/// `V2TrackInfoPopover` (`TrackInfo.dc.html`, `stage6-06` §7).
class V2TrackInfoSignalPathSection extends StatelessWidget {
  /// Immutable track info view-model snapshot.
  final TrackInfoState state;

  /// Creates a [V2TrackInfoSignalPathSection].
  const V2TrackInfoSignalPathSection({
    super.key,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final steps = state.signalPathSteps;

    return Column(
      key: const Key('v2_track_info_signal_path'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          _V2SignalPathStepRow(
            key: ValueKey('v2_track_info_step_${steps[i].kind.name}'),
            title: _stepTitle(context, steps[i].kind),
            detail: _stepDetail(context, steps[i]),
            changesSignal: steps[i].changesSignal,
            isLast: i == steps.length - 1,
          ),
        const SizedBox(height: V2Space.s1),
        _V2SignalPathVerdictBox(state: state, tokens: tokens),
      ],
    );
  }

  String _stepTitle(BuildContext context, TrackInfoSignalStepKind kind) {
    return switch (kind) {
      TrackInfoSignalStepKind.source => context.t('signalPath.stageSource'),
      TrackInfoSignalStepKind.decoder => context.t('signalPath.stageDecoder'),
      TrackInfoSignalStepKind.equalizer => context.t('signalPath.equalizer'),
      TrackInfoSignalStepKind.replayGain => context.t('signalPath.replayGain'),
      TrackInfoSignalStepKind.output => context.t('signalPath.stageOutput'),
    };
  }

  String _stepDetail(BuildContext context, TrackInfoSignalStep step) {
    final arabicIndic = context.usesArabicIndicDigits;
    final unknown = context.t('signalPath.unknown');

    switch (step.kind) {
      case TrackInfoSignalStepKind.source:
        if (!state.hasTrack) return context.t('signalPath.nothingPlaying');
        if (state.isMissingFile) return context.t('playerBar.missingFile');
        final parts = <String>[];
        if (state.format != null) parts.add(state.format!);
        final rateParts = <String>[];
        if (state.bitDepth != null) {
          rateParts.add(
            TrackInfoFormatters.formatBitDepth(
              state.bitDepth,
              pattern: context.t('trackInfo.bitDepthValue'),
              unknown: unknown,
              arabicIndic: arabicIndic,
            ),
          );
        }
        if (state.sampleRateHz != null) {
          rateParts.add(
            TrackInfoFormatters.formatSampleRate(
              state.sampleRateHz,
              unknown: unknown,
              arabicIndic: arabicIndic,
            ),
          );
        }
        if (rateParts.isNotEmpty) {
          parts.add(rateParts.join(' / '));
        }
        return parts.isEmpty ? unknown : parts.join(' · ');

      case TrackInfoSignalStepKind.decoder:
        if (!state.hasTrack) return state.decoderEngine;
        final codec = state.format;
        return codec != null ? '${state.decoderEngine} · $codec' : state.decoderEngine;

      case TrackInfoSignalStepKind.equalizer:
        if (!state.eqEnabled) return context.t('signalPath.off');
        final presetLabel = _localizedPresetName(context, state.eqPresetId);
        final onLabel = context.t('trackInfo.statusOn');
        if (state.eqPreampDb.abs() >= 0.05) {
          final preamp = TrackInfoFormatters.formatDecibels(
            state.eqPreampDb,
            arabicIndic: arabicIndic,
          );
          return '$presetLabel · $onLabel ($preamp)';
        }
        return '$presetLabel · $onLabel';

      case TrackInfoSignalStepKind.replayGain:
        final modeLabel = switch (state.replayGainMode) {
          ReplayGainMode.track => context.t('trackInfo.replayGainTrack'),
          ReplayGainMode.album => context.t('trackInfo.replayGainAlbum'),
          ReplayGainMode.off => context.t('signalPath.off'),
        };
        if (state.replayGainPreampDb.abs() >= 0.05) {
          final preamp = TrackInfoFormatters.formatDecibels(
            state.replayGainPreampDb,
            arabicIndic: arabicIndic,
          );
          return '$modeLabel · $preamp';
        }
        return modeLabel;

      case TrackInfoSignalStepKind.output:
        final modeLabel = state.isExclusiveMode
            ? context.t('signalPath.modeExclusive')
            : context.t('signalPath.modeShared');
        final deviceLabel = state.isSystemDefaultDevice
            ? context.t('signalPath.systemDefault')
            : state.outputDeviceName;
        return '$modeLabel · $deviceLabel';
    }
  }

  static String _localizedPresetName(BuildContext context, String presetId) {
    return switch (presetId) {
      'flat' => context.t('eq.preset.flat'),
      'warm' => context.t('eq.preset.warm'),
      'bassBoost' => context.t('eq.preset.bassBoost'),
      'vocal' => context.t('eq.preset.vocal'),
      'bright' => context.t('eq.preset.bright'),
      'custom' => context.t('eq.preset.custom'),
      _ => presetId,
    };
  }
}

class _V2SignalPathStepRow extends StatelessWidget {
  final String title;
  final String detail;
  final bool changesSignal;
  final bool isLast;

  const _V2SignalPathStepRow({
    super.key,
    required this.title,
    required this.detail,
    required this.changesSignal,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final dotBorderColor = changesSignal ? tokens.textPrimary : tokens.accent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: kV2TrackInfoStepIndent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: kV2TrackInfoDotTopOffset),
                Container(
                  width: kV2TrackInfoDotSize,
                  height: kV2TrackInfoDotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.surface2,
                    border: Border.all(
                      color: dotBorderColor,
                      width: kV2TrackInfoDotBorderWidth,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start:
                              (kV2TrackInfoDotSize - kV2TrackInfoConnectorWidth) *
                                  0.5,
                        ),
                        child: Container(
                          width: kV2TrackInfoConnectorWidth,
                          decoration: BoxDecoration(
                            color: tokens.progressTrack,
                            borderRadius: BorderRadius.circular(
                              kV2TrackInfoConnectorRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                bottom: isLast ? V2Space.s2 : kV2TrackInfoStepBottomPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.bodyS.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _V2SignalPathVerdictBox extends StatelessWidget {
  final TrackInfoState state;
  final V2ThemeTokens tokens;

  const _V2SignalPathVerdictBox({
    required this.state,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    final activeItems = <String>[];
    if (state.eqEnabled) {
      activeItems.add(context.t('signalPath.equalizer'));
    }
    if (state.replayGainMode != ReplayGainMode.off) {
      activeItems.add(context.t('signalPath.replayGain'));
    }

    final verdictText = activeItems.isEmpty
        ? context.t('signalPath.verdictClean')
        : context.t(
            'signalPath.verdictProcessing',
            args: {'items': activeItems.join(', ')},
          );

    return V2Surface(
      key: const Key('v2_track_info_verdict'),
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.sm,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: V2Space.s3,
        vertical: kV2TrackInfoVerdictPaddingV,
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: verdictText,
              style: tokens.typography.bodyS.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const TextSpan(text: ' '),
            TextSpan(
              text: context.t('signalPath.engineNote'),
              style: tokens.typography.bodyS.copyWith(
                color: tokens.badgeNeutralText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
