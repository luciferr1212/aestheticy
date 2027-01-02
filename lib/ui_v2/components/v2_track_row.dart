import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/l10n/number_format.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_artwork.dart';
import 'v2_badges.dart';
import 'v2_button.dart';
import 'v2_track_table_header.dart';

export 'v2_track_table_header.dart';

/// Presentational track row (`48 px` height, `radius 8`, `padding 0 12`)
/// matching `Tracks.dc.html`, `Components.dc.html`, and `stage6-03` §4.
///
/// Supports normal, hover, selected, keyboard focus, now-playing (playing vs.
/// paused indicator), disabled/missing file, optional ADDED/album/quality
/// columns, read-only or editable rating stars, stop-after badge slot,
/// lyrics-timing badge slot, and trailing actions slot.
class V2TrackRow extends StatefulWidget with ShortcutSensitiveControl {
  /// 1-based track index displayed in the `#` column (localized via
  /// [LocalizedNumberContext]).
  final int index;

  /// Track title.
  final String title;

  /// Track artist.
  final String artist;

  /// Optional album title.
  final String? album;

  /// Optional formatted date-added label (shown when [showAdded] is true).
  final String? addedLabel;

  /// Optional technical quality label (e.g. `"FLAC"`, always LTR).
  final String? qualityLabel;

  /// Pre-formatted duration string (e.g. `"3:42"`).
  final String durationLabel;

  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Optional direct [ImageProvider] override.
  final ImageProvider? imageProvider;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Whether to render the ARTIST as a separate column (when width permits).
  /// When `false`, artist stacks as a sub-line below the title (`AlbumDetail.dc.html`).
  final bool showArtistColumn;

  /// Row height (defaults to `48.0` for `Tracks.dc.html`; `56.0` on `AlbumDetail.dc.html`).
  final double rowHeight;

  /// Whether to render the ALBUM column (when width permits).
  final bool showAlbum;

  /// Whether to render the ADDED column (when width permits).
  final bool showAdded;

  /// Whether to render the quality badge column (when width permits).
  final bool showQuality;

  /// Whether to render the 5-star rating slot (when width permits).
  final bool showRating;

  /// Current rating (`0..5`).
  final int rating;

  /// If non-null, rating stars are interactive; if null, read-only.
  final ValueChanged<int>? onRatingChanged;

  /// Optional stop-after-current badge text (uses [V2Badge.stopAfter]).
  final String? stopAfterLabel;

  /// Optional custom stop-after badge widget (overrides [stopAfterLabel]).
  final Widget? stopAfterBadge;

  /// Optional lyrics-timing badge text (uses [V2Badge.neutral]).
  final String? lyricsTimingLabel;

  /// Optional custom lyrics-timing badge widget (overrides [lyricsTimingLabel]).
  final Widget? lyricsTimingBadge;

  /// Optional trailing action widget(s) shown on hover/focus (e.g. more button).
  final Widget? actions;

  /// Optional always-visible action rendered inside the reserved trailing slot
  /// before [actions] (e.g. filled favourite heart on `V2FavouritesScreen`).
  final Widget? persistentAction;

  /// Whether this row is selected.
  final bool selected;

  /// Whether this row is the currently loaded / active track.
  final bool isNowPlaying;

  /// Whether the active track is currently playing (`true`) or paused (`false`).
  final bool isPlaying;

  /// Whether the underlying audio file is missing or unavailable.
  final bool isUnavailable;

  /// Single-tap callback (e.g. select).
  final VoidCallback? onTap;

  /// Double-tap callback (e.g. play from this track).
  final VoidCallback? onDoubleTap;

  /// Secondary-click callback (context menu).
  final VoidCallback? onSecondaryTap;

  /// Optional secondary-click callback with pointer position for anchored menus.
  final GestureTapDownCallback? onSecondaryTapDown;

  /// Optional callback when tapping the hover play icon in the index cell.
  final VoidCallback? onPlayPressed;

  /// Optional accessibility label for the row.
  final String? semanticLabel;

  /// Optional accessibility label for the rating star group.
  final String? ratingSemanticLabel;

  /// Optional external focus node.
  final FocusNode? focusNode;

  /// Creates a [V2TrackRow].
  const V2TrackRow({
    super.key,
    required this.index,
    required this.title,
    required this.artist,
    this.album,
    this.addedLabel,
    this.qualityLabel,
    required this.durationLabel,
    this.coverKey,
    this.imageProvider,
    this.coversDirectory,
    this.showArtistColumn = true,
    this.rowHeight = V2TrackTableMetrics.rowHeight,
    this.showAlbum = true,
    this.showAdded = true,
    this.showQuality = false,
    this.showRating = false,
    this.rating = 0,
    this.onRatingChanged,
    this.stopAfterLabel,
    this.stopAfterBadge,
    this.lyricsTimingLabel,
    this.lyricsTimingBadge,
    this.actions,
    this.persistentAction,
    this.selected = false,
    this.isNowPlaying = false,
    this.isPlaying = false,
    this.isUnavailable = false,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onSecondaryTapDown,
    this.onPlayPressed,
    this.semanticLabel,
    this.ratingSemanticLabel,
    this.focusNode,
  });

  @override
  State<V2TrackRow> createState() => _V2TrackRowState();
}

class _V2TrackRowState extends State<V2TrackRow> {
  bool _hovered = false;
  bool _focused = false;

  bool get _isInteractive =>
      !widget.isUnavailable &&
      (widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onPlayPressed != null);

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final unavailable = widget.isUnavailable;

    final Color? bg;
    Color? borderColor;
    double borderWidth = 0.0;
    if (unavailable) {
      bg = null;
    } else if (widget.selected) {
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

    final titleColor = unavailable
        ? tokens.textDisabled
        : widget.isNowPlaying
            ? tokens.accentText
            : tokens.textPrimary;
    final secondaryColor =
        unavailable ? tokens.textDisabled : tokens.textSecondary;

    final Widget? resolvedStopAfter = widget.stopAfterBadge ??
        (widget.stopAfterLabel != null && widget.stopAfterLabel!.isNotEmpty
            ? V2Badge.stopAfter(label: widget.stopAfterLabel!)
            : null);

    final Widget? resolvedLyricsTiming = widget.lyricsTimingBadge ??
        (widget.lyricsTimingLabel != null &&
                widget.lyricsTimingLabel!.isNotEmpty
            ? V2Badge.neutral(label: widget.lyricsTimingLabel!)
            : null);

    return Semantics(
      button: _isInteractive,
      selected: widget.selected,
      enabled: !unavailable,
      label: widget.semanticLabel ?? widget.title,
      excludeSemantics: widget.semanticLabel != null,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: !unavailable
            ? (_) {
                if (!_hovered) setState(() => _hovered = true);
              }
            : null,
        onExit: !unavailable
            ? (_) {
                if (_hovered) setState(() => _hovered = false);
              }
            : null,
        child: FocusableActionDetector(
          enabled: _isInteractive,
          focusNode: widget.focusNode,
          mouseCursor: SystemMouseCursors.basic,
          onFocusChange: (hasFocus) {
            if (_focused != hasFocus) {
              setState(() => _focused = hasFocus);
            }
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                (widget.onDoubleTap ?? widget.onPlayPressed ?? widget.onTap)
                    ?.call();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                (widget.onDoubleTap ?? widget.onPlayPressed ?? widget.onTap)
                    ?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: !unavailable ? widget.onTap : null,
            onDoubleTap: !unavailable ? widget.onDoubleTap : null,
            onSecondaryTap: widget.onSecondaryTap,
            onSecondaryTapDown: widget.onSecondaryTapDown,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final isCompact = w < 520;
                final gap = isCompact
                    ? V2TrackTableMetrics.compactGap
                    : V2TrackTableMetrics.columnGap;
                final idxW = isCompact
                    ? V2TrackTableMetrics.compactIndexWidth
                    : V2TrackTableMetrics.indexWidth;
                final showSeparateArtist =
                    widget.showArtistColumn && w >= 560;
                final effectiveAlbum =
                    widget.showAlbum && w >= 780 && widget.album != null;
                final effectiveAdded =
                    widget.showAdded && w >= 920 && widget.addedLabel != null;
                final effectiveQuality = widget.showQuality &&
                    w >= 1040 &&
                    widget.qualityLabel != null;
                final effectiveRating = widget.showRating && w >= 1140;
                final reserveActionsSlot = w >= 660;
                final showActionsVisual = !unavailable && (_hovered || _focused);
                final showTime = w >= 360;
                final (focusShadowColor, focusRimColor) =
                    resolveV2FocusInnerColors(tokens);

                Widget cover = V2Artwork(
                  name: widget.title,
                  size: V2TrackTableMetrics.coverSize,
                  coverKey: widget.coverKey,
                  imageProvider: widget.imageProvider,
                  coversDirectory: widget.coversDirectory,
                  radiusPreset: V2ArtworkRadius.row,
                  showShadow: false,
                );
                if (unavailable) {
                  cover = Opacity(
                    opacity: V2ComponentTokens.unavailableOpacity,
                    child: cover,
                  );
                }

                return Container(
                  height: widget.rowHeight,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(V2Radius.control),
                  ),
                  child: CustomPaint(
                    foregroundPainter: (borderWidth > 0 ||
                            (!unavailable && _focused))
                        ? V2ButtonChromePainter(
                            radius: V2Radius.control,
                            borderColor: borderColor,
                            borderWidth: borderWidth,
                            showFocusInnerShadow: !unavailable && _focused,
                            focusShadowColor: focusShadowColor,
                            focusInnerBorderColor: focusRimColor,
                          )
                        : null,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: V2TrackTableMetrics.horizontalPadding,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: idxW,
                            child: Center(
                              child: _buildIndexSlot(context, tokens),
                            ),
                          ),
                          SizedBox(width: gap),
                          cover,
                          SizedBox(width: gap),
                          Expanded(
                            flex: 15,
                            child: _buildTitleBlock(
                              tokens: tokens,
                              titleColor: titleColor,
                              secondaryColor: secondaryColor,
                              stackArtist: !showSeparateArtist,
                              stopAfter: resolvedStopAfter,
                              lyricsTiming: resolvedLyricsTiming,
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
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                          if (effectiveAlbum) ...[
                            SizedBox(width: gap),
                            Expanded(
                              flex: 10,
                              child: BidiText(
                                widget.album!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.typography.body.copyWith(
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                          if (effectiveAdded) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: V2TrackTableMetrics.addedWidth,
                              child: Text(
                                widget.addedLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.typography.bodyS.copyWith(
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                          if (effectiveQuality) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: V2TrackTableMetrics.qualityWidth,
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
                          if (effectiveRating) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: V2TrackTableMetrics.ratingWidth,
                              child: _V2RatingStars(
                                rating: widget.rating,
                                onChanged: unavailable
                                    ? null
                                    : widget.onRatingChanged,
                                semanticLabel: widget.ratingSemanticLabel,
                              ),
                            ),
                          ],
                          if (showTime) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: isCompact
                                  ? V2TrackTableMetrics.compactTimeWidth
                                  : V2TrackTableMetrics.timeWidth,
                              child: Text(
                                widget.durationLabel,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: tokens.typography.bodyS.copyWith(
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                          if (reserveActionsSlot) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: V2TrackTableMetrics.actionsWidth,
                              child: (widget.persistentAction != null ||
                                      widget.actions != null)
                                  ? Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      mainAxisSize: MainAxisSize.max,
                                      children: [
                                        if (widget.persistentAction != null)
                                          widget.persistentAction!,
                                        if (widget.persistentAction != null &&
                                            widget.actions != null)
                                          const SizedBox(width: V2Space.s1),
                                        if (widget.actions != null)
                                          IgnorePointer(
                                            ignoring: !showActionsVisual,
                                            child: Opacity(
                                              opacity:
                                                  showActionsVisual ? 1.0 : 0.0,
                                              child: widget.actions!,
                                            ),
                                          ),
                                      ],
                                    )
                                  : null,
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
    );
  }

  Widget _buildIndexSlot(BuildContext context, V2ThemeTokens tokens) {
    if (widget.isUnavailable) {
      return Icon(
        Icons.warning_amber_rounded,
        size: 14.0,
        color: tokens.textDisabled,
      );
    }
    if (widget.isNowPlaying) {
      return V2PlayingIndicator(isPlaying: widget.isPlaying);
    }
    if (_hovered || _focused) {
      final Widget playIcon = Icon(
        Icons.play_arrow_rounded,
        size: 16.0,
        color: tokens.textPrimary,
      );
      if (widget.onPlayPressed != null) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPlayPressed,
          child: SizedBox(
            width: V2Layout.minHitTarget,
            height: V2Layout.minHitTarget,
            child: Center(child: playIcon),
          ),
        );
      }
      return playIcon;
    }
    return Text(
      context.formatCountLocalized(widget.index),
      maxLines: 1,
      softWrap: false,
      style: tokens.typography.bodyS.copyWith(color: tokens.textSecondary),
    );
  }

  Widget _buildTitleBlock({
    required V2ThemeTokens tokens,
    required Color titleColor,
    required Color secondaryColor,
    required bool stackArtist,
    required Widget? stopAfter,
    required Widget? lyricsTiming,
  }) {
    final Widget titleRow = Row(
      children: [
        Flexible(
          child: BidiText(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.bodyL.copyWith(
              fontWeight: FontWeight.w600,
              color: titleColor,
            ),
          ),
        ),
        if (stopAfter != null) ...[
          const SizedBox(width: V2Space.s2),
          stopAfter,
        ],
        if (lyricsTiming != null) ...[
          const SizedBox(width: V2Space.s1),
          lyricsTiming,
        ],
      ],
    );

    if (!stackArtist) return titleRow;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleRow,
        BidiText(
          widget.artist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyS.copyWith(color: secondaryColor),
        ),
      ],
    );
  }
}

class _V2RatingStars extends StatelessWidget {
  final int rating;
  final ValueChanged<int>? onChanged;
  final String? semanticLabel;

  const _V2RatingStars({
    required this.rating,
    this.onChanged,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final clamped = rating.clamp(0, 5);
    final editable = onChanged != null;

    return Semantics(
      label: semanticLabel,
      value: '$clamped',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            editable
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged!(i == clamped ? 0 : i),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.basic,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.0),
                        child: Icon(
                          i <= clamped
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 14.0,
                          color: i <= clamped
                              ? tokens.accent
                              : tokens.textTertiary,
                        ),
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.0),
                    child: Icon(
                      i <= clamped
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 14.0,
                      color:
                          i <= clamped ? tokens.accent : tokens.textTertiary,
                    ),
                  ),
        ],
      ),
    );
  }
}
