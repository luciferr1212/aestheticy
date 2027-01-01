import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/l10n/number_format.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_artwork.dart';
import 'v2_badges.dart';
import 'v2_button.dart';

/// Sortable columns for [V2TrackTableHeader] & [V2TrackRow].
enum V2TrackColumn {
  trackNumber,
  title,
  artist,
  album,
  added,
  quality,
  duration,
}

/// Static 3-bar equaliser (playing) or pause icon (paused) matching
/// `Tracks.dc.html` & `Components.dc.html` (`2 px` bars, `6/12/8` heights,
/// `2 px` gap, `accent` colour).
class V2PlayingIndicator extends StatelessWidget {
  /// Whether playback is currently active (`true` = 3-bar eq, `false` = pause).
  final bool isPlaying;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2PlayingIndicator].
  const V2PlayingIndicator({
    super.key,
    required this.isPlaying,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final Widget glyph = isPlaying
        ? SizedBox(
            height: 12.0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(width: 2.0, height: 6.0, color: tokens.accent),
                const SizedBox(width: 2.0),
                Container(width: 2.0, height: 12.0, color: tokens.accent),
                const SizedBox(width: 2.0),
                Container(width: 2.0, height: 8.0, color: tokens.accent),
              ],
            ),
          )
        : Icon(Icons.pause_rounded, size: 14.0, color: tokens.accent);

    if (semanticLabel != null) {
      return Semantics(label: semanticLabel, child: glyph);
    }
    return glyph;
  }
}

/// Shared column-width constants from `Tracks.dc.html` (`36px 40px 1.5fr 1fr
/// 1fr 110px 56px`, gap `16`, padding `0 12`).
abstract final class V2TrackTableMetrics {
  static const double headerHeight = 36.0;
  static const double rowHeight = 48.0;
  static const double horizontalPadding = V2Space.s3;
  static const double columnGap = V2Space.s4;
  static const double compactGap = V2Space.s3;
  static const double indexWidth = 36.0;
  static const double compactIndexWidth = 28.0;
  static const double coverSize = 40.0;
  static const double addedWidth = 110.0;
  static const double qualityWidth = 88.0;
  static const double ratingWidth = 80.0;
  static const double timeWidth = 56.0;
  static const double compactTimeWidth = 44.0;
  static const double actionsWidth = 68.0;
}

/// Presentational sortable table header matching `Tracks.dc.html` & `stage6-03`.
///
/// Mirrors [V2TrackRow]'s responsive breakpoints so header cells and row
/// columns stay aligned across widths `320..1600`.
class V2TrackTableHeader extends StatelessWidget {
  /// Caller-supplied localized header labels.
  final String indexLabel;
  final String titleLabel;
  final String artistLabel;
  final String albumLabel;
  final String addedLabel;
  final String qualityLabel;
  final String durationLabel;

  /// Optional visibility flags matching [V2TrackRow].
  final bool showAlbum;
  final bool showAdded;
  final bool showQuality;
  final bool showRating;
  final bool showActions;

  /// Currently sorted column, if any.
  final V2TrackColumn? sortColumn;

  /// Whether the active sort is ascending (`true` = chevron up, `false` = down).
  final bool sortAscending;

  /// Called when a sortable header cell is tapped.
  final ValueChanged<V2TrackColumn>? onSort;

  /// Creates a [V2TrackTableHeader].
  const V2TrackTableHeader({
    super.key,
    this.indexLabel = '#',
    required this.titleLabel,
    required this.artistLabel,
    required this.albumLabel,
    this.addedLabel = '',
    this.qualityLabel = '',
    required this.durationLabel,
    this.showAlbum = true,
    this.showAdded = true,
    this.showQuality = false,
    this.showRating = false,
    this.showActions = false,
    this.sortColumn,
    this.sortAscending = true,
    this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final isCompact = w < 520;
        final gap = isCompact
            ? V2TrackTableMetrics.compactGap
            : V2TrackTableMetrics.columnGap;
        final idxW = isCompact
            ? V2TrackTableMetrics.compactIndexWidth
            : V2TrackTableMetrics.indexWidth;
        final showSeparateArtist = w >= 560;
        final effectiveAlbum = showAlbum && w >= 780;
        final effectiveAdded = showAdded && w >= 920;
        final effectiveQuality = showQuality && w >= 1040;
        final effectiveRating = showRating && w >= 1140;
        final effectiveActions = showActions && w >= 660;
        final showTime = w >= 360;

        return Container(
          height: V2TrackTableMetrics.headerHeight,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: V2TrackTableMetrics.horizontalPadding,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: tokens.borderDefault, width: 1.0),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: idxW,
                child: _HeaderCell(
                  label: indexLabel,
                  column: V2TrackColumn.trackNumber,
                  alignment: Alignment.center,
                  active: sortColumn == V2TrackColumn.trackNumber,
                  ascending: sortAscending,
                  onSort: onSort,
                ),
              ),
              SizedBox(width: gap),
              const SizedBox(width: V2TrackTableMetrics.coverSize),
              SizedBox(width: gap),
              Expanded(
                flex: 15,
                child: _HeaderCell(
                  label: titleLabel,
                  column: V2TrackColumn.title,
                  alignment: AlignmentDirectional.centerStart,
                  active: sortColumn == V2TrackColumn.title,
                  ascending: sortAscending,
                  onSort: onSort,
                ),
              ),
              if (showSeparateArtist) ...[
                SizedBox(width: gap),
                Expanded(
                  flex: 10,
                  child: _HeaderCell(
                    label: artistLabel,
                    column: V2TrackColumn.artist,
                    alignment: AlignmentDirectional.centerStart,
                    active: sortColumn == V2TrackColumn.artist,
                    ascending: sortAscending,
                    onSort: onSort,
                  ),
                ),
              ],
              if (effectiveAlbum) ...[
                SizedBox(width: gap),
                Expanded(
                  flex: 10,
                  child: _HeaderCell(
                    label: albumLabel,
                    column: V2TrackColumn.album,
                    alignment: AlignmentDirectional.centerStart,
                    active: sortColumn == V2TrackColumn.album,
                    ascending: sortAscending,
                    onSort: onSort,
                  ),
                ),
              ],
              if (effectiveAdded) ...[
                SizedBox(width: gap),
                SizedBox(
                  width: V2TrackTableMetrics.addedWidth,
                  child: _HeaderCell(
                    label: addedLabel,
                    column: V2TrackColumn.added,
                    alignment: AlignmentDirectional.centerStart,
                    active: sortColumn == V2TrackColumn.added,
                    ascending: sortAscending,
                    onSort: onSort,
                  ),
                ),
              ],
              if (effectiveQuality) ...[
                SizedBox(width: gap),
                SizedBox(
                  width: V2TrackTableMetrics.qualityWidth,
                  child: _HeaderCell(
                    label: qualityLabel,
                    column: V2TrackColumn.quality,
                    alignment: AlignmentDirectional.centerStart,
                    active: sortColumn == V2TrackColumn.quality,
                    ascending: sortAscending,
                    onSort: onSort,
                  ),
                ),
              ],
              if (effectiveRating) ...[
                SizedBox(width: gap),
                const SizedBox(width: V2TrackTableMetrics.ratingWidth),
              ],
              if (showTime) ...[
                SizedBox(width: gap),
                SizedBox(
                  width: isCompact
                      ? V2TrackTableMetrics.compactTimeWidth
                      : V2TrackTableMetrics.timeWidth,
                  child: _HeaderCell(
                    label: durationLabel,
                    column: V2TrackColumn.duration,
                    alignment: AlignmentDirectional.centerEnd,
                    active: sortColumn == V2TrackColumn.duration,
                    ascending: sortAscending,
                    onSort: onSort,
                  ),
                ),
              ],
              if (effectiveActions) ...[
                SizedBox(width: gap),
                const SizedBox(width: V2TrackTableMetrics.actionsWidth),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HeaderCell extends StatefulWidget {
  final String label;
  final V2TrackColumn column;
  final AlignmentGeometry alignment;
  final bool active;
  final bool ascending;
  final ValueChanged<V2TrackColumn>? onSort;

  const _HeaderCell({
    required this.label,
    required this.column,
    required this.alignment,
    required this.active,
    required this.ascending,
    this.onSort,
  });

  @override
  State<_HeaderCell> createState() => _HeaderCellState();
}

class _HeaderCellState extends State<_HeaderCell> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final displayText = tokens.typography.uppercaseOverline
        ? widget.label.toUpperCase()
        : widget.label;
    final color = (widget.active || _hovered)
        ? tokens.textPrimary
        : tokens.textTertiary;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            displayText,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.overline.copyWith(color: color),
          ),
        ),
        if (widget.active) ...[
          const SizedBox(width: V2Space.s1),
          Icon(
            widget.ascending
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            size: 14.0,
            color: tokens.textPrimary,
          ),
        ],
      ],
    );

    final Widget aligned = Align(alignment: widget.alignment, child: content);

    if (widget.onSort == null) return aligned;

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onSort?.call(widget.column),
          child: SizedBox(
            height: V2TrackTableMetrics.headerHeight,
            child: aligned,
          ),
        ),
      ),
    );
  }
}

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

  /// Optional trailing action widget(s) (e.g. favourite/more icon buttons).
  final Widget? actions;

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
    this.selected = false,
    this.isNowPlaying = false,
    this.isPlaying = false,
    this.isUnavailable = false,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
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
  bool _pointerDown = false;
  bool _showKeyboardRing = false;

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
      bg = tokens.accentSubtle;
      borderColor = tokens.accent.withValues(alpha: 0.28);
      borderWidth = 1.0;
    } else if (widget.isNowPlaying) {
      bg = tokens.accentSubtle;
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
      child: Listener(
        onPointerDown: (_) {
          _pointerDown = true;
          if (_showKeyboardRing) setState(() => _showKeyboardRing = false);
        },
        onPointerUp: (_) => _pointerDown = false,
        onPointerCancel: (_) => _pointerDown = false,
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
              final isTrad = FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional;
              setState(() {
                _focused = hasFocus;
                _showKeyboardRing = hasFocus && isTrad && !_pointerDown;
              });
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
                  final showSeparateArtist = w >= 560;
                  final effectiveAlbum =
                      widget.showAlbum && w >= 780 && widget.album != null;
                  final effectiveAdded =
                      widget.showAdded && w >= 920 && widget.addedLabel != null;
                  final effectiveQuality = widget.showQuality &&
                      w >= 1040 &&
                      widget.qualityLabel != null;
                  final effectiveRating = widget.showRating && w >= 1140;
                  final effectiveActions = widget.actions != null && w >= 660;
                  final showTime = w >= 360;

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
                    cover = Opacity(opacity: 0.45, child: cover);
                  }

                  return Container(
                    height: V2TrackTableMetrics.rowHeight,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: V2TrackTableMetrics.horizontalPadding,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(V2Radius.control),
                    ),
                    child: CustomPaint(
                      foregroundPainter:
                          (borderWidth > 0 || (_focused && _showKeyboardRing))
                              ? V2ButtonChromePainter(
                                  radius: V2Radius.control,
                                  borderColor: borderColor,
                                  borderWidth: borderWidth,
                                  showFocusInnerShadow: false,
                                  showKeyboardFocusRing:
                                      _focused && _showKeyboardRing,
                                  focusRingColor: tokens.stateFocusRing,
                                  focusGapColor: tokens.ground,
                                )
                              : null,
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
                          if (effectiveActions) ...[
                            SizedBox(width: gap),
                            SizedBox(
                              width: V2TrackTableMetrics.actionsWidth,
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: widget.actions!,
                              ),
                            ),
                          ],
                        ],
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
