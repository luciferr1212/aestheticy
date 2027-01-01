import 'package:flutter/material.dart';

import '../../../features/window_chrome/window_chrome.dart';
import '../../../ui/common/shortcut_sensitive_control.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../components/v2_tooltip.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Non-token caption button geometry from `Home.dc.html` / `RTL.dc.html`.
const double kV2CaptionIconBoxSize = 16.0;
const double kV2CaptionIconStrokeWidth = 1.75;
const double kV2CaptionFocusRingWidth = 2.0;
const double kV2CaptionClosePressedAlpha = 0.85;

/// Glyph kind for Windows 11 custom title-bar caption buttons.
enum V2CaptionIconKind {
  /// Horizontal line (`M6 12h12`).
  minimize,

  /// Single rounded square (`11×11`, `rx 1.5`).
  maximize,

  /// Overlapping double squares for maximized/restore state.
  restore,

  /// Diagonal cross (`M6.5 6.5l11 11 M17.5 6.5l-11 11`).
  close,
}

/// Windows 11 style minimize, maximize/restore, and close caption buttons.
///
/// * Size: `46 × 44` (`V2Layout.captionButtonWidth × V2Layout.titleBarHeight`).
/// * Close hover uses `tokens.danger` fill with `tokens.textOnAccent` glyph.
/// * Dimmed via `tokens.textDisabled` when [isFocused] is `false`.
/// * Uses `Directionality` so Close always sits at the outer window corner and
///   Minimize sits inward (`[Min, Max, Close]` in LTR; mirrored in RTL).
class V2CaptionButtons extends StatelessWidget {
  /// Window chrome controller receiving minimize, maximize, and close calls.
  final WindowChrome chrome;

  /// Whether the window is currently maximized (switches Maximize -> Restore).
  final bool isMaximized;

  /// Whether the window currently holds OS foreground focus.
  final bool isFocused;

  /// Creates [V2CaptionButtons].
  const V2CaptionButtons({
    super.key,
    required this.chrome,
    required this.isMaximized,
    required this.isFocused,
  });

  @override
  Widget build(BuildContext context) {
    final maximizeLabel = isMaximized
        ? context.t('titleBar.restore')
        : context.t('titleBar.maximize');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _V2CaptionButton(
          key: const Key('v2_caption_minimize'),
          kind: V2CaptionIconKind.minimize,
          label: context.t('titleBar.minimize'),
          isFocused: isFocused,
          isClose: false,
          onPressed: chrome.minimize,
        ),
        _V2CaptionButton(
          key: const Key('v2_caption_maximize'),
          kind: isMaximized
              ? V2CaptionIconKind.restore
              : V2CaptionIconKind.maximize,
          label: maximizeLabel,
          isFocused: isFocused,
          isClose: false,
          onPressed: chrome.toggleMaximize,
        ),
        _V2CaptionButton(
          key: const Key('v2_caption_close'),
          kind: V2CaptionIconKind.close,
          label: context.t('common.close'),
          isFocused: isFocused,
          isClose: true,
          onPressed: chrome.close,
        ),
      ],
    );
  }
}

class _V2CaptionButton extends StatefulWidget with ShortcutSensitiveControl {
  final V2CaptionIconKind kind;
  final String label;
  final bool isFocused;
  final bool isClose;
  final VoidCallback onPressed;

  const _V2CaptionButton({
    super.key,
    required this.kind,
    required this.label,
    required this.isFocused,
    required this.isClose,
    required this.onPressed,
  });

  @override
  State<_V2CaptionButton> createState() => _V2CaptionButtonState();
}

class _V2CaptionButtonState extends State<_V2CaptionButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _hasKeyFocus = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightModeChange);
  }

  @override
  void dispose() {
    FocusManager.instance
        .removeHighlightModeListener(_handleHighlightModeChange);
    super.dispose();
  }

  void _handleHighlightModeChange(FocusHighlightMode mode) {
    if (!_hasKeyFocus) return;
    final next = mode == FocusHighlightMode.traditional && !_pointerDown;
    if (next != _showKeyboardRing) {
      setState(() => _showKeyboardRing = next);
    }
  }

  void _handleFocusChange(bool focused) {
    final isTraditional =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final nextRing = focused && isTraditional && !_pointerDown;
    if (_hasKeyFocus != focused || _showKeyboardRing != nextRing) {
      setState(() {
        _hasKeyFocus = focused;
        _showKeyboardRing = nextRing;
        if (!focused) _pressed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    final Color? backgroundColor;
    final Color iconColor;

    if (widget.isClose) {
      if (_pressed) {
        backgroundColor =
            tokens.danger.withValues(alpha: kV2CaptionClosePressedAlpha);
        iconColor = tokens.textOnAccent;
      } else if (_hovered || _hasKeyFocus) {
        backgroundColor = tokens.danger;
        iconColor = tokens.textOnAccent;
      } else {
        backgroundColor = null;
        iconColor =
            widget.isFocused ? tokens.textPrimary : tokens.textDisabled;
      }
    } else {
      if (_pressed) {
        backgroundColor = tokens.statePressed;
        iconColor = tokens.textPrimary;
      } else if (_hovered || _hasKeyFocus) {
        backgroundColor = tokens.stateHover;
        iconColor = tokens.textPrimary;
      } else {
        backgroundColor = null;
        iconColor =
            widget.isFocused ? tokens.textPrimary : tokens.textDisabled;
      }
    }

    return Semantics(
      container: true,
      button: true,
      enabled: true,
      label: widget.label,
      child: V2Tooltip(
        message: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: FocusableActionDetector(
            onFocusChange: _handleFocusChange,
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed();
                  return null;
                },
              ),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                // Absorb pan so caption buttons never initiate window dragging.
              },
              onTapDown: (_) => setState(() {
                _pointerDown = true;
                _pressed = true;
              }),
              onTapUp: (_) => setState(() {
                _pointerDown = false;
                _pressed = false;
              }),
              onTapCancel: () => setState(() {
                _pointerDown = false;
                _pressed = false;
              }),
              onTap: widget.onPressed,
              child: Container(
                width: V2Layout.captionButtonWidth,
                height: V2Layout.titleBarHeight,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  border: _showKeyboardRing
                      ? Border.all(
                          color: tokens.stateFocusRing,
                          width: kV2CaptionFocusRingWidth,
                        )
                      : null,
                ),
                alignment: AlignmentDirectional.center,
                child: CustomPaint(
                  size: const Size.square(kV2CaptionIconBoxSize),
                  painter: _V2CaptionIconPainter(
                    kind: widget.kind,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _V2CaptionIconPainter extends CustomPainter {
  final V2CaptionIconKind kind;
  final Color color;

  const _V2CaptionIconPainter({
    required this.kind,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = kV2CaptionIconStrokeWidth * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case V2CaptionIconKind.minimize:
        canvas.drawLine(
          Offset(6.0 * scale, 12.0 * scale),
          Offset(18.0 * scale, 12.0 * scale),
          paint,
        );
      case V2CaptionIconKind.maximize:
        final rect = Rect.fromLTWH(
          6.5 * scale,
          6.5 * scale,
          11.0 * scale,
          11.0 * scale,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(1.5 * scale)),
          paint,
        );
      case V2CaptionIconKind.restore:
        // Front square (bottom-left) + back L-frame (top-right)
        final front = Rect.fromLTWH(
          6.0 * scale,
          8.5 * scale,
          9.5 * scale,
          9.5 * scale,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(front, Radius.circular(1.5 * scale)),
          paint,
        );
        final backPath = Path()
          ..moveTo(8.5 * scale, 6.0 * scale)
          ..lineTo(16.5 * scale, 6.0 * scale)
          ..quadraticBezierTo(
            18.0 * scale,
            6.0 * scale,
            18.0 * scale,
            7.5 * scale,
          )
          ..lineTo(18.0 * scale, 15.5 * scale);
        canvas.drawPath(backPath, paint);
      case V2CaptionIconKind.close:
        canvas.drawLine(
          Offset(6.5 * scale, 6.5 * scale),
          Offset(17.5 * scale, 17.5 * scale),
          paint,
        );
        canvas.drawLine(
          Offset(17.5 * scale, 6.5 * scale),
          Offset(6.5 * scale, 17.5 * scale),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _V2CaptionIconPainter oldDelegate) {
    return kind != oldDelegate.kind || color != oldDelegate.color;
  }
}
