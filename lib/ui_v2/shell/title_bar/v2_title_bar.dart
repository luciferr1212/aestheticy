import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../features/window_chrome/window_chrome.dart';
import '../../../ui/common/shortcut_sensitive_control.dart';
import '../../../ui/glass/glass_scope.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../components/v2_button.dart';
import '../../components/v2_surface.dart';
import '../../components/v2_tooltip.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import '../../tokens/v2_motion.dart';
import 'v2_caption_buttons.dart';

/// Non-token title-bar dimensions from `Home.dc.html`, `RTL.dc.html`, and
/// `stage6-02-shell-and-home-spec.md`.
const double kV2TitleBarNavButtonSize = V2Layout.controlHeightMd;
const double kV2TitleBarNavIconSize = 18.0;
const double kV2TitleBarSearchMaxWidth = 420.0;
const double kV2TitleBarSearchHeight = V2Layout.controlHeightMd;
const double kV2TitleBarSearchIconSize = 16.0;
const double kV2TitleBarSearchChipRadius = 5.0;
const double kV2TitleBarSearchChipMinWidth = 220.0;
const double kV2TitleBarSideReserveWidth = 300.0;
const double kV2TitleBarSearchMinWidth = 120.0;

/// Custom `44 px` desktop title bar for UI v2 (`Home.dc.html` / `RTL.dc.html`).
///
/// * Entire non-interactive strip acts as a window drag region and toggles
///   maximize/restore on double-click.
/// * Interactive children (back/forward, search trigger, caption buttons)
///   absorb pointer events so they never start window dragging.
/// * Automatically collapses to `SizedBox.shrink` when `chrome.isFullScreen`
///   is `true`.
class V2TitleBar extends StatelessWidget {
  /// Window chrome abstraction driving drag, maximize, minimize, close, and
  /// focus/fullscreen state.
  final WindowChrome chrome;

  /// Optional back navigation callback (`AppNavigator` / `ShellController`).
  final VoidCallback? onBack;

  /// Optional forward navigation callback (`AppNavigator` / `ShellController`).
  final VoidCallback? onForward;

  /// Whether back navigation is currently available.
  final bool canGoBack;

  /// Whether forward navigation is currently available.
  final bool canGoForward;

  /// Optional callback invoked when the search well trigger is tapped.
  final VoidCallback? onSearchTap;

  /// Optional localized shortcut hint displayed inside the search well
  /// (defaults to `'Ctrl K'` when omitted).
  final String? searchShortcutHint;

  /// Optional leading brand/title widget shown when back/forward are omitted.
  final bool showBrandTitle;

  /// Creates a [V2TitleBar].
  const V2TitleBar({
    super.key,
    required this.chrome,
    this.onBack,
    this.onForward,
    this.canGoBack = false,
    this.canGoForward = false,
    this.onSearchTap,
    this.searchShortcutHint,
    this.showBrandTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge([
      chrome.isFullScreen,
      chrome.isMaximized,
      chrome.isFocused,
    ]);

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        if (chrome.isFullScreen.value) {
          return const SizedBox.shrink(key: Key('v2_title_bar_hidden'));
        }

        final isMaximized = chrome.isMaximized.value;
        final isFocused = chrome.isFocused.value;
        final tokens = V2ThemeTokens.of(context);
        final showNav = onBack != null || onForward != null;

        return SizedBox(
          key: const Key('v2_title_bar'),
          height: V2Layout.titleBarHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final searchWidth = math.min(
                kV2TitleBarSearchMaxWidth,
                math.max(
                  kV2TitleBarSearchMinWidth,
                  constraints.maxWidth - kV2TitleBarSideReserveWidth,
                ),
              );

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Background drag & double-click maximize layer behind interactive children.
                  GestureDetector(
                    key: const Key('v2_title_bar_drag_region'),
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (_) => chrome.startDragging(),
                    onDoubleTap: chrome.toggleMaximize,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Start zone: Back/Forward navigation or app brand title
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: V2Layout.gutter,
                            end: V2Space.s2,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: showNav
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _V2TitleBarNavButton(
                                        key: const Key('v2_title_bar_back'),
                                        isForward: false,
                                        tooltip:
                                            context.t('shortcuts.navBack'),
                                        enabled: canGoBack && onBack != null,
                                        isWindowFocused: isFocused,
                                        onPressed: onBack,
                                      ),
                                      const SizedBox(width: V2Space.s1),
                                      _V2TitleBarNavButton(
                                        key: const Key('v2_title_bar_forward'),
                                        isForward: true,
                                        tooltip:
                                            context.t('shortcuts.navForward'),
                                        enabled:
                                            canGoForward && onForward != null,
                                        isWindowFocused: isFocused,
                                        onPressed: onForward,
                                      ),
                                    ],
                                  )
                                : showBrandTitle
                                    ? IgnorePointer(
                                        child: Text(
                                          context.t('app.name'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              tokens.typography.titleS.copyWith(
                                            color: isFocused
                                                ? tokens.textPrimary
                                                : tokens.textDisabled,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                          ),
                        ),
                      ),

                      // Center zone: Search well trigger (420 max width, centered on axis)
                      if (onSearchTap != null)
                        SizedBox(
                          width: searchWidth,
                          child: _V2TitleBarSearchWell(
                            key: const Key('v2_title_bar_search'),
                            hint: context.t('titleBar.searchHint'),
                            shortcutHint: searchShortcutHint,
                            isWindowFocused: isFocused,
                            onTap: onSearchTap!,
                          ),
                        ),

                      // End zone: Windows 11 caption buttons
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: V2CaptionButtons(
                            chrome: chrome,
                            isMaximized: isMaximized,
                            isFocused: isFocused,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _V2TitleBarNavButton extends StatefulWidget with ShortcutSensitiveControl {
  final bool isForward;
  final String tooltip;
  final bool enabled;
  final bool isWindowFocused;
  final VoidCallback? onPressed;

  const _V2TitleBarNavButton({
    super.key,
    required this.isForward,
    required this.tooltip,
    required this.enabled,
    required this.isWindowFocused,
    required this.onPressed,
  });

  @override
  State<_V2TitleBarNavButton> createState() => _V2TitleBarNavButtonState();
}

class _V2TitleBarNavButtonState extends State<_V2TitleBarNavButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  void _handleFocusChange(bool hasFocus) {
    if (!widget.enabled && hasFocus) return;
    if (_focused != hasFocus) {
      setState(() {
        _focused = hasFocus;
        if (!hasFocus) _pressed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final effectiveForward = isRtl ? !widget.isForward : widget.isForward;

    final Color? fill = !widget.enabled
        ? null
        : _pressed
            ? tokens.statePressed
            : (_hovered || _focused)
                ? tokens.stateHover
                : null;

    final Color iconColor = (!widget.enabled || !widget.isWindowFocused)
        ? tokens.textDisabled
        : (_hovered || _focused || _pressed)
            ? tokens.textPrimary
            : tokens.iconInactive;

    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    Widget buttonBox = Container(
      width: kV2TitleBarNavButtonSize,
      height: kV2TitleBarNavButtonSize,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(V2Radius.control),
      ),
      child: CustomPaint(
        foregroundPainter: widget.enabled && _focused
            ? V2ButtonChromePainter(
                radius: V2Radius.control,
                showFocusInnerShadow: true,
                focusShadowColor: focusShadowColor,
                focusInnerBorderColor: focusRimColor,
              )
            : null,
        child: Center(
          child: CustomPaint(
            size: const Size.square(kV2TitleBarNavIconSize),
            painter: _V2NavChevronPainter(
              pointRight: effectiveForward,
              color: iconColor,
            ),
          ),
        ),
      ),
    );

    if (widget.enabled && !motion.opacityOnly) {
      buttonBox = AnimatedScale(
        scale: _pressed
            ? tokens.pressScale
            : (_focused ? tokens.focusScale : 1.0),
        duration: motion.duration,
        curve: motion.curve,
        child: buttonBox,
      );
    }

    return Semantics(
      container: true,
      button: true,
      enabled: widget.enabled,
      label: widget.tooltip,
      child: V2Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: widget.enabled
              ? (_) => setState(() => _hovered = true)
              : null,
          onExit: widget.enabled
              ? (_) => setState(() {
                    _hovered = false;
                    _pressed = false;
                  })
              : null,
          child: FocusableActionDetector(
            enabled: widget.enabled,
            onFocusChange: _handleFocusChange,
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed?.call();
                  return null;
                },
              ),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (_) {
                  widget.onPressed?.call();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                // Absorb pan so nav buttons never trigger window drag.
              },
              onTapDown:
                  widget.enabled ? (_) => setState(() => _pressed = true) : null,
              onTapUp: widget.enabled
                  ? (_) => setState(() => _pressed = false)
                  : null,
              onTapCancel: widget.enabled
                  ? () => setState(() => _pressed = false)
                  : null,
              onTap: widget.enabled ? widget.onPressed : null,
              child: buttonBox,
            ),
          ),
        ),
      ),
    );
  }
}

class _V2NavChevronPainter extends CustomPainter {
  final bool pointRight;
  final Color color;

  const _V2NavChevronPainter({
    required this.pointRight,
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

    final path = Path();
    if (pointRight) {
      path
        ..moveTo(9.0 * scale, 6.0 * scale)
        ..lineTo(15.0 * scale, 12.0 * scale)
        ..lineTo(9.0 * scale, 18.0 * scale);
    } else {
      path
        ..moveTo(15.0 * scale, 6.0 * scale)
        ..lineTo(9.0 * scale, 12.0 * scale)
        ..lineTo(15.0 * scale, 18.0 * scale);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _V2NavChevronPainter oldDelegate) {
    return pointRight != oldDelegate.pointRight || color != oldDelegate.color;
  }
}

class _V2TitleBarSearchWell extends StatefulWidget
    with ShortcutSensitiveControl {
  final String hint;
  final String? shortcutHint;
  final bool isWindowFocused;
  final VoidCallback onTap;

  const _V2TitleBarSearchWell({
    super.key,
    required this.hint,
    this.shortcutHint,
    required this.isWindowFocused,
    required this.onTap,
  });

  @override
  State<_V2TitleBarSearchWell> createState() => _V2TitleBarSearchWellState();
}

class _V2TitleBarSearchWellState extends State<_V2TitleBarSearchWell> {
  bool _hovered = false;
  bool _focused = false;

  void _handleFocusChange(bool hasFocus) {
    if (_focused != hasFocus) {
      setState(() => _focused = hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final textColor =
        widget.isWindowFocused ? tokens.textSecondary : tokens.textDisabled;
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadowColor, focusRimColor) =
        resolveV2FocusInnerColors(tokens);

    return Semantics(
      container: true,
      button: true,
      label: widget.hint,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          onFocusChange: _handleFocusChange,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) {
              // Absorb pan so the search well never starts window dragging.
            },
            onTap: widget.onTap,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showChip = widget.shortcutHint != null &&
                    widget.shortcutHint!.isNotEmpty &&
                    constraints.maxWidth >= kV2TitleBarSearchChipMinWidth;

                Widget well = V2Surface(
                  kind: V2SurfaceKind.well,
                  height: kV2TitleBarSearchHeight,
                  borderRadius: V2Radius.controlLarge,
                  backgroundColor: (_hovered || _focused)
                      ? Color.alphaBlend(tokens.stateHover, tokens.well)
                      : null,
                  padding: EdgeInsets.zero,
                  child: CustomPaint(
                    foregroundPainter: _focused
                        ? V2ButtonChromePainter(
                            radius: V2Radius.controlLarge,
                            showFocusInnerShadow: true,
                            focusShadowColor: focusShadowColor,
                            focusInnerBorderColor: focusRimColor,
                          )
                        : null,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: V2Space.s3,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            size: kV2TitleBarSearchIconSize,
                            color: textColor,
                          ),
                          const SizedBox(width: V2Space.s2),
                          Expanded(
                            child: Text(
                              widget.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tokens.typography.body.copyWith(
                                color: textColor,
                              ),
                            ),
                          ),
                          if (showChip) ...[
                            const SizedBox(width: V2Space.s2),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 6.0,
                                  vertical: 1.0,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    kV2TitleBarSearchChipRadius,
                                  ),
                                  border: Border.all(
                                    color: tokens.borderDefault,
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  widget.shortcutHint!,
                                  style: tokens.typography.caption.copyWith(
                                    color: tokens.textTertiary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );

                if (!motion.opacityOnly) {
                  well = AnimatedScale(
                    scale: _focused ? tokens.focusScale : 1.0,
                    duration: motion.duration,
                    curve: motion.curve,
                    child: well,
                  );
                }
                return well;
              },
            ),
          ),
        ),
      ),
    );
  }
}
