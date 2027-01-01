import 'package:flutter/material.dart';

import '../../features/player_bar/player_bar_controller.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../../ui/shell/volume_hud.dart';
import '../components/v2_button.dart';
import '../components/v2_inputs_range_and_select.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Non-token volume popup & HUD metrics from `Volume.dc.html` & `stage6-15`.
const double kV2VolumePopupWidth = 232.0;
const double kV2VolumePopupHeight = 48.0;
const double kV2VolumePopupRadius = 14.0;
const double kV2VolumePopupSliderWidth = 120.0;
const double kV2VolumePopupPercentWidth = 36.0;
const double kV2VolumeHudWidth = 200.0;
const double kV2VolumeHudHeight = 56.0;
const double kV2VolumeHudRadius = 16.0;
const double kV2VolumeHudBarWidth = 88.0;
const double kV2VolumeHudBarHeight = V2ComponentTokens.sliderHorizontalTrack;

/// Glass volume popup anchored above the player bar volume button
/// (`Volume.dc.html`: `232 × 48`, radius `14`, mute button, `120 px` slider,
/// percentage label).
class V2VolumePopup extends StatelessWidget {
  /// Player bar controller supplying volume state and mute/setVolume actions.
  final PlayerBarController controller;

  /// Creates a [V2VolumePopup].
  const V2VolumePopup({
    super.key,
    required this.controller,
  });

  /// Returns the appropriate speaker icon for [volume].
  static IconData iconForVolume(double volume) {
    if (volume <= 0.0) return Icons.volume_off_rounded;
    if (volume < 0.5) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final percentText = localizeDigits(
          '${state.volumePercent}%',
          arabicIndic: context.usesArabicIndicDigits,
        );

        return V2Surface(
          key: const Key('v2_volume_popup'),
          kind: V2SurfaceKind.glass,
          elevation: V2SurfaceElevation.e4,
          width: kV2VolumePopupWidth,
          height: kV2VolumePopupHeight,
          borderRadius: kV2VolumePopupRadius,
          glassTier: V2GlassTier.soft,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: V2Space.s3,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              V2Button.icon(
                key: const Key('v2_volume_mute_button'),
                icon: iconForVolume(state.volume),
                semanticLabel: context.t('playerBar.muteToggle'),
                tooltip: context.t('playerBar.muteToggle'),
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: controller.toggleMute,
              ),
              SizedBox(
                width: kV2VolumePopupSliderWidth,
                child: V2Slider(
                  key: const Key('v2_volume_slider'),
                  value: state.volume,
                  min: 0.0,
                  max: 1.0,
                  forceLtr: true,
                  alwaysShowThumb: true,
                  thumbDiameter: V2ComponentTokens.sliderHorizontalThumbVolume,
                  useVolumeTrackFill: true,
                  semanticLabel: context.t('common.volume'),
                  onChanged: controller.setVolume,
                ),
              ),
              SizedBox(
                width: kV2VolumePopupPercentWidth,
                child: Text(
                  percentText,
                  key: const Key('v2_volume_percent'),
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.end,
                  style: tokens.typography.bodyS.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Restyled transient volume HUD (`Volume.dc.html`: `200 × 56`, radius `16`,
/// glass, `88 px` bar + percentage or `"Muted"` at `0%`), driven by the
/// existing [VolumeHudController].
class V2VolumeHud extends StatelessWidget {
  /// Existing shared HUD controller.
  final VolumeHudController controller;

  /// Creates a [V2VolumeHud].
  const V2VolumeHud({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isVisible) {
          return const SizedBox.shrink();
        }

        final isMuted = controller.percent <= 0;
        final label = isMuted
            ? context.t('playerBar.muted')
            : localizeDigits(
                '${controller.percent}%',
                arabicIndic: context.usesArabicIndicDigits,
              );

        return MouseRegion(
          onEnter: (_) => controller.setHovered(true),
          onExit: (_) => controller.setHovered(false),
          child: V2Surface(
            key: const Key('v2_volume_hud'),
            kind: V2SurfaceKind.glass,
            elevation: V2SurfaceElevation.e4,
            width: kV2VolumeHudWidth,
            height: kV2VolumeHudHeight,
            borderRadius: kV2VolumeHudRadius,
            glassTier: V2GlassTier.soft,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: V2Space.s4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  V2VolumePopup.iconForVolume(controller.volume),
                  size: 18.0,
                  color: tokens.iconInactive,
                ),
                const SizedBox(width: V2Space.s3),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SizedBox(
                      height: kV2VolumeHudBarHeight,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(
                          V2ComponentTokens.progressRadius,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: tokens.sliderVolumeTrackFill),
                            FractionallySizedBox(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: controller.volume.clamp(0.0, 1.0),
                              child: ColoredBox(color: tokens.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: V2Space.s3),
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
