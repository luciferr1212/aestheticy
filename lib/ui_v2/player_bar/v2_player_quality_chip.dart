import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../audio/audio_quality_classifier.dart';
import '../../features/track_info/track_info_state.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_button.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/v2_motion.dart';

/// Non-token player bar quality chip measurements from `TrackInfo.dc.html`.
const double kV2QualityChipRadius = 4.0;
const double kV2QualityChipPaddingH = 6.0;
const double kV2QualityChipPaddingV = 1.0;
const double kV2QualityChipFontSize = 10.0;
const double kV2QualityChipTrackingEm = 0.04;

/// Compact interactive quality chip rendered in `V2PlayerBar`'s track zone
/// (`TrackInfo.dc.html`: `FLAC 24/96`, sand tint + 35% ring).
///
/// Mixes in [ShortcutSensitiveControl] so pressing Space/Enter while focused
/// activates [onTap] instead of firing global playback shortcuts.
class V2PlayerQualityChip extends StatefulWidget with ShortcutSensitiveControl {
  /// Decoded stream metadata used for compact label and localized tooltip.
  final AudioStreamInfo streamInfo;

  /// Classified quality tier (`lossless`, `hiRes`, `dsd`).
  final AudioQualityTier tier;

  /// Optional external [FocusNode] so the Track info popover can restore focus.
  final FocusNode? focusNode;

  /// Optional tap/activation callback opening the Track info popover.
  final VoidCallback? onTap;

  /// Creates a [V2PlayerQualityChip].
  const V2PlayerQualityChip({
    super.key,
    required this.streamInfo,
    required this.tier,
    this.focusNode,
    this.onTap,
  });

  @override
  State<V2PlayerQualityChip> createState() => _V2PlayerQualityChipState();
}

class _V2PlayerQualityChipState extends State<V2PlayerQualityChip> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _isInteractive => widget.onTap != null;

  void _handleFocusChange(bool hasFocus) {
    if (!_isInteractive && hasFocus) return;
    if (_focused != hasFocus) {
      setState(() {
        _focused = hasFocus;
        if (!hasFocus) _pressed = false;
      });
    }
  }

  String _tierLabel(BuildContext context) {
    return switch (widget.tier) {
      AudioQualityTier.lossless => context.t('audio.quality.lossless'),
      AudioQualityTier.hiRes => context.t('audio.quality.hiRes'),
      AudioQualityTier.dsd => context.t('audio.quality.dsd'),
      AudioQualityTier.none => '',
    };
  }

  String _buildTooltip(BuildContext context) {
    final descKey = switch (widget.tier) {
      AudioQualityTier.lossless => 'audio.quality.descLossless',
      AudioQualityTier.hiRes => 'audio.quality.descHiRes',
      AudioQualityTier.dsd => 'audio.quality.descDsd',
      AudioQualityTier.none => 'trackInfo.openTooltip',
    };
    final desc = context.t(descKey);
    final codec = (widget.streamInfo.codec ?? '').trim().toUpperCase();
    final sr = widget.streamInfo.sampleRate;
    if (sr != null && sr > 0) {
      final khz = TrackInfoFormatters.formatKhzNumber(sr);
      final bd = widget.streamInfo.bitDepth;
      final rawRate =
          (bd != null && bd > 0) ? '$khz kHz / $bd-bit' : '$khz kHz';
      final rate = context.localizeDigitsText(rawRate);
      return context.t(
        'audio.quality.tooltipFull',
        args: {
          'desc': desc,
          'codec': codec.isNotEmpty ? codec : '-',
          'rate': rate,
        },
      );
    }
    return context.t(
      'audio.quality.tooltipCodecOnly',
      args: {
        'desc': desc,
        'codec': codec.isNotEmpty ? codec : '-',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final label = TrackInfoFormatters.formatPlayerBarChipLabel(
      widget.streamInfo,
      tier: widget.tier,
      fallbackTierLabel: _tierLabel(context),
      arabicIndic: context.usesArabicIndicDigits,
    );
    final tooltip = _buildTooltip(context);

    final Color bgColor;
    if (_isInteractive && _pressed) {
      bgColor = tokens.tintChipPressedFill;
    } else if (_isInteractive && (_hovered || _focused)) {
      bgColor = tokens.tintChipSelectedFill;
    } else {
      bgColor = tokens.tintChipSelectedFilterFill;
    }

    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    final double targetScale;
    if (!_isInteractive || motion.opacityOnly) {
      targetScale = 1.0;
    } else if (_pressed) {
      targetScale = tokens.pressScale;
    } else if (_focused) {
      targetScale = tokens.focusScale;
    } else {
      targetScale = 1.0;
    }

    Widget chipVisual = Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(kV2QualityChipRadius),
      ),
      child: CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: kV2QualityChipRadius,
          borderColor: tokens.tintChipSelectedRing,
          borderWidth: 1.0,
          showFocusInnerShadow: _isInteractive && _focused,
          focusShadowColor: focusShadowColor,
          focusInnerBorderColor: focusRimColor,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: kV2QualityChipPaddingH,
            vertical: kV2QualityChipPaddingV,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.caption.copyWith(
                fontSize: kV2QualityChipFontSize,
                height: 1.3,
                fontWeight: FontWeight.w700,
                letterSpacing: tokens.typography.uppercaseOverline
                    ? kV2QualityChipFontSize * kV2QualityChipTrackingEm
                    : 0.0,
                color: tokens.accentText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );

    if (_isInteractive) {
      chipVisual = AnimatedScale(
        scale: targetScale,
        duration: motion.duration,
        curve: motion.curve,
        child: chipVisual,
      );
    }

    Widget result = chipVisual;
    if (_isInteractive) {
      result = MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) {
          if (!_hovered) setState(() => _hovered = true);
        },
        onExit: (_) {
          if (_hovered) setState(() => _hovered = false);
        },
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          mouseCursor: SystemMouseCursors.basic,
          onFocusChange: _handleFocusChange,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: chipVisual,
          ),
        ),
      );
    }

    return Semantics(
      button: _isInteractive,
      enabled: true,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: result,
      ),
    );
  }
}
