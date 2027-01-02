import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_artwork.dart';
import 'v2_badges.dart';
import 'v2_button.dart';

/// Card layout variant for [V2AlbumCard].
enum V2AlbumCardVariant {
  /// Standard 1:1 square album card (`stage6-03`).
  square,

  /// Wide 16:9 album card (`AlbumsWide.dc.html`, `stage6-15`).
  wide,
}

/// Presentational album card supporting square (`1:1`) and wide (`16:9`)
/// variants, hover lift + scrim + play/more overlay, selected accent ring,
/// keyboard focus, unavailable state, and RTL mirroring.
class V2AlbumCard extends StatefulWidget with ShortcutSensitiveControl {
  /// Caller-supplied album title.
  final String title;

  /// Optional caller-supplied subtitle (e.g. `"Lena Marwan · 2024"`).
  final String? subtitle;

  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Optional direct [ImageProvider] override.
  final ImageProvider? imageProvider;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Square or wide variant.
  final V2AlbumCardVariant variant;

  /// Whether this card is selected (`2 px` accent ring).
  final bool selected;

  /// Whether this album is unavailable/offline (`0.45` cover opacity + offline
  /// badge, `text.disabled` text).
  final bool unavailable;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Double-tap callback.
  final VoidCallback? onDoubleTap;

  /// Secondary-click callback.
  final VoidCallback? onSecondaryTap;

  /// Optional hover play button callback.
  final VoidCallback? onPlayPressed;

  /// Optional hover more button callback.
  final VoidCallback? onMorePressed;

  /// Optional accessibility label for the play button.
  final String? playSemanticLabel;

  /// Optional accessibility label for the more button.
  final String? moreSemanticLabel;

  /// Optional accessibility label for the card.
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2AlbumCard].
  const V2AlbumCard({
    super.key,
    required this.title,
    this.subtitle,
    this.coverKey,
    this.imageProvider,
    this.coversDirectory,
    this.variant = V2AlbumCardVariant.square,
    this.selected = false,
    this.unavailable = false,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onPlayPressed,
    this.onMorePressed,
    this.playSemanticLabel,
    this.moreSemanticLabel,
    this.semanticLabel,
    this.focusNode,
  });

  static const double _coverRadius = V2Radius.coverGrid;
  static const double _coverToTitleGap = 10.0;
  static const double _playInset = 12.0;
  static const double _moreInset = 8.0;

  @override
  State<V2AlbumCard> createState() => _V2AlbumCardState();
}

class _V2AlbumCardState extends State<V2AlbumCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _isInteractive =>
      !widget.unavailable &&
      (widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onPlayPressed != null);

  void _activate() {
    if (!_isInteractive) return;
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

    final isWide = widget.variant == V2AlbumCardVariant.wide;
    final showHoverChrome = !widget.unavailable && (_hovered || _focused);
    final liftY = (showHoverChrome && !motion.opacityOnly)
        ? tokens.hoverCoverLiftY
        : 0.0;
    final double scale;
    if (motion.opacityOnly || widget.unavailable) {
      scale = 1.0;
    } else if (_pressed) {
      scale = tokens.pressScale;
    } else if (_focused) {
      scale = tokens.focusScale;
    } else {
      scale = 1.0;
    }

    Widget cover = AspectRatio(
      aspectRatio: isWide ? 16.0 / 9.0 : 1.0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxDim = constraints.biggest.longestSide.clamp(40.0, 640.0);
          Widget art = ClipRRect(
            borderRadius: BorderRadius.circular(V2AlbumCard._coverRadius),
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: V2Artwork(
                name: widget.title,
                size: maxDim,
                coverKey: widget.coverKey,
                imageProvider: widget.imageProvider,
                coversDirectory: widget.coversDirectory,
                radiusPreset: V2ArtworkRadius.grid,
                showShadow: false,
              ),
            ),
          );

          if (widget.unavailable) {
            art = Opacity(
              opacity: V2ComponentTokens.unavailableOpacity,
              child: art,
            );
          }

          final (focusShadow, focusRim) = resolveV2FocusInnerColors(tokens);

          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(V2AlbumCard._coverRadius),
              boxShadow: tokens.elevation2.shadows,
            ),
            child: CustomPaint(
              foregroundPainter: V2ButtonChromePainter(
                radius: V2AlbumCard._coverRadius,
                borderColor:
                    widget.selected ? tokens.accent : tokens.borderDefault,
                borderWidth: widget.selected ? 2.0 : 1.0,
                showFocusInnerShadow: !widget.unavailable && _focused,
                focusShadowColor: focusShadow,
                focusInnerBorderColor: focusRim,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(V2AlbumCard._coverRadius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    art,
                    if (showHoverChrome)
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              stops: const [0.0, 0.55],
                              colors: [
                                tokens.badgeCoverScrim,
                                tokens.ground.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (widget.unavailable)
                      Center(
                        child: Icon(
                          Icons.cloud_off_rounded,
                          size: 28.0,
                          color: tokens.textDisabled,
                        ),
                      ),
                    if (showHoverChrome && widget.onPlayPressed != null)
                      PositionedDirectional(
                        start: V2AlbumCard._playInset,
                        bottom: V2AlbumCard._playInset,
                        child: V2Button.icon(
                          icon: Icons.play_arrow_rounded,
                          semanticLabel:
                              widget.playSemanticLabel ?? widget.title,
                          variant: V2ButtonVariant.primary,
                          size: V2ButtonSize.lg,
                          circular: true,
                          onPressed: widget.onPlayPressed,
                        ),
                      ),
                    if (showHoverChrome && widget.onMorePressed != null)
                      PositionedDirectional(
                        end: V2AlbumCard._moreInset,
                        bottom: V2AlbumCard._moreInset,
                        child: V2Button.icon(
                          icon: Icons.more_horiz_rounded,
                          semanticLabel:
                              widget.moreSemanticLabel ?? widget.title,
                          variant: V2ButtonVariant.ghost,
                          size: V2ButtonSize.md,
                          onPressed: widget.onMorePressed,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    cover = AnimatedScale(
      scale: scale,
      duration: motion.duration,
      curve: motion.curve,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: liftY),
        duration: motion.duration,
        curve: motion.curve,
        builder: (context, dy, c) =>
            Transform.translate(offset: Offset(0.0, dy), child: c),
        child: cover,
      ),
    );

    final titleColor =
        widget.unavailable ? tokens.textDisabled : tokens.textPrimary;
    final subtitleColor =
        widget.unavailable ? tokens.textDisabled : tokens.textSecondary;

    final Widget card = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cover,
        const SizedBox(height: V2AlbumCard._coverToTitleGap),
        BidiText(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyL.copyWith(
            fontWeight: FontWeight.w600,
            color: titleColor,
          ),
        ),
        if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
          const SizedBox(height: 1.0),
          BidiText(
            widget.subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.body.copyWith(color: subtitleColor),
          ),
        ],
      ],
    );

    return Semantics(
      button: _isInteractive,
      selected: widget.selected,
      enabled: !widget.unavailable,
      label: widget.semanticLabel ?? widget.title,
      excludeSemantics: widget.semanticLabel != null,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: !widget.unavailable
            ? (_) {
                if (!_hovered) setState(() => _hovered = true);
              }
            : null,
        onExit: !widget.unavailable
            ? (_) {
                if (_hovered) setState(() => _hovered = false);
              }
            : null,
        child: FocusableActionDetector(
          enabled: _isInteractive,
          focusNode: widget.focusNode,
          mouseCursor: SystemMouseCursors.basic,
          onFocusChange: (hasFocus) {
            setState(() {
              _focused = hasFocus;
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
            onTap: !widget.unavailable ? widget.onTap : null,
            onDoubleTap: !widget.unavailable ? widget.onDoubleTap : null,
            onSecondaryTap: widget.onSecondaryTap,
            child: card,
          ),
        ),
      ),
    );
  }
}

/// Presentational album list row matching `AlbumsList.dc.html` (REFERENCE):
/// height `56`, radius `8`, padding `0 12`, gap `16`, columns:
/// cover `40` (r6) | title (`1.5fr`) | artist (`1fr`) | year (`64`) |
/// tracks (`72`) | quality (`104`) | time (`72`), collapsing gracefully on
/// narrow widths (`320..1600`) with zero overflow.
class V2AlbumListRow extends StatefulWidget with ShortcutSensitiveControl {
  /// Caller-supplied album title.
  final String title;

  /// Caller-supplied artist name.
  final String artist;

  /// Optional year label (e.g. `"2024"`).
  final String? yearLabel;

  /// Optional tracks label (e.g. `"8 tracks"`).
  final String? tracksLabel;

  /// Optional technical quality label (e.g. `"FLAC 24/96"`, always LTR).
  final String? qualityLabel;

  /// Optional duration label (e.g. `"32 min"`).
  final String? durationLabel;

  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Optional direct [ImageProvider] override.
  final ImageProvider? imageProvider;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Whether this row is selected.
  final bool selected;

  /// Whether this album is currently playing (sand tint, sand title, 3-bar eq).
  final bool isNowPlaying;

  /// Tap callback.
  final VoidCallback? onTap;

  /// Double-tap callback.
  final VoidCallback? onDoubleTap;

  /// Secondary-click callback.
  final VoidCallback? onSecondaryTap;

  /// Optional hover more-actions button callback.
  final VoidCallback? onMorePressed;

  /// Optional accessibility label for the more button.
  final String? moreSemanticLabel;

  /// Optional accessibility label for the row.
  final String? semanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2AlbumListRow].
  const V2AlbumListRow({
    super.key,
    required this.title,
    required this.artist,
    this.yearLabel,
    this.tracksLabel,
    this.qualityLabel,
    this.durationLabel,
    this.coverKey,
    this.imageProvider,
    this.coversDirectory,
    this.selected = false,
    this.isNowPlaying = false,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onMorePressed,
    this.moreSemanticLabel,
    this.semanticLabel,
    this.focusNode,
  });

  static const double rowHeight = 56.0;
  static const double coverSize = 40.0;
  static const double colGap = V2Space.s4;
  static const double yearColWidth = 64.0;
  static const double tracksColWidth = 72.0;
  static const double qualityColWidth = 104.0;
  static const double actionsColWidth = V2Layout.controlHeightMd;
  static const double timeColWidth = 72.0;

  @override
  State<V2AlbumListRow> createState() => _V2AlbumListRowState();
}

class _V2AlbumListRowState extends State<V2AlbumListRow> {
  bool _hovered = false;
  bool _focused = false;

  bool get _isInteractive =>
      widget.onTap != null || widget.onDoubleTap != null;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final (focusShadow, focusRim) = resolveV2FocusInnerColors(tokens);

    final Color? bg;
    Color? borderColor;
    double borderWidth = 0.0;
    if (widget.selected) {
      bg = tokens.tintSelectedRow;
      borderColor = tokens.tintSelectedRowRing;
      borderWidth = 1.0;
    } else if (widget.isNowPlaying) {
      bg = tokens.tintNowPlayingRow;
    } else if (_hovered || _focused) {
      bg = tokens.stateHover;
    } else {
      bg = null;
    }

    final titleColor =
        widget.isNowPlaying ? tokens.accentText : tokens.textPrimary;
    final showActionsVisual =
        (_hovered || _focused) && widget.onMorePressed != null;

    return Semantics(
      button: _isInteractive,
      selected: widget.selected,
      label: widget.semanticLabel ?? widget.title,
      excludeSemantics: widget.semanticLabel != null,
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
            setState(() => _focused = hasFocus);
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                (widget.onDoubleTap ?? widget.onTap)?.call();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                (widget.onDoubleTap ?? widget.onTap)?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onDoubleTap: widget.onDoubleTap,
            onSecondaryTap: widget.onSecondaryTap,
            child: AnimatedScale(
              scale: (_focused && !motion.opacityOnly)
                  ? tokens.focusScale
                  : 1.0,
              duration: motion.duration,
              curve: motion.curve,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final showYear = width >= 820 && widget.yearLabel != null;
                  final showQuality =
                      width >= 720 && widget.qualityLabel != null;
                  final showTracks = width >= 600 && widget.tracksLabel != null;
                  final showSeparateArtist = width >= 460;
                  final showTime = width >= 360 && widget.durationLabel != null;
                  final gap = width >= 520 ? V2AlbumListRow.colGap : V2Space.s3;

                  return Container(
                    height: V2AlbumListRow.rowHeight,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(V2Radius.control),
                    ),
                    child: CustomPaint(
                      foregroundPainter: (borderWidth > 0 || _focused)
                          ? V2ButtonChromePainter(
                              radius: V2Radius.control,
                              borderColor: borderColor,
                              borderWidth: borderWidth,
                              showFocusInnerShadow: _focused,
                              focusShadowColor: focusShadow,
                              focusInnerBorderColor: focusRim,
                            )
                          : null,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: V2Space.s3,
                        ),
                        child: Row(
                          children: [
                            V2Artwork(
                              name: widget.title,
                              size: V2AlbumListRow.coverSize,
                              coverKey: widget.coverKey,
                              imageProvider: widget.imageProvider,
                              coversDirectory: widget.coversDirectory,
                              radiusPreset: V2ArtworkRadius.row,
                              showShadow: false,
                            ),
                            SizedBox(width: gap),
                            Expanded(
                              flex: 15,
                              child: showSeparateArtist
                                  ? Row(
                                      children: [
                                        Flexible(
                                          child: BidiText(
                                            widget.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tokens.typography.bodyL
                                                .copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: titleColor,
                                            ),
                                          ),
                                        ),
                                        if (widget.isNowPlaying) ...[
                                          const SizedBox(width: V2Space.s2),
                                          _AlbumEqBars(color: tokens.accent),
                                        ],
                                      ],
                                    )
                                  : Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        BidiText(
                                          widget.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              tokens.typography.bodyL.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: titleColor,
                                          ),
                                        ),
                                        BidiText(
                                          widget.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              tokens.typography.bodyS.copyWith(
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            if (showSeparateArtist) ...[
                              SizedBox(width: gap),
                              Expanded(
                                flex: 10,
                                child: BidiText(
                                  widget.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.typography.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                            if (showYear) ...[
                              SizedBox(width: gap),
                              SizedBox(
                                width: V2AlbumListRow.yearColWidth,
                                child: Text(
                                  widget.yearLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.typography.bodyS.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                            if (showTracks) ...[
                              SizedBox(width: gap),
                              SizedBox(
                                width: V2AlbumListRow.tracksColWidth,
                                child: Text(
                                  widget.tracksLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.typography.bodyS.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                            if (showQuality) ...[
                              SizedBox(width: gap),
                              SizedBox(
                                width: V2AlbumListRow.qualityColWidth,
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: V2Badge.neutral(
                                      label: widget.qualityLabel!,
                                      forceLtr: true,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            // Always reserve trailing actions slot so columns
                            // stay aligned across rest, hover, and selected rows.
                            const SizedBox(width: V2Space.s2),
                            SizedBox(
                              width: V2AlbumListRow.actionsColWidth,
                              height: V2AlbumListRow.actionsColWidth,
                              child: widget.onMorePressed != null
                                  ? IgnorePointer(
                                      ignoring: !showActionsVisual,
                                      child: Opacity(
                                        opacity:
                                            showActionsVisual ? 1.0 : 0.0,
                                        child: V2Button.icon(
                                          icon: Icons.more_horiz_rounded,
                                          semanticLabel:
                                              widget.moreSemanticLabel ??
                                                  widget.title,
                                          variant: V2ButtonVariant.ghost,
                                          size: V2ButtonSize.md,
                                          onPressed: widget.onMorePressed,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            if (showTime) ...[
                              SizedBox(width: gap),
                              SizedBox(
                                width: width >= 520
                                    ? V2AlbumListRow.timeColWidth
                                    : 52.0,
                                child: Text(
                                  widget.durationLabel!,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: tokens.typography.bodyS.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlbumEqBars extends StatelessWidget {
  final Color color;

  const _AlbumEqBars({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12.0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(width: 2.0, height: 6.0, color: color),
          const SizedBox(width: 2.0),
          Container(width: 2.0, height: 12.0, color: color),
          const SizedBox(width: 2.0),
          Container(width: 2.0, height: 8.0, color: color),
        ],
      ),
    );
  }
}
