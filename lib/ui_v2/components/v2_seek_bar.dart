import 'package:flutter/material.dart';

import '../../ui/l10n/number_format.dart';
import '../theme/v2_theme_extension.dart';
import 'v2_inputs_range_and_select.dart';

/// Playback seek bar built on [V2Slider], strictly left-to-right even in RTL
/// Arabic layouts (`Components.dc.html`, `Tracks.dc.html`).
///
/// Supports thin (`4 px`) rest and thick (`6 px` + `12 px` thumb) active states,
/// optional elapsed/duration labels (with Arabic-Indic digit support via
/// [LocalizedNumberContext]), and local drag preview so callers only commit a
/// seek on release via [onSeekEnd] (or continuously via [onChanged]).
class V2SeekBar extends StatefulWidget {
  /// Normalized playback progress in `[0.0, 1.0]`.
  final double progress;

  /// Optional continuous preview callback while scrubbing.
  final ValueChanged<double>? onChanged;

  /// Optional callback fired when scrubbing begins.
  final ValueChanged<double>? onSeekStart;

  /// Optional callback fired when scrubbing finishes (or on tap/keyboard step).
  final ValueChanged<double>? onSeekEnd;

  /// Whether to pin the thick (`6 px` + `12 px` thumb) active look at rest.
  final bool thick;

  /// Whether to show elapsed and total time labels beside the track.
  final bool showTimeLabels;

  /// Optional current position duration (used when [positionLabel] is null).
  final Duration? position;

  /// Optional total track duration (used when [durationLabel] is null).
  final Duration? duration;

  /// Optional pre-formatted elapsed time string (overrides [position]).
  final String? positionLabel;

  /// Optional pre-formatted total time string (overrides [duration]).
  final String? durationLabel;

  /// Optional external focus node for keyboard stepping.
  final FocusNode? focusNode;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2SeekBar].
  const V2SeekBar({
    super.key,
    required this.progress,
    this.onChanged,
    this.onSeekStart,
    this.onSeekEnd,
    this.thick = false,
    this.showTimeLabels = false,
    this.position,
    this.duration,
    this.positionLabel,
    this.durationLabel,
    this.focusNode,
    this.semanticLabel,
  });

  static const double _timeLabelMinWidth = 36.0;
  static const double _timeLabelGap = 10.0;

  @override
  State<V2SeekBar> createState() => _V2SeekBarState();
}

class _V2SeekBarState extends State<V2SeekBar> {
  double? _dragProgress;

  bool get _isEnabled => widget.onChanged != null || widget.onSeekEnd != null;

  double get _effectiveProgress =>
      (_dragProgress ?? widget.progress).clamp(0.0, 1.0);

  String _resolvePositionText(BuildContext context) {
    if (widget.positionLabel != null) return widget.positionLabel!;
    if (_dragProgress != null && widget.duration != null) {
      final previewMs =
          (_dragProgress! * widget.duration!.inMilliseconds).round();
      return context.formatDurationLocalized(Duration(milliseconds: previewMs));
    }
    if (widget.position != null) {
      return context.formatDurationLocalized(widget.position!);
    }
    return '';
  }

  String _resolveDurationText(BuildContext context) {
    if (widget.durationLabel != null) return widget.durationLabel!;
    if (widget.duration != null) {
      return context.formatDurationLocalized(widget.duration!);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final enabled = _isEnabled;

    final Widget slider = V2Slider(
      value: _effectiveProgress,
      min: 0.0,
      max: 1.0,
      forceLtr: true,
      alwaysShowThumb: widget.thick,
      focusNode: widget.focusNode,
      semanticLabel: widget.semanticLabel,
      onChangeStart: enabled
          ? (v) {
              setState(() => _dragProgress = v);
              widget.onSeekStart?.call(v);
            }
          : null,
      onChanged: enabled
          ? (v) {
              if (_dragProgress != null) {
                setState(() => _dragProgress = v);
                widget.onChanged?.call(v);
              } else {
                // Keyboard step or single tap without drag start.
                widget.onChanged?.call(v);
                widget.onSeekEnd?.call(v);
              }
            }
          : null,
      onChangeEnd: enabled
          ? (v) {
              final committed = _dragProgress ?? v;
              setState(() => _dragProgress = null);
              widget.onSeekEnd?.call(committed);
            }
          : null,
    );

    if (!widget.showTimeLabels) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: slider,
      );
    }

    final timeStyle = tokens.typography.caption.copyWith(
      color: tokens.textSecondary,
    );
    final posText = _resolvePositionText(context);
    final durText = _resolveDurationText(context);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: V2SeekBar._timeLabelMinWidth,
            ),
            child: Text(
              posText,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: timeStyle,
            ),
          ),
          const SizedBox(width: V2SeekBar._timeLabelGap),
          Expanded(child: slider),
          const SizedBox(width: V2SeekBar._timeLabelGap),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: V2SeekBar._timeLabelMinWidth,
            ),
            child: Text(
              durText,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.start,
              style: timeStyle,
            ),
          ),
        ],
      ),
    );
  }
}
