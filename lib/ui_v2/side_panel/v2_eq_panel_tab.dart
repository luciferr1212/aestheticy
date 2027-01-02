import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/side_panel/eq_panel_controller.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_button.dart';
import '../components/v2_inputs.dart';
import '../patterns/v2_empty_error.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Compact 10-band Equaliser tab body for [V2SidePanel] (`EQ.dc.html`,
/// `PanelStates.dc.html`, `stage6-04` §4c).
///
/// Renders:
/// - Unsupported state when the audio engine lacks equalizer support.
/// - Enable switch row (`height 40`).
/// - Preset dropdown (`height 40`, width `150`, built-in + custom presets).
/// - `BANDS · dB` header + 10-column vertical sliders (`height 150`,
///   `-12..+12 dB`, `0.5 dB` step, double-tap band reset, strictly LTR band
///   order `31..16k`).
/// - Preamp horizontal slider (`-12..+12 dB`, `forceLtr: true`).
/// - Action buttons: `Reset` (secondary) and `Disable all` (ghost).
class V2EqPanelTab extends StatefulWidget {
  /// Equalizer panel controller.
  final EqPanelController controller;

  /// Creates a [V2EqPanelTab].
  const V2EqPanelTab({
    super.key,
    required this.controller,
  });

  static const double _rowHeight = 40.0;
  static const double _presetDropdownWidth = 150.0;
  static const double _bandSliderHeight = 150.0;
  static const int _dbDivisions = 48;

  @override
  State<V2EqPanelTab> createState() => _V2EqPanelTabState();
}

class _V2EqPanelTabState extends State<V2EqPanelTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _formatDb(BuildContext context, double value, {bool withUnit = false}) {
    final rounded = (value * 2.0).round() / 2.0;
    final isWhole = (rounded - rounded.roundToDouble()).abs() < 0.01;
    final numStr =
        isWhole ? rounded.round().toString() : rounded.toStringAsFixed(1);
    final signed = rounded > 0 ? '+$numStr' : numStr;
    final localized = localizeDigits(
      signed,
      arabicIndic: context.usesArabicIndicDigits,
    );
    return withUnit ? '$localized dB' : localized;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isSupported) {
          return Center(
            key: const Key('v2_eq_state_unsupported'),
            child: V2EmptyState.compact(
              icon: Icons.equalizer_rounded,
              title: context.t('audioPanels.equalizer'),
              description: context.t('audioPanels.eqDisabled'),
            ),
          );
        }

        final isEnabled = controller.enabled;
        final gains = controller.gains;
        final presetItems = <V2DropdownItem<String>>[
          for (final p in controller.builtInPresets)
            V2DropdownItem<String>(value: p.id, label: context.t(p.nameKey)),
          for (final c in controller.customPresets)
            V2DropdownItem<String>(value: c.name, label: c.name),
          if (controller.presetId == 'custom')
            V2DropdownItem<String>(
              value: 'custom',
              label: context.t('eq.preset.custom'),
            ),
        ];

        return ShaderMask(
          key: const Key('v2_eq_fade_mask'),
          shaderCallback: (bounds) => LinearGradient(
            begin: AlignmentDirectional.topCenter,
            end: AlignmentDirectional.bottomCenter,
            colors: [
              tokens.ground.withValues(alpha: 0.0),
              tokens.ground,
              tokens.ground,
              tokens.ground.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.03, 0.92, 1.0],
          ).createShader(
            bounds,
            textDirection: Directionality.of(context),
          ),
          blendMode: BlendMode.dstIn,
          child: SingleChildScrollView(
            key: const Key('v2_eq_panel_body'),
            controller: _scrollController,
            padding: const EdgeInsetsDirectional.fromSTEB(
              V2Space.s2,
              V2Space.s2,
              V2Space.s2,
              V2Space.s8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Enable row
                SizedBox(
                  height: V2EqPanelTab._rowHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        context.t('audioPanels.equalizer'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.typography.bodyL.copyWith(
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    V2Switch(
                      key: const Key('v2_eq_enable_switch'),
                      value: isEnabled,
                      semanticLabel: context.t('audioPanels.equalizer'),
                      onChanged: (next) =>
                          unawaited(controller.setEnabled(next)),
                    ),
                  ],
                ),
              ),

              // Preset row
              SizedBox(
                height: V2EqPanelTab._rowHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        context.t('sidePanel.eqPreset'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.typography.body.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: V2Space.s2),
                    V2Dropdown<String>(
                      key: const Key('v2_eq_preset_dropdown'),
                      width: V2EqPanelTab._presetDropdownWidth,
                      items: presetItems,
                      value: controller.presetId,
                      semanticLabel: context.t('sidePanel.eqPreset'),
                      onChanged: isEnabled
                          ? (id) {
                              if (id != 'custom') {
                                unawaited(controller.applyPreset(id));
                              }
                            }
                          : null,
                    ),
                  ],
                ),
              ),

              // Bands header
              const SizedBox(height: 14.0),
              Text(
                context.t('sidePanel.eqBandsHeader'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.overline.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
              const SizedBox(height: 10.0),

              // 10-band vertical sliders (strictly LTR low->high frequency)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    for (var i = 0; i < EqPanelController.bandLabels.length; i++)
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatDb(
                                context,
                                i < gains.length ? gains[i] : 0.0,
                              ),
                              maxLines: 1,
                              softWrap: false,
                              style: tokens.typography.caption.copyWith(
                                fontSize: 10.0,
                                color: (i < gains.length && gains[i] != 0.0)
                                    ? tokens.textPrimary
                                    : tokens.textSecondary,
                              ),
                            ),
                            const SizedBox(height: V2Space.s2),
                            V2VerticalSlider(
                              key: ValueKey('v2_eq_band_slider_$i'),
                              value: i < gains.length ? gains[i] : 0.0,
                              min: EqPanelController.minDb,
                              max: EqPanelController.maxDb,
                              divisions: V2EqPanelTab._dbDivisions,
                              width: 24.0,
                              height: V2EqPanelTab._bandSliderHeight,
                              semanticLabel: EqPanelController.bandLabels[i],
                              onReset: isEnabled
                                  ? () => unawaited(controller.resetBand(i))
                                  : null,
                              onChanged: isEnabled
                                  ? (val) =>
                                      unawaited(controller.setBand(i, val))
                                  : null,
                            ),
                            const SizedBox(height: V2Space.s2),
                            Text(
                              EqPanelController.bandLabels[i],
                              maxLines: 1,
                              softWrap: false,
                              style: tokens.typography.caption.copyWith(
                                fontSize: 10.0,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Preamp row
              const SizedBox(height: 22.0),
              Row(
                children: [
                  SizedBox(
                    width: 56.0,
                    child: Text(
                      context.t('audioPanels.preamp'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.typography.body.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: V2Slider(
                      key: const Key('v2_eq_preamp_slider'),
                      value: controller.preampDb,
                      min: EqPanelController.minDb,
                      max: EqPanelController.maxDb,
                      divisions: V2EqPanelTab._dbDivisions,
                      forceLtr: true,
                      alwaysShowThumb: true,
                      semanticLabel: context.t('audioPanels.preamp'),
                      onChanged: isEnabled
                          ? (val) => unawaited(controller.setPreamp(val))
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  SizedBox(
                    width: 48.0,
                    child: Text(
                      _formatDb(
                        context,
                        controller.preampDb,
                        withUnit: true,
                      ),
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.end,
                      style: tokens.typography.caption.copyWith(
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),

              // Action buttons row
              const SizedBox(height: 24.0),
              Wrap(
                spacing: V2Space.s2,
                runSpacing: V2Space.s2,
                children: [
                  V2Button(
                    key: const Key('v2_eq_reset_button'),
                    label: context.t('audioPanels.reset'),
                    variant: V2ButtonVariant.secondary,
                    size: V2ButtonSize.md,
                    onPressed:
                        isEnabled ? () => unawaited(controller.reset()) : null,
                  ),
                  V2Button(
                    key: const Key('v2_eq_disable_all_button'),
                    label: context.t('sidePanel.eqDisableAll'),
                    variant: V2ButtonVariant.ghost,
                    size: V2ButtonSize.md,
                    onPressed: controller.isAllProcessingDisabled
                        ? null
                        : () => unawaited(controller.disableAllProcessing()),
                  ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}
