import 'package:flutter/material.dart';

import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Sortable columns for [V2TrackTableHeader] & `V2TrackRow`.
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
/// Mirrors `V2TrackRow`'s responsive breakpoints so header cells and row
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

  /// Optional visibility flags matching `V2TrackRow`.
  final bool showArtistColumn;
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
    this.showArtistColumn = true,
    this.showAlbum = true,
    this.showAdded = true,
    this.showQuality = false,
    this.showRating = false,
    this.showActions = true,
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
        final showSeparateArtist = showArtistColumn && w >= 560;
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
