import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_artwork.dart';
import 'v2_button.dart';

/// Avatar/cover shape for [V2ArtistCard] (`ArtistsList.dc.html`, `stage6-03`).
enum V2ArtistCardShape {
  /// Default circular cover with centered name and metadata.
  circle,

  /// Rounded square (`radius 12`) cover with start-aligned name and metadata.
  square,
}

/// Presentational artist card matching `ArtistsList.dc.html` & `stage6-03` §2.
///
/// Reuses [V2Artwork] (including deterministic hash initials tiles when no
/// image is present) and [V2Button.icon] for the hover play button.
class V2ArtistCard extends StatefulWidget with ShortcutSensitiveControl {
  /// Caller-supplied artist name.
  final String name;

  /// Optional caller-supplied subtitle (e.g. `"6 albums · 84 tracks"`).
  final String? subtitle;

  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Optional direct [ImageProvider] override.
  final ImageProvider? imageProvider;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Circle (default) or square cover variant.
  final V2ArtistCardShape shape;

  /// Whether this card is selected (`2 px` accent ring).
  final bool selected;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Double-tap callback.
  final VoidCallback? onDoubleTap;

  /// Secondary-click (context menu) callback.
  final VoidCallback? onSecondaryTap;

  /// Optional hover play button callback.
  final VoidCallback? onPlayPressed;

  /// Optional accessibility label for the hover play button.
  final String? playSemanticLabel;

  /// Optional accessibility label for the card.
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2ArtistCard].
  const V2ArtistCard({
    super.key,
    required this.name,
    this.subtitle,
    this.coverKey,
    this.imageProvider,
    this.coversDirectory,
    this.shape = V2ArtistCardShape.circle,
    this.selected = false,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onPlayPressed,
    this.playSemanticLabel,
    this.semanticLabel,
    this.focusNode,
  });

  static const double _coverToTitleGap = 10.0;
  static const double _playInset = 12.0;

  @override
  State<V2ArtistCard> createState() => _V2ArtistCardState();
}

class _V2ArtistCardState extends State<V2ArtistCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

  bool get _isInteractive =>
      widget.onTap != null ||
      widget.onDoubleTap != null ||
      widget.onPlayPressed != null;

  void _activate() {
    if (widget.onDoubleTap != null) {
      widget.onDoubleTap!.call();
    } else if (widget.onTap != null) {
      widget.onTap!.call();
    } else {
      widget.onPlayPressed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );

    final isCircle = widget.shape == V2ArtistCardShape.circle;
    final showHoverChrome = _hovered || _focused;
    final liftY = (showHoverChrome && !motion.opacityOnly)
        ? tokens.hoverCoverLiftY
        : 0.0;
    final double scale;
    if (motion.opacityOnly) {
      scale = 1.0;
    } else if (_pressed) {
      scale = tokens.pressScale;
    } else if (_focused) {
      scale = tokens.focusScale;
    } else {
      scale = 1.0;
    }

    final Widget cover = AspectRatio(
      aspectRatio: 1.0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide.clamp(40.0, 600.0);
          final radius = isCircle ? side * 0.5 : V2Radius.coverGrid;

          Widget art = isCircle
              ? V2Artwork.round(
                  name: widget.name,
                  size: side,
                  coverKey: widget.coverKey,
                  imageProvider: widget.imageProvider,
                  coversDirectory: widget.coversDirectory,
                )
              : V2Artwork(
                  name: widget.name,
                  size: side,
                  coverKey: widget.coverKey,
                  imageProvider: widget.imageProvider,
                  coversDirectory: widget.coversDirectory,
                  radiusPreset: V2ArtworkRadius.grid,
                );

          if (widget.selected || (_focused && _showKeyboardRing)) {
            art = CustomPaint(
              foregroundPainter: V2ButtonChromePainter(
                radius: radius,
                borderColor: widget.selected ? tokens.accent : null,
                borderWidth: widget.selected ? 2.0 : 0.0,
                showFocusInnerShadow: false,
                showKeyboardFocusRing: _focused && _showKeyboardRing,
                focusRingColor: tokens.stateFocusRing,
                focusGapColor: tokens.ground,
              ),
              child: art,
            );
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              art,
              if (widget.onPlayPressed != null && showHoverChrome)
                PositionedDirectional(
                  start: V2ArtistCard._playInset,
                  bottom: V2ArtistCard._playInset,
                  child: V2Button.icon(
                    icon: Icons.play_arrow_rounded,
                    semanticLabel: widget.playSemanticLabel ?? widget.name,
                    variant: V2ButtonVariant.primary,
                    size: V2ButtonSize.lg,
                    circular: true,
                    onPressed: widget.onPlayPressed,
                  ),
                ),
            ],
          );
        },
      ),
    );

    final Widget liftedCover = _V2HoverLiftScale(
      offsetY: liftY,
      scale: scale,
      duration: motion.duration,
      curve: motion.curve,
      child: cover,
    );

    final textAlign = isCircle ? TextAlign.center : TextAlign.start;

    final Widget card = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isCircle ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      children: [
        liftedCover,
        const SizedBox(height: V2ArtistCard._coverToTitleGap),
        BidiText(
          widget.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: tokens.typography.bodyL.copyWith(
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
          BidiText(
            widget.subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: tokens.typography.body.copyWith(
              color: tokens.textSecondary,
            ),
          ),
      ],
    );

    return Semantics(
      button: _isInteractive,
      selected: widget.selected,
      label: widget.semanticLabel ?? widget.name,
      excludeSemantics: widget.semanticLabel != null,
      child: Listener(
        onPointerDown: (_) {
          _pointerDown = true;
          if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
        },
        onPointerUp: (_) => _pointerDown = false,
        onPointerCancel: (_) => _pointerDown = false,
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: (_) {
            if (!_hovered) setState(() => _hovered = true);
          },
          onExit: (_) {
            if (_hovered) setState(() => _hovered = false);
          },
          child: FocusableActionDetector(
            enabled: _isInteractive,
            focusNode: widget.focusNode,
            mouseCursor: SystemMouseCursors.basic,
            onFocusChange: (hasFocus) {
              final isTrad = FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional;
              setState(() {
                _focused = hasFocus;
                _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
                if (!hasFocus) _pressed = false;
              });
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  _activate();
                  return null;
                },
              ),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (_) {
                  _activate();
                  return null;
                },
              ),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown:
                  _isInteractive ? (_) => setState(() => _pressed = true) : null,
              onTapUp: _isInteractive
                  ? (_) => setState(() => _pressed = false)
                  : null,
              onTapCancel: _isInteractive
                  ? () => setState(() => _pressed = false)
                  : null,
              onTap: widget.onTap,
              onDoubleTap: widget.onDoubleTap,
              onSecondaryTap: widget.onSecondaryTap,
              child: card,
            ),
          ),
        ),
      ),
    );
  }
}

/// Transform-only lift + press-scale wrapper.
class _V2HoverLiftScale extends StatelessWidget {
  final double offsetY;
  final double scale;
  final Duration duration;
  final Curve curve;
  final Widget child;

  const _V2HoverLiftScale({
    required this.offsetY,
    required this.scale,
    required this.duration,
    required this.curve,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: scale,
      duration: duration,
      curve: curve,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: offsetY),
        duration: duration,
        curve: curve,
        builder: (context, dy, c) =>
            Transform.translate(offset: Offset(0.0, dy), child: c),
        child: child,
      ),
    );
  }
}
