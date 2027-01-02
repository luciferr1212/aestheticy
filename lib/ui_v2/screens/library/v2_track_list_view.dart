import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;

import '../../../features/library/tracks/tracks_controller.dart';
import '../../../features/library/tracks/tracks_models.dart';
import '../../../library/models.dart';
import '../../../ui/artist_names/artist_name_scope.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../../ui/settings/app_shortcuts.dart';
import '../../components/v2_button.dart';
import '../../components/v2_scrollbar.dart';
import '../../components/v2_tooltip.dart';
import '../../components/v2_track_row.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import 'v2_track_context_menu.dart';

/// Fixed vertical item extent (`48 px` row + `2 px` gap from `Tracks.dc.html`)
/// so `ListView.builder` virtualises 10,000+ tracks with exact scrollbar math.
const double kV2TrackListItemExtent = V2TrackTableMetrics.rowHeight + 2.0;

/// Bottom scroll clearance so trailing rows clear the floating glass player bar.
const double kV2TrackListBottomPadding = 120.0;

/// Gap between toolbar / selection bar and sticky column header (`Tracks.dc.html`: `12px`).
const double kV2TrackListHeaderTopGap = V2Space.s3;

/// Shared virtualised UI v2 track list body used by [V2TracksScreen] and
/// [V2FavouritesScreen].
///
/// Renders:
/// - Sticky [V2TrackTableHeader] (`#`, Cover, `TITLE`, `ARTIST`, `ALBUM`,
///   `TIME`, reserved `actions`; `ADDED` is intentionally hidden per P8).
/// - Virtualised `ListView.builder` with fixed [kV2TrackListItemExtent].
/// - Keyboard navigation (`Up`/`Down` + optional `Shift` range, `Enter` plays,
///   `Esc` clears selection, `Space` ignored so global playback handles it).
/// - Loading skeleton (`V2Skeleton.listRows`), error state (`V2ErrorState`),
///   and caller-provided empty state (`V2EmptyState`).
class V2TrackListView extends StatefulWidget {
  /// Backing tracks or favourites controller.
  final TracksController controller;

  /// Key assigned to the internal [ListView].
  final Key? listViewKey;

  /// Whether each row shows an always-visible filled heart button inside the
  /// reserved trailing slot (true on `V2FavouritesScreen`).
  final bool showInlineFavoriteHeart;

  /// Widget rendered when [controller] has zero visible tracks (not loading/error).
  final Widget emptyState;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Optional external [FocusNode] for the list keyboard target.
  final FocusNode? listFocusNode;

  /// Creates a [V2TrackListView].
  const V2TrackListView({
    super.key,
    required this.controller,
    this.listViewKey,
    this.showInlineFavoriteHeart = false,
    required this.emptyState,
    this.coversDirectory,
    this.scrollController,
    this.listFocusNode,
  });

  @override
  State<V2TrackListView> createState() => _V2TrackListViewState();
}

class _V2TrackListViewState extends State<V2TrackListView> {
  ScrollController? _ownedScrollController;
  FocusNode? _ownedFocusNode;

  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());

  FocusNode get _listFocusNode =>
      widget.listFocusNode ??
      (_ownedFocusNode ??= FocusNode(debugLabel: 'V2TrackListFocus'));

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  V2TrackColumn? _activeSortColumn(TrackSortField field) {
    return switch (field) {
      TrackSortField.title => V2TrackColumn.title,
      TrackSortField.artist => V2TrackColumn.artist,
      TrackSortField.album => V2TrackColumn.album,
      TrackSortField.duration => V2TrackColumn.duration,
      TrackSortField.recentlyAdded => null,
    };
  }

  void _handleColumnSort(V2TrackColumn column) {
    final field = switch (column) {
      V2TrackColumn.title => TrackSortField.title,
      V2TrackColumn.artist => TrackSortField.artist,
      V2TrackColumn.album => TrackSortField.album,
      V2TrackColumn.duration => TrackSortField.duration,
      _ => null,
    };
    if (field != null) {
      widget.controller.onColumnHeaderTap(field);
    }
  }

  void _handleRowTap(int index) {
    _listFocusNode.requestFocus();
    if (isShiftModifierPressed()) {
      widget.controller.selectRangeTo(index);
    } else if (isCtrlModifierPressed()) {
      widget.controller.toggleSelection(index);
    } else {
      widget.controller.selectOnly(index);
    }
  }

  void _ensureIndexVisible(int index) {
    if (!_scrollController.hasClients) return;
    final targetOffset = index * kV2TrackListItemExtent;
    final minVisible = _scrollController.offset;
    final maxVisible =
        minVisible + _scrollController.position.viewportDimension;
    if (targetOffset < minVisible) {
      _scrollController.jumpTo(targetOffset.clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      ));
    } else if (targetOffset + kV2TrackListItemExtent > maxVisible) {
      final dest =
          targetOffset + kV2TrackListItemExtent - _scrollController.position.viewportDimension;
      _scrollController.jumpTo(dest.clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      ));
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Space stays global playback — never consume it on the track list.
    if (isSpaceKey(event)) {
      return KeyEventResult.ignored;
    }
    if (isArrowDownKey(event)) {
      widget.controller.moveFocus(
        1,
        extendSelection: isShiftModifierPressed(),
      );
      final idx = widget.controller.focusedIndex;
      if (idx != null) _ensureIndexVisible(idx);
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      widget.controller.moveFocus(
        -1,
        extendSelection: isShiftModifierPressed(),
      );
      final idx = widget.controller.focusedIndex;
      if (idx != null) _ensureIndexVisible(idx);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && isEnterKey(event)) {
      unawaited(widget.controller.playFocusedOrSelected());
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        matchesShortcut(event, AppShortcutId.back) &&
        widget.controller.hasSelection) {
      widget.controller.clearSelection();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildRow(BuildContext context, int index) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final Track track = ctrl.trackAt(index);
    final unavailable = ctrl.isUnavailable(track);
    final unavailablePath = ctrl.unavailableFolderPath(track);
    final isNowPlaying = ctrl.isNowPlaying(track);
    final isSelected = ctrl.isSelected(index);
    final isFav = ctrl.isFavorite(track);

    final title = (track.title != null && track.title!.isNotEmpty)
        ? track.title!
        : context.t('library.unknownTitle');
    final artist = (track.artist != null && track.artist!.isNotEmpty)
        ? context.displayArtist(track.artist!)
        : context.t('library.unknownArtist');
    final album = (track.album != null && track.album!.isNotEmpty)
        ? track.album!
        : context.t('library.unknownAlbum');
    final durationLabel = context.formatDurationLocalized(
      Duration(milliseconds: track.durationMs),
    );

    final Widget? persistentHeart =
        (widget.showInlineFavoriteHeart && ctrl.collections != null)
            ? V2Button.icon(
                key: ValueKey('v2_track_row_fav_$index'),
                icon: isFav
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                semanticLabel: isFav
                    ? context.t('menu.removeFromFavorites')
                    : context.t('menu.addToFavorites'),
                variant: V2ButtonVariant.ghost,
                active: isFav,
                size: V2ButtonSize.md,
                onPressed: () => unawaited(ctrl.toggleFavorite(track)),
              )
            : null;

    final Widget moreButton = Builder(
      builder: (btnContext) => V2Button.icon(
        key: ValueKey('v2_track_row_more_$index'),
        icon: Icons.more_horiz_rounded,
        semanticLabel: context.t('tracks.moreOptions'),
        tooltip: context.t('tracks.moreOptions'),
        variant: V2ButtonVariant.ghost,
        size: V2ButtonSize.md,
        onPressed: () {
          final box = btnContext.findRenderObject() as RenderBox?;
          final pos = box != null
              ? box.localToGlobal(Offset(0.0, box.size.height))
              : Offset.zero;
          unawaited(
            showV2TrackContextMenu(
              context,
              controller: ctrl,
              track: track,
              index: index,
              globalPosition: pos,
            ),
          );
        },
      ),
    );

    Widget rowWidget = Padding(
      padding: const EdgeInsets.only(bottom: 2.0),
      child: ExcludeFocus(
        child: V2TrackRow(
          key: ValueKey('v2_track_row_$index'),
          index: index + 1,
          title: title,
          artist: artist,
          album: album,
          durationLabel: durationLabel,
          coverKey: track.coverKey,
          coversDirectory: widget.coversDirectory,
          showAlbum: true,
          showAdded: false,
          showQuality: false,
          showRating: false,
          isNowPlaying: isNowPlaying,
          isPlaying: isNowPlaying && ctrl.isPlaying,
          selected: isSelected,
          isUnavailable: unavailable,
          persistentAction: persistentHeart,
          actions: moreButton,
          onTap: () => _handleRowTap(index),
          onDoubleTap: () => unawaited(ctrl.playAt(index)),
          onPlayPressed: () => unawaited(ctrl.playAt(index)),
          onSecondaryTapDown: (details) => unawaited(
            showV2TrackContextMenu(
              context,
              controller: ctrl,
              track: track,
              index: index,
              globalPosition: details.globalPosition,
            ),
          ),
        ),
      ),
    );

    if (unavailablePath != null && unavailablePath.isNotEmpty) {
      rowWidget = V2Tooltip(
        message: unavailablePath,
        child: rowWidget,
      );
    }

    // RepaintBoundary isolates each virtualised row's paint pass.
    return RepaintBoundary(
      child: DefaultTextStyle.merge(
        style: tokens.typography.body,
        child: rowWidget,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    if (ctrl.isLoading) {
      return Padding(
        key: const Key('v2_track_list_loading'),
        padding: const EdgeInsetsDirectional.only(top: V2Space.s4),
        child: SingleChildScrollView(
          child: V2Skeleton.listRows(count: 8),
        ),
      );
    }

    if (ctrl.errorMessageKey != null && ctrl.trackCount == 0) {
      return Center(
        key: const Key('v2_track_list_error'),
        child: V2ErrorState(
          title: context.t(ctrl.errorMessageKey!),
          message: '',
          onRetry: () => unawaited(ctrl.load()),
        ),
      );
    }

    if (ctrl.trackCount == 0) {
      return widget.emptyState;
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2TrackListHeaderTopGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2TrackTableHeader(
            key: const Key('v2_track_table_header'),
            indexLabel: context.t('tracks.headerNumber'),
            titleLabel: context.t('tracks.headerTitle'),
            artistLabel: context.t('tracks.headerArtist'),
            albumLabel: context.t('tracks.headerAlbum'),
            durationLabel: context.t('tracks.headerDuration'),
            showAlbum: true,
            showAdded: false,
            showQuality: false,
            showRating: false,
            showActions: true,
            sortColumn: _activeSortColumn(ctrl.sortField),
            sortAscending: !ctrl.sortReversed,
            onSort: _handleColumnSort,
          ),
          Expanded(
            child: Focus(
              focusNode: _listFocusNode,
              onKeyEvent: _handleKeyEvent,
              child: V2ScrollbarTheme(
                child: V2Scrollbar(
                  controller: _scrollController,
                  child: ListView.builder(
                    key: widget.listViewKey ?? const Key('v2_tracks_list_view'),
                    controller: _scrollController,
                    padding: const EdgeInsetsDirectional.only(
                      top: V2Space.s1,
                      bottom: kV2TrackListBottomPadding,
                    ),
                    itemCount: ctrl.trackCount,
                    itemExtent: kV2TrackListItemExtent,
                    itemBuilder: _buildRow,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
