part of 'v2_empty_error.dart';

/// Completion state for [V2Progress] (`PatternProgress.dc.html`).
enum V2ProgressState {
  /// Determinate work in progress (accent fill at `value`).
  determinate,

  /// Indeterminate work in progress (30% sliding accent segment).
  indeterminate,

  /// Completed successfully (success fill at 100%).
  complete,

  /// Failed at reached percent (danger fill at `value`).
  failed,
}

/// Progress bar, thin window-edge line, and progress card (`PatternProgress.dc.html`).
class V2Progress extends StatefulWidget {
  /// Progress state.
  final V2ProgressState state;

  /// Normalized progress in `0.0..1.0` (used for determinate and failed).
  final double value;

  /// Bar height (`4.0` standard, `2.0` thin line).
  final double height;

  /// Corner radius (`2.0` standard, `0.0` thin line).
  final double borderRadius;

  /// Card label (present only for [V2Progress.card]).
  final String? label;

  /// Card trailing value text (e.g. `64%`, `12,408 tracks`).
  final String? valueLabel;

  /// Optional detail line (e.g. current file path) for card variant.
  final String? detail;

  /// Optional action button label (e.g. Cancel or Try again) for card variant.
  final String? actionLabel;

  /// Optional callback for the card action button.
  final VoidCallback? onAction;

  final bool _isCard;

  /// Creates a standard 4 px progress bar.
  const V2Progress({
    super.key,
    this.state = V2ProgressState.determinate,
    this.value = 0.0,
    this.height = V2ComponentTokens.progressHeight,
    this.borderRadius = V2ComponentTokens.progressRadius,
  })  : label = null,
        valueLabel = null,
        detail = null,
        actionLabel = null,
        onAction = null,
        _isCard = false;

  /// Creates a 2 px edge-to-edge thin progress line.
  const V2Progress.thinLine({
    super.key,
    this.state = V2ProgressState.determinate,
    this.value = 0.0,
  })  : height = 2.0,
        borderRadius = 0.0,
        label = null,
        valueLabel = null,
        detail = null,
        actionLabel = null,
        onAction = null,
        _isCard = false;

  /// Creates a matte progress card with label, bar, detail, and action slot.
  const V2Progress.card({
    super.key,
    required this.label,
    this.state = V2ProgressState.determinate,
    this.value = 0.0,
    this.valueLabel,
    this.detail,
    this.actionLabel,
    this.onAction,
  })  : height = V2ComponentTokens.progressHeight,
        borderRadius = V2ComponentTokens.progressRadius,
        _isCard = true;

  @override
  State<V2Progress> createState() => _V2ProgressState();
}

class _V2ProgressState extends State<V2Progress>
    with SingleTickerProviderStateMixin {
  AnimationController? _indeterminateCtrl;

  bool get _reduceMotion => GlassScope.maybeOf(context)?.reduceMotion ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant V2Progress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _syncController();
    }
  }

  void _syncController() {
    final needsAnim =
        widget.state == V2ProgressState.indeterminate && !_reduceMotion;
    if (!needsAnim) {
      _indeterminateCtrl?.dispose();
      _indeterminateCtrl = null;
    } else {
      _indeterminateCtrl ??= AnimationController(
        vsync: this,
        duration: V2ComponentTokens.skeletonShimmerDuration,
      )..repeat();
    }
  }

  @override
  void dispose() {
    _indeterminateCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final fillColor = switch (widget.state) {
      V2ProgressState.determinate || V2ProgressState.indeterminate => tokens.accent,
      V2ProgressState.complete => tokens.success,
      V2ProgressState.failed => tokens.danger,
    };
    final radius = BorderRadius.circular(widget.borderRadius);

    final Widget bar = Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tokens.progressTrack,
        borderRadius: radius,
      ),
      child: widget.state == V2ProgressState.indeterminate
          ? _buildIndeterminateFill(fillColor, radius)
          : FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: widget.state == V2ProgressState.complete
                  ? 1.0
                  : widget.value.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(color: fillColor, borderRadius: radius),
              ),
            ),
    );

    if (!widget._isCard) {
      return Semantics(
        value: widget.state == V2ProgressState.indeterminate
            ? null
            : '${(widget.value.clamp(0.0, 1.0) * 100).round()}%',
        child: bar,
      );
    }

    final hasDetail = widget.detail != null && widget.detail!.isNotEmpty;
    final hasAction = widget.actionLabel != null && widget.onAction != null;
    final actionVariant = widget.state == V2ProgressState.failed
        ? V2ButtonVariant.secondary
        : V2ButtonVariant.ghost;

    return V2Surface(
      kind: V2SurfaceKind.matte,
      elevation: V2SurfaceElevation.e0,
      borderRadius: V2Radius.md,
      backgroundColor: tokens.surface2,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: V2Space.s5,
        vertical: V2Space.s4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label!,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (widget.valueLabel != null && widget.valueLabel!.isNotEmpty) ...[
                const SizedBox(width: V2Space.s2),
                Text(
                  widget.valueLabel!,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: fillColor,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: V2Space.s2),
          bar,
          if (hasDetail || hasAction) ...[
            const SizedBox(height: V2Space.s2),
            Row(
              children: [
                if (hasDetail)
                  Expanded(
                    child: Text(
                      widget.detail!,
                      style: tokens.typography.caption.copyWith(
                        fontWeight: FontWeight.w500,
                        color: tokens.textTertiary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  const Spacer(),
                if (hasAction)
                  V2Button(
                    label: widget.actionLabel!,
                    variant: actionVariant,
                    size: V2ButtonSize.md,
                    onPressed: widget.onAction,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIndeterminateFill(Color fillColor, BorderRadius radius) {
    if (_indeterminateCtrl == null) {
      return Align(
        alignment: const Alignment(0.0, 0.0),
        child: FractionallySizedBox(
          widthFactor: 0.30,
          child: DecoratedBox(
            decoration: BoxDecoration(color: fillColor, borderRadius: radius),
          ),
        ),
      );
    }
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _indeterminateCtrl!,
      builder: (context, _) {
        final t = _indeterminateCtrl!.value;
        final x = isRtl ? (1.0 - t) * 2.6 - 1.3 : t * 2.6 - 1.3;
        return Align(
          alignment: Alignment(x.clamp(-1.0, 1.0), 0.0),
          child: FractionallySizedBox(
            widthFactor: 0.30,
            child: DecoratedBox(
              decoration: BoxDecoration(color: fillColor, borderRadius: radius),
            ),
          ),
        );
      },
    );
  }
}

/// 18 px inline spinner with optional label (`PatternLoading.dc.html` §6).
///
/// Rotates 1 turn per 900 ms (`motion.duration.atmospheric`). Under
/// `reduceMotion`, renders text only when [label] is supplied.
class V2Spinner extends StatefulWidget {
  /// Optional already localized label displayed next to the spinner.
  final String? label;

  /// Creates a [V2Spinner].
  const V2Spinner({super.key, this.label});

  @override
  State<V2Spinner> createState() => _V2SpinnerState();
}

class _V2SpinnerState extends State<V2Spinner>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool get _reduceMotion => GlassScope.maybeOf(context)?.reduceMotion ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion) {
      _controller?.dispose();
      _controller = null;
    } else {
      _controller ??= AnimationController(
        vsync: this,
        duration: V2MotionTokens.atmosphericDuration,
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final hasLabel = widget.label != null && widget.label!.isNotEmpty;

    if (_reduceMotion && hasLabel) {
      return Text(
        widget.label!,
        style: tokens.typography.body.copyWith(
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
      );
    }

    final ring = SizedBox.square(
      dimension: 18.0,
      child: CustomPaint(
        painter: _V2SpinnerPainter(
          trackColor: tokens.progressTrack,
          arcColor: tokens.accent,
          progress: _controller?.value ?? 0.0,
        ),
      ),
    );

    final Widget indicator = _controller == null
        ? ring
        : AnimatedBuilder(
            animation: _controller!,
            builder: (context, _) => CustomPaint(
              size: const Size.square(18.0),
              painter: _V2SpinnerPainter(
                trackColor: tokens.progressTrack,
                arcColor: tokens.accent,
                progress: _controller!.value,
              ),
            ),
          );

    if (!hasLabel) return indicator;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        indicator,
        const SizedBox(width: 10.0),
        Text(
          widget.label!,
          style: tokens.typography.body.copyWith(
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _V2SpinnerPainter extends CustomPainter {
  final Color trackColor;
  final Color arcColor;
  final double progress;

  const _V2SpinnerPainter({
    required this.trackColor,
    required this.arcColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    final rect = (Offset.zero & size).deflate(stroke * 0.5);
    canvas.drawArc(
      rect,
      0.0,
      math.pi * 2.0,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      rect,
      progress * math.pi * 2.0 - math.pi * 0.5,
      math.pi * 0.5,
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _V2SpinnerPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      trackColor != oldDelegate.trackColor ||
      arcColor != oldDelegate.arcColor;
}

/// Standalone inline validation message rendered 6 px under a field.
class V2ValidationMessage extends StatelessWidget {
  /// Already localized message text.
  final String message;

  /// Tone (`info` = secondary helper, `warning`, `danger`, `success`).
  final V2Tone tone;

  /// Creates a [V2ValidationMessage].
  const V2ValidationMessage({
    super.key,
    required this.message,
    this.tone = V2Tone.info,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final color = switch (tone) {
      V2Tone.info => tokens.textSecondary,
      V2Tone.success => tokens.success,
      V2Tone.warning => tokens.warning,
      V2Tone.danger => tokens.danger,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6.0),
      child: Text(
        message,
        textAlign: TextAlign.start,
        style: tokens.typography.bodyS.copyWith(
          color: color,
          height: 18.0 / 12.0,
        ),
      ),
    );
  }
}

/// Inline-validated text field wrapper following `stage6-08-patterns-spec.md` §8:
/// validates on blur or Enter, then on every keystroke once an error shows,
/// and never validates an untouched empty field.
class V2InlineValidationField extends StatefulWidget {
  /// Optional external text controller.
  final TextEditingController? controller;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Localized placeholder text.
  final String? hintText;

  /// Localized helper message shown before any error/warning.
  final String? helperText;

  /// Localized non-blocking warning message (if any).
  final String? warningText;

  /// Optional counter string (e.g. `4 / 40`).
  final String? counterText;

  /// Whether the field is enabled.
  final bool enabled;

  /// Optional maximum length.
  final int? maxLength;

  /// Validator returning a localized error message or `null`.
  final String? Function(String value) validator;

  /// Optional change callback.
  final ValueChanged<String>? onChanged;

  /// Optional submit callback fired when validation passes on Enter.
  final ValueChanged<String>? onSubmitted;

  /// Creates a [V2InlineValidationField].
  const V2InlineValidationField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.helperText,
    this.warningText,
    this.counterText,
    this.enabled = true,
    this.maxLength,
    required this.validator,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  State<V2InlineValidationField> createState() =>
      _V2InlineValidationFieldState();
}

class _V2InlineValidationFieldState extends State<V2InlineValidationField> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;
  String? _errorText;
  bool _hasErrorShown = false;
  bool _touched = false;

  TextEditingController get _controller =>
      widget.controller ?? _ownedController!;
  FocusNode get _focusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _ownedController = TextEditingController();
    if (widget.focusNode == null) _ownedFocusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _ownedFocusNode?.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus && (_touched || _controller.text.isNotEmpty)) {
      _runValidation();
    }
  }

  bool _runValidation() {
    final err = widget.validator(_controller.text);
    setState(() {
      _errorText = err;
      if (err != null && err.isNotEmpty) {
        _hasErrorShown = true;
      }
    });
    return err == null || err.isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return V2TextField(
      controller: _controller,
      focusNode: _focusNode,
      hintText: widget.hintText,
      helperText: widget.helperText,
      warningText: widget.warningText,
      errorText: _errorText,
      counterText: widget.counterText,
      enabled: widget.enabled,
      maxLength: widget.maxLength,
      onChanged: (value) {
        _touched = true;
        if (_hasErrorShown) {
          _runValidation();
        }
        widget.onChanged?.call(value);
      },
      onSubmitted: (value) {
        _touched = true;
        if (_runValidation()) {
          widget.onSubmitted?.call(value);
        }
      },
    );
  }
}
