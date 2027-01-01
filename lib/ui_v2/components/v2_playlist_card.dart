import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_artwork.dart';
import 'v2_button.dart';

/// Layout variant for [V2PlaylistCard].
enum V2PlaylistCardVariant {
  /// Square 1:1 card with 2×2 cover mosaic (`Playlists.dc.html` REFERENCE).
  square,

  /// Wide 16:9 card with 4-column cover mosaic strip (`PlaylistsWide.dc.html`).
  wide,
}

/// Lightweight cover reference passed into [V2PlaylistCard] mosaics.
class V2PlaylistCoverRef {
  /// Name used for deterministic placeholder colour & initials.
  final String name;

  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Optional direct [ImageProvider] override.
  final ImageProvider? imageProvider;

  /// Creates a [V2PlaylistCoverRef].
  const V2PlaylistCoverRef({
    required this.name,
    this.coverKey,
    this.imageProvider,
  });
}

/// Presentational playlist card supporting square (2×2 mosaic) and wide (16:9
/// 4-column strip) variants plus the optional smart-playlist pill badge
/// (`Playlists.dc.html`, `PlaylistsWide.dc.html`, `stage6-04`, `stage6-15`).
class V2PlaylistCard extends StatefulWidget with ShortcutSensitiveControl {
  /// Caller-supplied playlist name.
  final String title;

  /// Optional caller-supplied subtitle (e.g. `"28 tracks"`).
  final String? subtitle;

  /// Up to 4 cover references for the mosaic (repeats when 1..3; shows empty
  /// music-note tile when empty).
  final List<V2PlaylistCoverRef> covers;

  /// Square or wide variant.
  final V2PlaylistCardVariant variant;

  /// Whether this playlist is a smart playlist (renders the overlay badge).
  final bool isSmart;

  /// Caller-supplied localized smart badge label (required when [isSmart]).
  final String? smartBadgeLabel;

  /// Whether this card is selected (`2 px` accent ring).
  final bool selected;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Double-tap callback.
  final VoidCallback? onDoubleTap;

  /// Secondary-click callback.
  final VoidCallback? onSecondaryTap;

  /// Optional hover play button callback.
  final VoidCallback? onPlayPressed;

  /// Optional accessibility label for the hover play button.
  final String? playSemanticLabel;

  /// Optional accessibility label for the card.
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2PlaylistCard].
  const V2PlaylistCard({
    super.key,
    required this.title,
    this.subtitle,
    this.covers = const [],
    this.variant = V2PlaylistCardVariant.square,
    this.isSmart = false,
    this.smartBadgeLabel,
    this.selected = false,
    this.coversDirectory,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onPlayPressed,
    this.playSemanticLabel,
    this.semanticLabel,
    this.focusNode,
  });

  static const double _coverRadius = V2Radius.coverGrid;
  static const double _mosaicPadding = 6.0;
  static const double _mosaicGap = 4.0;
  static const double _coverToTitleGap = 10.0;
  static const double _smartBadgeHeight =
      V2ComponentTokens.badgeCoverChipHeight;
  static const double _smartBadgeRadius =
      V2ComponentTokens.badgeCoverChipRadius;
  static const double _smartBadgeInsetSquare = 8.0;
  static const double _smartBadgeInsetWide = 14.0;
  static const double _playInset = 10.0;

  @override
  State<V2PlaylistCard> createState() => _V2PlaylistCardState();
}

class _V2PlaylistCardState extends State<V2PlaylistCard> {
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

  List<V2PlaylistCoverRef> get _fourTiles {
    if (widget.covers.isEmpty) return const [];
    return List<V2PlaylistCoverRef>.generate(
      4,
      (i) => widget.covers[i % widget.covers.length],
    );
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

    final isWide = widget.variant == V2PlaylistCardVariant.wide;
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

    final Widget coverBox = AspectRatio(
      aspectRatio: isWide ? 16.0 / 9.0 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.surface2,
          borderRadius: BorderRadius.circular(V2PlaylistCard._coverRadius),
          boxShadow: tokens.elevation2.shadows,
        ),
        child: CustomPaint(
          foregroundPainter: V2ButtonChromePainter(
            radius: V2PlaylistCard._coverRadius,
            borderColor: widget.selected ? tokens.accent : tokens.borderDefault,
            borderWidth: widget.selected ? 2.0 : 1.0,
            showFocusInnerShadow: false,
            showKeyboardFocusRing: _focused && _showKeyboardRing,
            focusRingColor: tokens.stateFocusRing,
            focusGapColor: tokens.ground,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(V2PlaylistCard._coverRadius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(V2PlaylistCard._mosaicPadding),
                  child: _buildMosaic(tokens, isWide),
                ),
                if (widget.isSmart &&
                    widget.smartBadgeLabel != null &&
                    widget.smartBadgeLabel!.isNotEmpty)
                  PositionedDirectional(
                    start: isWide
                        ? V2PlaylistCard._smartBadgeInsetWide
                        : V2PlaylistCard._smartBadgeInsetSquare,
                    top: isWide
                        ? V2PlaylistCard._smartBadgeInsetWide
                        : V2PlaylistCard._smartBadgeInsetSquare,
                    child: _buildSmartBadge(tokens, widget.smartBadgeLabel!),
                  ),
                if (widget.onPlayPressed != null && showHoverChrome)
                  PositionedDirectional(
                    end: V2PlaylistCard._playInset,
                    bottom: V2PlaylistCard._playInset,
                    child: V2Button.icon(
                      icon: Icons.play_arrow_rounded,
                      semanticLabel: widget.playSemanticLabel ?? widget.title,
                      variant: V2ButtonVariant.primary,
                      size: V2ButtonSize.lg,
                      circular: true,
                      onPressed: widget.onPlayPressed,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final Widget animatedCover = AnimatedScale(
      scale: scale,
      duration: motion.duration,
      curve: motion.curve,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: liftY),
        duration: motion.duration,
        curve: motion.curve,
        builder: (context, dy, c) =>
            Transform.translate(offset: Offset(0.0, dy), child: c),
        child: coverBox,
      ),
    );

    final Widget card = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        animatedCover,
        const SizedBox(height: V2PlaylistCard._coverToTitleGap),
        BidiText(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyL.copyWith(
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
        if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
          const SizedBox(height: 1.0),
          BidiText(
            widget.subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.body.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: _isInteractive,
      selected: widget.selected,
      label: widget.semanticLabel ?? widget.title,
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

  Widget _buildMosaic(V2ThemeTokens tokens, bool isWide) {
    final tiles = _fourTiles;
    if (tiles.isEmpty) {
      return Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 32.0,
          color: tokens.textTertiary,
        ),
      );
    }

    Widget buildTile(V2PlaylistCoverRef ref) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.longestSide.clamp(24.0, 512.0);
          return ClipRRect(
            borderRadius: BorderRadius.circular(V2Radius.xs),
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: V2Artwork(
                name: ref.name,
                size: size,
                coverKey: ref.coverKey,
                imageProvider: ref.imageProvider,
                coversDirectory: widget.coversDirectory,
                radiusPreset: V2ArtworkRadius.row,
                showShadow: false,
              ),
            ),
          );
        },
      );
    }

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: V2PlaylistCard._mosaicGap),
            Expanded(child: buildTile(tiles[i])),
          ],
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildTile(tiles[0])),
              const SizedBox(width: V2PlaylistCard._mosaicGap),
              Expanded(child: buildTile(tiles[1])),
            ],
          ),
        ),
        const SizedBox(height: V2PlaylistCard._mosaicGap),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildTile(tiles[2])),
              const SizedBox(width: V2PlaylistCard._mosaicGap),
              Expanded(child: buildTile(tiles[3])),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSmartBadge(V2ThemeTokens tokens, String label) {
    return Container(
      height: V2PlaylistCard._smartBadgeHeight,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: V2ComponentTokens.badgeCoverChipPaddingX,
      ),
      decoration: BoxDecoration(
        color: tokens.badgeCoverScrim,
        borderRadius: BorderRadius.circular(V2PlaylistCard._smartBadgeRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 12.0,
            color: tokens.accentText,
          ),
          const SizedBox(width: V2Space.s1),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: tokens.accentText,
            ),
          ),
        ],
      ),
    );
  }
}
