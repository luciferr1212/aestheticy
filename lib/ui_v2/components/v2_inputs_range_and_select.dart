import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_button.dart';
import 'v2_surface.dart';

/// Desktop slider (`4 px` rest track, `6 px` active track + `12 px` thumb on
/// hover/drag/focus) with keyboard arrow stepping and RTL direction support.
class V2Slider extends StatefulWidget {
  /// Current slider value within `[min, max]`.
  final double value;

  /// Lower bound.
  final double min;

  /// Upper bound.
  final double max;

  /// Optional discrete step count.
  final int? divisions;

  /// Continuous change callback; `null` disables the slider.
  final ValueChanged<double>? onChanged;

  /// Optional drag-start callback.
  final ValueChanged<double>? onChangeStart;

  /// Optional drag-end callback.
  final ValueChanged<double>? onChangeEnd;

  /// Forces left-to-right progress even inside RTL layouts (e.g. seek bar).
  final bool forceLtr;

  /// Keeps the thumb visible and uses accent fill even at rest (e.g. Audio Lab).
  final bool alwaysShowThumb;

  /// Optional circular thumb diameter (defaults to
  /// `V2ComponentTokens.sliderHorizontalThumbComponents`).
  final double thumbDiameter;

  /// Whether to use the higher-contrast volume slider track fill
  /// (`tokens.sliderVolumeTrackFill`) instead of `tokens.sliderTrackFill`.
  final bool useVolumeTrackFill;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2Slider].
  const V2Slider({
    super.key,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.forceLtr = false,
    this.alwaysShowThumb = false,
    this.thumbDiameter = V2ComponentTokens.sliderHorizontalThumbComponents,
    this.useVolumeTrackFill = false,
    this.focusNode,
    this.semanticLabel,
  }) : assert(max > min);

  @override
  State<V2Slider> createState() => _V2SliderState();
}

class _V2SliderState extends State<V2Slider> {
  bool _hovered = false;
  bool _dragging = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onChanged != null;

  double get _normalized {
    final span = widget.max - widget.min;
    if (span <= 0) return 0.0;
    return ((widget.value - widget.min) / span).clamp(0.0, 1.0);
  }

  double _quantize(double raw) {
    final clamped = raw.clamp(widget.min, widget.max);
    if (widget.divisions == null || widget.divisions! <= 0) return clamped;
    final step = (widget.max - widget.min) / widget.divisions!;
    final snapped = widget.min + ((clamped - widget.min) / step).round() * step;
    return snapped.clamp(widget.min, widget.max);
  }

  double get _keyboardStep {
    if (widget.divisions != null && widget.divisions! > 0) {
      return (widget.max - widget.min) / widget.divisions!;
    }
    return (widget.max - widget.min) / 20.0;
  }

  void _stepBy(double delta) {
    if (!_isEnabled) return;
    final next = _quantize(widget.value + delta);
    if (next != widget.value) {
      widget.onChanged?.call(next);
    }
  }

  double _valueFromLocalDx(double dx, double width, bool mirrorRtl) {
    if (width <= 0) return widget.value;
    var fraction = (dx / width).clamp(0.0, 1.0);
    if (mirrorRtl) fraction = 1.0 - fraction;
    return _quantize(widget.min + fraction * (widget.max - widget.min));
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!_isEnabled ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final mirrorRtl =
        !widget.forceLtr && Directionality.of(context) == TextDirection.rtl;
    if (isArrowRightKey(event)) {
      _stepBy(mirrorRtl ? -_keyboardStep : _keyboardStep);
      return KeyEventResult.handled;
    }
    if (isArrowLeftKey(event)) {
      _stepBy(mirrorRtl ? _keyboardStep : -_keyboardStep);
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      _stepBy(_keyboardStep);
      return KeyEventResult.handled;
    }
    if (isArrowDownKey(event)) {
      _stepBy(-_keyboardStep);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isEnabled = _isEnabled;
    final mirrorRtl =
        !widget.forceLtr && Directionality.of(context) == TextDirection.rtl;
    final active = isEnabled && (_hovered || _dragging || _focused);
    final showThumb = active || widget.alwaysShowThumb;
    final trackHeight = active
        ? V2ComponentTokens.sliderHorizontalTrackHover
        : V2ComponentTokens.sliderHorizontalTrack;
    final activeColor =
        (active || widget.alwaysShowThumb) ? tokens.accent : tokens.textPrimary;

    Widget slider = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) {
            _pointerDown = true;
            if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
          },
          onPointerUp: (_) => _pointerDown = false,
          onPointerCancel: (_) => _pointerDown = false,
          child: Focus(
            focusNode: widget.focusNode,
            canRequestFocus: isEnabled,
            onKeyEvent: _handleKeyEvent,
            onFocusChange: (hasFocus) {
              final isTrad = FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional;
              setState(() {
                _focused = hasFocus;
                _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
              });
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.basic,
              onEnter: isEnabled ? (_) => setState(() => _hovered = true) : null,
              onExit: isEnabled ? (_) => setState(() => _hovered = false) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: isEnabled
                    ? (details) {
                        setState(() => _dragging = true);
                        final v = _valueFromLocalDx(
                          details.localPosition.dx,
                          width,
                          mirrorRtl,
                        );
                        widget.onChangeStart?.call(v);
                        widget.onChanged?.call(v);
                      }
                    : null,
                onHorizontalDragUpdate: isEnabled
                    ? (details) {
                        final v = _valueFromLocalDx(
                          details.localPosition.dx,
                          width,
                          mirrorRtl,
                        );
                        widget.onChanged?.call(v);
                      }
                    : null,
                onHorizontalDragEnd: isEnabled
                    ? (_) {
                        setState(() => _dragging = false);
                        widget.onChangeEnd?.call(widget.value);
                      }
                    : null,
                onTapUp: isEnabled
                    ? (details) {
                        final v = _valueFromLocalDx(
                          details.localPosition.dx,
                          width,
                          mirrorRtl,
                        );
                        widget.onChangeStart?.call(v);
                        widget.onChanged?.call(v);
                        widget.onChangeEnd?.call(v);
                      }
                    : null,
                child: SizedBox(
                  width: width,
                  height: V2Layout.minHitTarget,
                  child: CustomPaint(
                    painter: V2SliderPainter(
                      fraction: _normalized,
                      mirrorRtl: mirrorRtl,
                      trackHeight: trackHeight,
                      trackColor: widget.useVolumeTrackFill
                          ? tokens.sliderVolumeTrackFill
                          : tokens.sliderTrackFill,
                      activeColor: activeColor,
                      showThumb: showThumb,
                      thumbRadius: widget.thumbDiameter * 0.5,
                      thumbColor: tokens.textPrimary,
                      thumbShadowColor: tokens.elevation1.shadows.isNotEmpty
                          ? tokens.elevation1.shadows.first.color
                          : tokens.borderInsetDark,
                      showKeyboardFocusRing:
                          isEnabled && _focused && _showKeyboardRing,
                      focusRingColor: tokens.stateFocusRing,
                      focusGapColor: tokens.ground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!isEnabled) {
      slider = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: slider,
      );
    }

    final pct = (_normalized * 100).round();
    final stepPct = ((_keyboardStep / (widget.max - widget.min)) * 100).round();
    final incPct = (pct + stepPct).clamp(0, 100);
    final decPct = (pct - stepPct).clamp(0, 100);

    return Semantics(
      slider: true,
      enabled: isEnabled,
      label: widget.semanticLabel,
      value: '$pct%',
      increasedValue: '$incPct%',
      decreasedValue: '$decPct%',
      onIncrease: isEnabled ? () => _stepBy(_keyboardStep) : null,
      onDecrease: isEnabled ? () => _stepBy(-_keyboardStep) : null,
      child: slider,
    );
  }
}

/// Static painter for [V2Slider] track, fill, thumb, and Tab focus ring.
class V2SliderPainter extends CustomPainter {
  /// Normalized value in `[0.0, 1.0]`.
  final double fraction;

  /// Whether progress fills from right to left (RTL non-seek sliders).
  final bool mirrorRtl;

  /// Track thickness (`4` rest, `6` hover/drag).
  final double trackHeight;

  /// Inactive track colour.
  final Color trackColor;

  /// Active filled track colour.
  final Color activeColor;

  /// Whether the circular thumb is painted.
  final bool showThumb;

  /// Circular thumb radius in logical pixels.
  final double thumbRadius;

  /// Thumb fill colour.
  final Color thumbColor;

  /// Static thumb drop-shadow colour.
  final Color thumbShadowColor;

  /// Whether to paint the Tab keyboard focus ring.
  final bool showKeyboardFocusRing;

  /// Focus ring accent colour.
  final Color focusRingColor;

  /// Focus ring ground gap colour.
  final Color focusGapColor;

  /// Creates a [V2SliderPainter].
  const V2SliderPainter({
    required this.fraction,
    required this.mirrorRtl,
    required this.trackHeight,
    required this.trackColor,
    required this.activeColor,
    required this.showThumb,
    this.thumbRadius = V2ComponentTokens.sliderHorizontalThumbComponents * 0.5,
    required this.thumbColor,
    required this.thumbShadowColor,
    required this.showKeyboardFocusRing,
    required this.focusRingColor,
    required this.focusGapColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final centerY = size.height * 0.5;
    final radius = Radius.circular(trackHeight * 0.5);
    final trackRect = Rect.fromLTWH(
      0.0,
      centerY - trackHeight * 0.5,
      size.width,
      trackHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trackRect, radius),
      Paint()..color = trackColor,
    );

    final fillWidth = size.width * fraction.clamp(0.0, 1.0);
    final fillLeft = mirrorRtl ? size.width - fillWidth : 0.0;
    final fillRect = Rect.fromLTWH(
      fillLeft,
      centerY - trackHeight * 0.5,
      fillWidth,
      trackHeight,
    );
    if (fillWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(fillRect, radius),
        Paint()..color = activeColor,
      );
    }

    final thumbX = (mirrorRtl ? size.width - fillWidth : fillWidth)
        .clamp(thumbRadius, math.max(thumbRadius, size.width - thumbRadius))
        .toDouble();
    final thumbCenter = Offset(thumbX, centerY);

    if (showThumb) {
      canvas.drawCircle(
        thumbCenter.translate(0.0, 1.0),
        thumbRadius,
        Paint()
          ..color = thumbShadowColor
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
      );
      canvas.drawCircle(thumbCenter, thumbRadius, Paint()..color = thumbColor);
    }

    if (showKeyboardFocusRing) {
      final ringRRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(0.0, centerY - 8.0, size.width, centerY + 8.0),
        const Radius.circular(V2Radius.control),
      );
      canvas.drawRRect(
        ringRRect.inflate(1.0),
        Paint()
          ..color = focusGapColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawRRect(
        ringRRect.inflate(3.0),
        Paint()
          ..color = focusRingColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant V2SliderPainter oldDelegate) {
    return fraction != oldDelegate.fraction ||
        mirrorRtl != oldDelegate.mirrorRtl ||
        trackHeight != oldDelegate.trackHeight ||
        trackColor != oldDelegate.trackColor ||
        activeColor != oldDelegate.activeColor ||
        showThumb != oldDelegate.showThumb ||
        thumbRadius != oldDelegate.thumbRadius ||
        thumbColor != oldDelegate.thumbColor ||
        showKeyboardFocusRing != oldDelegate.showKeyboardFocusRing;
  }
}

/// Option item for [V2Dropdown].
class V2DropdownItem<T> {
  /// Underlying value.
  final T value;

  /// Localized display label.
  final String label;

  /// Creates a [V2DropdownItem].
  const V2DropdownItem({required this.value, required this.label});
}

/// Desktop recessed-well dropdown opening a floating glass menu (`e4`).
///
/// Supports Space/Enter/Arrow open, ArrowUp/ArrowDown navigation, Enter/Space
/// selection, Esc dismissal, and RTL alignment.
class V2Dropdown<T> extends StatefulWidget with ShortcutSensitiveControl {
  /// Selectable options.
  final List<V2DropdownItem<T>> items;

  /// Currently selected value.
  final T? value;

  /// Placeholder label shown when [value] does not match any item.
  final String? hintText;

  /// Change callback; `null` disables the dropdown.
  final ValueChanged<T>? onChanged;

  /// Optional fixed width of the trigger.
  final double? width;

  /// Optional external focus node for the trigger.
  final FocusNode? focusNode;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2Dropdown].
  const V2Dropdown({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.hintText,
    this.width,
    this.focusNode,
    this.semanticLabel,
  });

  @override
  State<V2Dropdown<T>> createState() => _V2DropdownState<T>();
}

class _V2DropdownState<T> extends State<V2Dropdown<T>> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();
  final FocusNode _menuFocusNode = FocusNode();
  FocusNode? _ownedTriggerFocusNode;

  bool _hovered = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;
  int _highlightedIndex = 0;
  double _triggerWidth = V2SystemUi.contextMenuMinWidth;

  FocusNode get _triggerFocusNode => widget.focusNode ?? _ownedTriggerFocusNode!;

  bool get _isEnabled => widget.onChanged != null && widget.items.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedTriggerFocusNode = FocusNode();
    }
  }

  @override
  void dispose() {
    _menuFocusNode.dispose();
    _ownedTriggerFocusNode?.dispose();
    super.dispose();
  }

  int get _selectedIndex =>
      widget.items.indexWhere((item) => item.value == widget.value);

  void _openMenu() {
    if (!_isEnabled || _portalController.isShowing) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      _triggerWidth = math.max(
        renderBox.size.width,
        V2SystemUi.contextMenuMinWidth,
      );
    }
    final sel = _selectedIndex;
    setState(() {
      _highlightedIndex = sel >= 0 ? sel : 0;
    });
    _portalController.show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _portalController.isShowing) {
        _menuFocusNode.requestFocus();
      }
    });
  }

  void _closeMenu({bool restoreFocus = true}) {
    if (!_portalController.isShowing) return;
    _portalController.hide();
    if (restoreFocus && mounted) {
      _triggerFocusNode.requestFocus();
    }
  }

  void _selectIndex(int index) {
    if (index < 0 || index >= widget.items.length) return;
    final chosen = widget.items[index].value;
    _closeMenu();
    widget.onChanged?.call(chosen);
  }

  KeyEventResult _handleTriggerKey(FocusNode node, KeyEvent event) {
    if (!_isEnabled || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (isSpaceKey(event) ||
        isEnterKey(event) ||
        isArrowDownKey(event) ||
        isArrowUpKey(event)) {
      _openMenu();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleMenuKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (matchesShortcut(event, AppShortcutId.back)) {
      _closeMenu();
      return KeyEventResult.handled;
    }
    if (isArrowDownKey(event)) {
      setState(() {
        _highlightedIndex = (_highlightedIndex + 1) % widget.items.length;
      });
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      setState(() {
        _highlightedIndex =
            (_highlightedIndex - 1 + widget.items.length) % widget.items.length;
      });
      return KeyEventResult.handled;
    }
    if (isEnterKey(event) || isSpaceKey(event)) {
      _selectIndex(_highlightedIndex);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isEnabled = _isEnabled;
    final selIndex = _selectedIndex;
    final displayText = selIndex >= 0
        ? widget.items[selIndex].label
        : (widget.hintText ?? '');

    Widget trigger = V2Surface(
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.control,
      width: widget.width,
      height: V2Layout.controlHeightMd,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
      child: Row(
        mainAxisSize: widget.width != null ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              displayText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w600,
                color: selIndex >= 0 ? tokens.textPrimary : tokens.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: V2Space.s2),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16.0,
            color: tokens.textSecondary,
          ),
        ],
      ),
    );

    if (isEnabled && (_hovered || _focused)) {
      trigger = CustomPaint(
        foregroundPainter: V2ButtonChromePainter(
          radius: V2Radius.control,
          showFocusInnerShadow: _focused,
          showKeyboardFocusRing: _focused && _showKeyboardRing,
          focusRingColor: tokens.stateFocusRing,
          focusGapColor: tokens.ground,
        ),
        child: trigger,
      );
    }

    Widget interactive = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        _pointerDown = true;
        if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
      },
      onPointerUp: (_) => _pointerDown = false,
      onPointerCancel: (_) => _pointerDown = false,
      child: Focus(
        focusNode: _triggerFocusNode,
        canRequestFocus: isEnabled,
        onKeyEvent: _handleTriggerKey,
        onFocusChange: (hasFocus) {
          final isTrad = FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional;
          setState(() {
            _focused = hasFocus;
            _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
          });
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: isEnabled ? (_) => setState(() => _hovered = true) : null,
          onExit: isEnabled ? (_) => setState(() => _hovered = false) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: isEnabled
                ? () {
                    if (_portalController.isShowing) {
                      _closeMenu();
                    } else {
                      _openMenu();
                    }
                  }
                : null,
            child: trigger,
          ),
        ),
      ),
    );

    if (!isEnabled) {
      interactive = Opacity(
        opacity: V2ComponentTokens.disabledOpacity,
        child: interactive,
      );
    }

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: widget.semanticLabel,
      value: displayText,
      child: CompositedTransformTarget(
        link: _layerLink,
        child: OverlayPortal(
          controller: _portalController,
          overlayChildBuilder: _buildOverlay,
          child: interactive,
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final direction = Directionality.of(context);
    final targetAnchor = AlignmentDirectional.bottomStart.resolve(direction);
    final followerAnchor = AlignmentDirectional.topStart.resolve(direction);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => _closeMenu(restoreFocus: false),
          ),
        ),
        CompositedTransformFollower(
          link: _layerLink,
          targetAnchor: targetAnchor,
          followerAnchor: followerAnchor,
          offset: const Offset(0.0, V2Space.s1),
          showWhenUnlinked: false,
          child: Focus(
            focusNode: _menuFocusNode,
            onKeyEvent: _handleMenuKey,
            child: V2Surface(
              kind: V2SurfaceKind.glass,
              elevation: V2SurfaceElevation.e4,
              borderRadius: V2SystemUi.contextMenuRadius,
              glassTier: V2GlassTier.soft,
              width: _triggerWidth,
              padding: const EdgeInsets.all(6.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    _buildMenuItem(tokens, widget.items[i], i),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem(
    V2ThemeTokens tokens,
    V2DropdownItem<T> item,
    int index,
  ) {
    final isSelected = item.value == widget.value;
    final isHighlighted = index == _highlightedIndex;

    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) {
        if (_highlightedIndex != index) {
          setState(() => _highlightedIndex = index);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _selectIndex(index),
        child: Container(
          height: V2SystemUi.contextMenuItemHeight,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10.0),
          decoration: BoxDecoration(
            color: isHighlighted ? tokens.stateHover : Colors.transparent,
            borderRadius: BorderRadius.circular(V2Radius.xs),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: V2Space.s2),
                Icon(Icons.check_rounded, size: 14.0, color: tokens.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
