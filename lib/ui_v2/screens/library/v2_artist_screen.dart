import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;

import '../../../features/library/artists/artist_detail_controller.dart';
import '../../../features/library/artists/artists_models.dart';
import '../../../features/library_view/artist_page_model.dart';
import '../../../library/models.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../../ui/settings/app_shortcuts.dart';
import '../../components/v2_album_card.dart';
import '../../components/v2_artwork.dart';
import '../../components/v2_button.dart';
import '../../components/v2_menu.dart';
import '../../components/v2_scrollbar.dart';
import '../../components/v2_section_header.dart';
import '../../components/v2_tooltip.dart';
import '../../components/v2_track_row.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import 'v2_library_header.dart';
import 'v2_track_context_menu.dart';

/// Non-token layout constants sourced from `Artist.dc.html` & `stage6-03` §3.
const double kV2ArtistHeaderTopPadding = 20.0;
const double kV2ArtistHeaderAvatarSize = 176.0;
const double kV2ArtistHeaderCompactAvatarSize = 120.0;
const double kV2ArtistHeaderSquareRadius = 20.0;
const double kV2ArtistHeaderGap = 28.0;
const double kV2ArtistHeaderCompactGap = 16.0;
const double kV2ArtistSectionTopGap = 28.0;
const double kV2ArtistSectionContentGap = 14.0;
const double kV2ArtistGridSpacing = 20.0;
const double kV2ArtistGridColUnit = 170.0;
const double kV2ArtistAlbumCardFooterHeight = 58.0;
const double kV2ArtistTrackRowHeight = 48.0;
const double kV2ArtistTrackRowExtent = kV2ArtistTrackRowHeight + 2.0;
const double kV2ArtistBottomPadding = 120.0;

/// UI v2 Artist page (`Artist.dc.html`, `stage6-03` §3, `stage6-10`).
///
/// Renders:
/// - Header with `176×176` portrait (circular by default; rounded square
///   `radius 20` when `artistsViewMode == square`), `ARTIST` eyebrow, display
///   name resolved via `ArtistNameStore`, totals meta line, and `Play` /
///   `Shuffle` actions
/// - Non-empty release sections (`Albums`, `Singles & EPs`, `Compilations`,
///   `Appears on`) with P3 [V2AlbumCard] grids and `Show all` / `Show less`
/// - Searchable, sortable `Tracks` table using [V2TrackTableHeader] +
///   [V2TrackRow] (`48 px` rows) reusing P8 `showV2TrackContextMenu` plus the
///   restyled `"Treat as one"` (`addNoSplit`) menu item
/// - Keyboard `Up`/`Down` (+ `Shift` range), `Enter` plays, `Esc` clears
///   selection; `Space` remains global playback
///
/// Note: The `Popular` section, artist-level favourite heart, and artist-level
/// overflow menu drawn in `Artist.dc.html` have no behaviour in legacy
/// `ArtistDetailView` and are omitted ("drawn but not in code"). Artist Merge
/// and Rules belong to a separate later prompt.
class V2ArtistScreen extends StatefulWidget {
  /// Backing artist detail controller.
  final ArtistDetailController controller;

  /// Optional artist portrait [ImageProvider] override.
  final ImageProvider? artistImageProvider;

  /// Optional covers directory override for album/track covers in tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Optional external [FocusNode] for keyboard track-table navigation.
  final FocusNode? listFocusNode;

  /// Optional callback receiving feedback message keys after `"Treat as one"`.
  final ValueChanged<String>? onStatusMessage;

  /// Creates a [V2ArtistScreen].
  const V2ArtistScreen({
    super.key,
    required this.controller,
    this.artistImageProvider,
    this.coversDirectory,
    this.scrollController,
    this.listFocusNode,
    this.onStatusMessage,
  });

  @override
  State<V2ArtistScreen> createState() => _V2ArtistScreenState();
}

class _V2ArtistScreenState extends State<V2ArtistScreen> {
  ScrollController? _ownedScrollController;
  FocusNode? _ownedFocusNode;

  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());

  FocusNode get _listFocusNode =>
      widget.listFocusNode ??
      (_ownedFocusNode ??= FocusNode(debugLabel: 'V2ArtistTracksFocus'));

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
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

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Space stays global playback.
    if (isSpaceKey(event)) return KeyEventResult.ignored;

    if (isArrowDownKey(event)) {
      widget.controller.moveFocus(1, extendSelection: isShiftModifierPressed());
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      widget.controller.moveFocus(-1, extendSelection: isShiftModifierPressed());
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

  Future<void> _openTrackMenu(
    BuildContext context,
    Track track,
    int index,
    Offset globalPosition,
  ) async {
    final ctrl = widget.controller;
    final extra = <V2MenuEntry>[];
    if (ctrl.canTreatAsOne(track)) {
      final rawArtist = track.artist!.trim();
      extra.add(
        V2MenuItem(
          label: context.t('artist.treatAsOne', args: {'artist': rawArtist}),
          icon: Icons.group_work_outlined,
          enabled: !ctrl.isReadOnly,
          onSelected: () => unawaited(_handleTreatAsOne(context, track)),
        ),
      );
    }

    await showV2TrackContextMenu(
      context,
      controller: ctrl,
      track: track,
      index: index,
      globalPosition: globalPosition,
      extraEntries: extra,
    );
  }

  Future<void> _handleTreatAsOne(BuildContext context, Track track) async {
    final rawArtist = track.artist?.trim() ?? '';
    final result = await widget.controller.treatTrackArtistAsOne(track);
    if (!context.mounted) return;
    switch (result) {
      case ArtistTreatAsOneResult.success:
        widget.onStatusMessage?.call(
          context.t('artist.treatingAsOne', args: {'artist': rawArtist}),
        );
      case ArtistTreatAsOneResult.readOnly:
        widget.onStatusMessage?.call(context.t('userdata.safeReadOnlyBlocked'));
      case ArtistTreatAsOneResult.failed:
        break;
    }
  }

  void _openTrackSortMenu(BuildContext context, BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;
    final tokens = V2ThemeTokens.of(context);
    final current = widget.controller.trackSortField;

    unawaited(
      showV2Menu(
        context,
        globalPosition: origin,
        entries: [
          for (final field in ArtistDetailTrackSortField.values)
            V2MenuItem(
              label: context.t(field.labelKey),
              trailing: field == current
                  ? Icon(
                      Icons.check_rounded,
                      size: 14.0,
                      color: tokens.accent,
                    )
                  : null,
              onSelected: () => widget.controller.setTrackSortField(field),
            ),
        ],
      ),
    );
  }

  String _sectionTitle(BuildContext context, ArtistPageSectionKind kind) {
    return switch (kind) {
      ArtistPageSectionKind.albums => context.t('artist.section.albums'),
      ArtistPageSectionKind.singlesAndEps =>
        context.t('artist.section.singlesAndEps'),
      ArtistPageSectionKind.compilations =>
        context.t('artist.section.compilations'),
      ArtistPageSectionKind.appearsOn => context.t('artist.section.appearsOn'),
      ArtistPageSectionKind.tracks => context.t('artist.section.tracks'),
    };
  }

  String _albumCardSubtitle(
    BuildContext context,
    ArtistPageSectionKind kind,
    AlbumSummary album,
  ) {
    final hasYear = album.year != null && album.year! > 0;
    final yearStr =
        hasYear ? context.localizeDigitsText(album.year.toString()) : null;

    if (kind == ArtistPageSectionKind.appearsOn) {
      final rawArtist = (album.displayArtist ?? album.albumArtist ?? '').trim();
      final artistLabel = rawArtist.isNotEmpty
          ? widget.controller.resolveArtistName(rawArtist)
          : '';
      if (artistLabel.isNotEmpty && yearStr != null) {
        return '$artistLabel · $yearStr';
      }
      if (artistLabel.isNotEmpty) return artistLabel;
    }

    final tracksStr = context.formatCountLocalized(album.trackCount);
    if (yearStr != null) {
      return context.t(
        'artist.albumCardMeta',
        args: {'year': yearStr, 'tracks': tracksStr},
      );
    }
    return context.t(
      'artist.albumCardTracksOnly',
      args: {'tracks': tracksStr},
    );
  }

  int _cardsPerRow(double width) {
    final minCols = width < 480.0 ? 2 : 3;
    return ((width + kV2ArtistGridSpacing) / kV2ArtistGridColUnit)
        .floor()
        .clamp(minCols, 6);
  }

  Widget _buildHeader(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final compact = maxWidth < 640.0;
    final avatarSize = compact
        ? kV2ArtistHeaderCompactAvatarSize
        : kV2ArtistHeaderAvatarSize;
    final gap = compact ? kV2ArtistHeaderCompactGap : kV2ArtistHeaderGap;

    final eyebrow = tokens.typography.uppercaseOverline
        ? context.t('artist.eyebrow').toUpperCase()
        : context.t('artist.eyebrow');

    final statsBase = context.t(
      'artist.headerStats',
      args: {
        'albums': context.formatCountLocalized(ctrl.albumCount),
        'tracks': context.formatCountLocalized(ctrl.trackCount),
      },
    );
    final durationText = ctrl.totalDurationMs > 0
        ? formatV2LibraryTotalDuration(context, ctrl.totalDurationMs)
        : '';
    final metaLine =
        durationText.isNotEmpty ? '$statsBase · $durationText' : statsBase;

    final Widget avatar = ctrl.usesSquareHeaderAvatar
        ? V2Artwork(
            key: const Key('v2_artist_header_avatar_square'),
            name: ctrl.displayName,
            size: avatarSize,
            customRadius: kV2ArtistHeaderSquareRadius,
            imageProvider: widget.artistImageProvider,
            coversDirectory: widget.coversDirectory,
          )
        : V2Artwork.round(
            key: const Key('v2_artist_header_avatar_circle'),
            name: ctrl.displayName,
            size: avatarSize,
            imageProvider: widget.artistImageProvider,
            coversDirectory: widget.coversDirectory,
          );

    final playable = ctrl.hasPlayableTracks;
    final infoBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.overline.copyWith(
            fontSize: 12.0,
            color: tokens.textTertiary,
          ),
        ),
        const SizedBox(height: V2Space.s2),
        BidiText(
          ctrl.displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.display.copyWith(color: tokens.textPrimary),
        ),
        const SizedBox(height: 6.0),
        Text(
          metaLine,
          key: const Key('v2_artist_header_stats'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyL.copyWith(color: tokens.textSecondary),
        ),
        const SizedBox(height: V2Space.s4),
        Wrap(
          spacing: V2Space.s2,
          runSpacing: V2Space.s2,
          children: [
            V2Button(
              key: const Key('v2_artist_play_button'),
              label: context.t('common.play'),
              icon: Icons.play_arrow_rounded,
              variant: V2ButtonVariant.primary,
              size: V2ButtonSize.lg,
              onPressed: playable ? () => unawaited(ctrl.playAll()) : null,
            ),
            V2Button(
              key: const Key('v2_artist_shuffle_button'),
              label: context.t('common.shuffle'),
              icon: Icons.shuffle_rounded,
              variant: V2ButtonVariant.secondary,
              size: V2ButtonSize.lg,
              onPressed: playable ? () => unawaited(ctrl.shuffleAll()) : null,
            ),
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistHeaderTopPadding),
      child: maxWidth < 460.0
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(height: V2Space.s4),
                infoBlock,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                avatar,
                SizedBox(width: gap),
                Expanded(child: infoBlock),
              ],
            ),
    );
  }

  Widget _buildAlbumSection(
    BuildContext context,
    ArtistAlbumSection section,
    double maxWidth,
  ) {
    final ctrl = widget.controller;
    final cols = _cardsPerRow(maxWidth);
    final isExpanded = ctrl.isSectionExpanded(section.kind);
    final hasOverflow = section.albums.length > cols;
    final visible = isExpanded
        ? section.albums
        : section.albums.take(cols).toList(growable: false);

    final totalGaps = kV2ArtistGridSpacing * (cols - 1);
    final cardWidth = math.max(96.0, (maxWidth - totalGaps) / cols);
    final mainAxisExtent = cardWidth + kV2ArtistAlbumCardFooterHeight;

    return Padding(
      key: Key('v2_artist_section_${section.kind.name}'),
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistSectionTopGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: _sectionTitle(context, section.kind),
            count: section.albums.length,
            trailing: hasOverflow
                ? V2Button(
                    key: Key('v2_artist_section_toggle_${section.kind.name}'),
                    label: isExpanded
                        ? context.t('artist.showLess')
                        : context.t('artist.showAll'),
                    variant: V2ButtonVariant.ghost,
                    size: V2ButtonSize.sm,
                    onPressed: () => ctrl.toggleSectionExpanded(section.kind),
                  )
                : null,
          ),
          const SizedBox(height: kV2ArtistSectionContentGap),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: kV2ArtistGridSpacing,
              mainAxisSpacing: kV2ArtistGridSpacing,
              mainAxisExtent: mainAxisExtent,
            ),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final album = visible[index];
              return V2AlbumCard(
                key: ValueKey<String>(
                  'v2_artist_album_${section.kind.name}_${album.album}|${album.albumArtist ?? ''}',
                ),
                variant: V2AlbumCardVariant.square,
                title: album.album,
                subtitle: _albumCardSubtitle(context, section.kind, album),
                coverKey: album.coverKey,
                coversDirectory: widget.coversDirectory,
                onTap: () => ctrl.openAlbum(album),
              );
            },
          ),
        ],
      ),
    );
  }

  V2TrackColumn? _activeTrackSortColumn() {
    return switch (widget.controller.trackSortField) {
      ArtistDetailTrackSortField.title => V2TrackColumn.title,
      ArtistDetailTrackSortField.album => V2TrackColumn.album,
      ArtistDetailTrackSortField.duration => V2TrackColumn.duration,
      ArtistDetailTrackSortField.mostPlayed ||
      ArtistDetailTrackSortField.recentlyAdded =>
        null,
    };
  }

  void _onTrackColumnSort(V2TrackColumn col) {
    final target = switch (col) {
      V2TrackColumn.title => ArtistDetailTrackSortField.title,
      V2TrackColumn.album => ArtistDetailTrackSortField.album,
      V2TrackColumn.duration => ArtistDetailTrackSortField.duration,
      V2TrackColumn.added => ArtistDetailTrackSortField.recentlyAdded,
      V2TrackColumn.trackNumber ||
      V2TrackColumn.artist ||
      V2TrackColumn.quality =>
        null,
    };
    if (target == null) return;
    if (widget.controller.trackSortField == target) {
      widget.controller.toggleTrackSortDirection();
    } else {
      widget.controller.setTrackSortField(target);
    }
  }

  Widget _buildTracksHeader(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final showAlbumCol = maxWidth >= 560.0;

    return Padding(
      key: const Key('v2_artist_section_tracks'),
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistSectionTopGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: context.t('artist.section.tracks'),
            count: ctrl.visibleTracks.length,
          ),
          const SizedBox(height: V2Space.s3),
          Wrap(
            spacing: V2Space.s3,
            runSpacing: V2Space.s2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              V2LibraryFilterField(
                fieldKey: const Key('v2_artist_tracks_search_field'),
                clearKey: const Key('v2_artist_tracks_search_clear'),
                query: ctrl.trackSearchQuery,
                hintText: context.t('artist.tracksSearchHint'),
                onChanged: ctrl.setTrackSearchQuery,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: V2Space.s1),
                    child: Text(
                      context.t('common.sort'),
                      style: tokens.typography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  Builder(
                    builder: (anchorCtx) => _V2ArtistTrackSortButton(
                      key: const Key('v2_artist_tracks_sort_button'),
                      label: context.t(ctrl.trackSortField.labelKey),
                      onPressed: () => _openTrackSortMenu(context, anchorCtx),
                    ),
                  ),
                  const SizedBox(width: V2Space.s2),
                  V2Tooltip(
                    message: ctrl.trackSortReversed
                        ? context.t('common.sortDescending')
                        : context.t('common.sortAscending'),
                    child: SizedBox(
                      width: kV2LibrarySortDirectionWidth,
                      height: kV2LibrarySortChipHeight,
                      child: V2Button.icon(
                        key: const Key('v2_artist_tracks_sort_direction'),
                        icon: ctrl.trackSortReversed
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        semanticLabel: ctrl.trackSortReversed
                            ? context.t('common.sortDescending')
                            : context.t('common.sortAscending'),
                        variant: V2ButtonVariant.secondary,
                        size: V2ButtonSize.sm,
                        onPressed: ctrl.toggleTrackSortDirection,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: kV2ArtistSectionContentGap),
          V2TrackTableHeader(
            titleLabel: context.t('tracks.headerTitle'),
            artistLabel: context.t('tracks.headerArtist'),
            albumLabel: context.t('tracks.headerAlbum'),
            durationLabel: context.t('tracks.headerDuration'),
            showArtistColumn: false,
            showAlbum: showAlbumCol,
            showAdded: false,
            showActions: true,
            sortColumn: _activeTrackSortColumn(),
            sortAscending: !ctrl.trackSortReversed,
            onSort: _onTrackColumnSort,
          ),
          const SizedBox(height: V2Space.s1),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context, double maxWidth) {
    final compact = maxWidth < 640.0;
    final avatarSize = compact
        ? kV2ArtistHeaderCompactAvatarSize
        : kV2ArtistHeaderAvatarSize;
    final isSquare = widget.controller.usesSquareHeaderAvatar;

    return Column(
      key: const Key('v2_artist_loading_skeleton'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding:
              const EdgeInsetsDirectional.only(top: kV2ArtistHeaderTopPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              V2SkeletonBlock(
                width: avatarSize,
                height: avatarSize,
                borderRadius:
                    isSquare ? kV2ArtistHeaderSquareRadius : avatarSize * 0.5,
              ),
              SizedBox(
                width: compact ? kV2ArtistHeaderCompactGap : kV2ArtistHeaderGap,
              ),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    V2SkeletonBlock(
                      width: 64.0,
                      height: 12.0,
                      borderRadius: V2Radius.xs,
                    ),
                    SizedBox(height: V2Space.s2),
                    V2SkeletonBlock(
                      width: 220.0,
                      height: 36.0,
                      borderRadius: V2Radius.sm,
                    ),
                    SizedBox(height: V2Space.s2),
                    V2SkeletonBlock(
                      width: 180.0,
                      height: 14.0,
                      borderRadius: V2Radius.xs,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: kV2ArtistSectionTopGap),
        V2Skeleton.listRows(count: 6),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return ColoredBox(
      color: tokens.ground,
      child: Focus(
        focusNode: _listFocusNode,
        onKeyEvent: _handleKeyEvent,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final showAlbumCol = maxWidth >= 560.0;

            return ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final ctrl = widget.controller;
                if (ctrl.isLoading) {
                  return SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: kV2ArtistBottomPadding,
                    ),
                    child: _buildLoadingSkeleton(context, maxWidth),
                  );
                }
                if (ctrl.errorMessageKey != null) {
                  return Center(
                    child: V2ErrorState(
                      key: const Key('v2_artist_error_state'),
                      title: context.t(ctrl.errorMessageKey!),
                      message: context.t('artist.tracksEmpty'),
                      retryLabel: context.t('common.retry'),
                      onRetry: () => unawaited(ctrl.load()),
                    ),
                  );
                }

                return V2Scrollbar(
                  controller: _scrollController,
                  child: CustomScrollView(
                    key: const Key('v2_artist_detail_scroll'),
                    controller: _scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: _buildHeader(context, maxWidth),
                      ),
                      for (final section in ctrl.albumSections)
                        SliverToBoxAdapter(
                          child: _buildAlbumSection(context, section, maxWidth),
                        ),
                      if (ctrl.hasTracks) ...[
                        SliverToBoxAdapter(
                          child: _buildTracksHeader(context, maxWidth),
                        ),
                        if (ctrl.visibleTracks.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: V2Space.s8,
                              ),
                              child: Center(
                                child: Text(
                                  context.t(
                                    'artist.tracksNoMatches',
                                    args: {'query': ctrl.trackSearchQuery.trim()},
                                  ),
                                  style: tokens.typography.bodyL.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverFixedExtentList(
                            key: const Key('v2_artist_tracks_list'),
                            itemExtent: kV2ArtistTrackRowExtent,
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final track = ctrl.visibleTracks[index];
                                final unavailable = ctrl.isUnavailable(track);
                                final isCurrent = ctrl.isNowPlaying(track);
                                final durationText = track.durationMs > 0
                                    ? context.formatDurationLocalized(
                                        Duration(
                                          milliseconds: track.durationMs,
                                        ),
                                      )
                                    : '--:--';
                                final isFav = ctrl.isFavorite(track);
                                final rowActions = Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (ctrl.collections != null &&
                                        !ctrl.isReadOnly)
                                      V2Button.icon(
                                        key: ValueKey<String>(
                                          'v2_artist_track_fav_${track.path}',
                                        ),
                                        icon: isFav
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        semanticLabel: isFav
                                            ? context.t('menu.removeFromFavorites')
                                            : context.t('menu.addToFavorites'),
                                        variant: V2ButtonVariant.ghost,
                                        size: V2ButtonSize.sm,
                                        onPressed: () => unawaited(
                                          ctrl.toggleFavorite(track),
                                        ),
                                      ),
                                    Builder(
                                      builder: (btnCtx) => V2Button.icon(
                                        key: ValueKey<String>(
                                          'v2_artist_track_more_${track.path}',
                                        ),
                                        icon: Icons.more_horiz_rounded,
                                        semanticLabel:
                                            context.t('artists.optionsTooltip'),
                                        variant: V2ButtonVariant.ghost,
                                        size: V2ButtonSize.sm,
                                        onPressed: () {
                                          final box = btnCtx.findRenderObject()
                                              as RenderBox?;
                                          final pos = box != null
                                              ? box.localToGlobal(
                                                  Offset(0.0, box.size.height),
                                                )
                                              : Offset.zero;
                                          unawaited(
                                            _openTrackMenu(
                                              context,
                                              track,
                                              index,
                                              pos,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                );
                                Widget rowWidget = ExcludeFocus(
                                  child: V2TrackRow(
                                    key: ValueKey<String>(
                                      'v2_artist_track_${track.path}',
                                    ),
                                    index: index + 1,
                                    title: track.title ??
                                        context.t('library.unknownTitle'),
                                    artist: '',
                                    album: showAlbumCol
                                        ? (track.album ?? '')
                                        : null,
                                    durationLabel: durationText,
                                    coverKey: track.coverKey,
                                    coversDirectory: widget.coversDirectory,
                                    rowHeight: kV2ArtistTrackRowHeight,
                                    showArtistColumn: false,
                                    showAlbum: showAlbumCol,
                                    showAdded: false,
                                    isNowPlaying: isCurrent,
                                    isPlaying: isCurrent && ctrl.isPlaying,
                                    selected: ctrl.isSelected(index),
                                    isUnavailable: unavailable,
                                    actions: rowActions,
                                    onTap: () => _handleRowTap(index),
                                    onDoubleTap: unavailable
                                        ? null
                                        : () => unawaited(ctrl.playAt(index)),
                                    onPlayPressed: unavailable
                                        ? null
                                        : () => unawaited(ctrl.playAt(index)),
                                    onSecondaryTapDown: (details) => unawaited(
                                      _openTrackMenu(
                                        context,
                                        track,
                                        index,
                                        details.globalPosition,
                                      ),
                                    ),
                                  ),
                                );
                                if (unavailable) {
                                  rowWidget = V2Tooltip(
                                    message: ctrl.unavailableFolderPath(track) ??
                                        context.t('playerBar.missingFile'),
                                    child: rowWidget,
                                  );
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 2.0),
                                  child: rowWidget,
                                );
                              },
                              childCount: ctrl.visibleTracks.length,
                            ),
                          ),
                      ] else if (ctrl.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: V2Space.s8),
                            child: V2EmptyState(
                              key: const Key('v2_artist_empty_state'),
                              icon: Icons.music_off_rounded,
                              title: context.t('artist.tracksEmpty'),
                              description: '',
                            ),
                          ),
                        ),
                      const SliverPadding(
                        padding: EdgeInsets.only(bottom: kV2ArtistBottomPadding),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Pill sort selector matching `V2ArtistsScreen` & `ArtistsList.dc.html`.
class _V2ArtistTrackSortButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _V2ArtistTrackSortButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  State<_V2ArtistTrackSortButton> createState() =>
      _V2ArtistTrackSortButtonState();
}

class _V2ArtistTrackSortButtonState extends State<_V2ArtistTrackSortButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final bg = (_hovered || _focused) ? tokens.surface3 : tokens.surface2;
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (v) {
        if (_hovered != v) setState(() => _hovered = v);
      },
      onFocusChange: (v) {
        if (_focused != v) setState(() => _focused = v);
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          height: kV2LibrarySortChipHeight,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12.0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(kV2LibrarySortChipRadius),
            border: Border.all(color: tokens.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: tokens.typography.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(width: V2Space.s1),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14.0,
                color: tokens.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
