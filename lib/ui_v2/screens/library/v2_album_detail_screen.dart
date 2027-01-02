import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;

import '../../../features/library/albums/album_detail_controller.dart';
import '../../../features/library/albums/albums_models.dart';
import '../../../library/models.dart';
import '../../../ui/artist_names/artist_name_scope.dart';
import '../../../ui/common/shortcut_sensitive_control.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../../ui/settings/app_shortcuts.dart';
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

/// Non-token layout constants sourced from `AlbumDetail.dc.html` & `stage6-10`.
const double kV2AlbumDetailTopPadding = 20.0;
const double kV2AlbumDetailCoverSize = 220.0;
const double kV2AlbumDetailCompactCoverSize = 156.0;
const double kV2AlbumDetailHeaderGap = 28.0;
const double kV2AlbumDetailTableTopGap = 28.0;
const double kV2AlbumDetailRowHeight = 56.0;
const double kV2AlbumDetailRowExtent = kV2AlbumDetailRowHeight + 2.0;
const double kV2AlbumDetailBottomPadding = 120.0;

/// UI v2 Album detail screen (`AlbumDetail.dc.html`, `stage6-10`).
///
/// Matte surface (`tokens.ground`, matching `AlbumDetail.dc.html`; cover-derived
/// theme tinting is handled globally by `V2ThemeId.song`/`vivid`). Displays:
/// - `220×220` cover artwork, `ALBUM` eyebrow, title, interactive artist link,
///   metadata totals (year, track count, duration), and `Play` / `Shuffle` /
///   `Add to queue` actions
/// - `V2TrackTableHeader` (`#`, cover, `TITLE`, actions, `TIME` — no `ALBUM`
///   or `ADDED` column) and `V2TrackRow` (`56 px` rows with artist sub-line
///   and hover favourite + more actions reusing P8 `showV2TrackContextMenu`)
/// - Multi-disc headers (`Disc N`) when `controller.hasMultipleDiscs` is `true`
/// - Loading skeleton matching `AlbumDetail.dc.html` window 2
/// - Keyboard `Up`/`Down` (+ `Shift` range), `Enter` plays, `Esc` clears
///   selection; `Space` remains global playback
class V2AlbumDetailScreen extends StatefulWidget {
  /// Backing album detail controller.
  final AlbumDetailController controller;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Optional external [FocusNode] for keyboard list navigation.
  final FocusNode? listFocusNode;

  /// Creates a [V2AlbumDetailScreen].
  const V2AlbumDetailScreen({
    super.key,
    required this.controller,
    this.coversDirectory,
    this.scrollController,
    this.listFocusNode,
  });

  @override
  State<V2AlbumDetailScreen> createState() => _V2AlbumDetailScreenState();
}

class _V2AlbumDetailScreenState extends State<V2AlbumDetailScreen> {
  ScrollController? _ownedScrollController;
  FocusNode? _ownedFocusNode;

  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());

  FocusNode get _listFocusNode =>
      widget.listFocusNode ??
      (_ownedFocusNode ??= FocusNode(debugLabel: 'V2AlbumDetailListFocus'));

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _handleRowTap(int flatIndex) {
    _listFocusNode.requestFocus();
    if (isShiftModifierPressed()) {
      widget.controller.selectRangeTo(flatIndex);
    } else if (isCtrlModifierPressed()) {
      widget.controller.toggleSelection(flatIndex);
    } else {
      widget.controller.selectOnly(flatIndex);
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

  Future<void> _onArtistLinkPressed(
    BuildContext context,
    BuildContext anchorContext,
  ) async {
    final targets = await widget.controller.openArtistIfSingle();
    if (!context.mounted || targets.length <= 1) return;

    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;

    await showV2Menu(
      context,
      globalPosition: origin,
      entries: [
        for (final target in targets)
          V2MenuItem(
            label: context.displayArtist(target.name),
            icon: Icons.person_outline_rounded,
            onSelected: () => widget.controller.openArtistTarget(target),
          ),
      ],
    );
  }

  String _resolveArtistLabel(BuildContext context) {
    final raw = widget.controller.rawAlbumArtist;
    if (raw == null || raw.isEmpty) {
      return context.t('library.unknownArtist');
    }
    if (raw == 'various') {
      return context.t('library.variousArtists');
    }
    return context.displayArtist(raw);
  }

  Widget _buildHeader(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final album = ctrl.album;
    final compact = maxWidth < 640.0;
    final coverSize =
        compact ? kV2AlbumDetailCompactCoverSize : kV2AlbumDetailCoverSize;
    final eyebrow = tokens.typography.uppercaseOverline
        ? context.t('album.eyebrow').toUpperCase()
        : context.t('album.eyebrow');

    final artistLabel = _resolveArtistLabel(context);
    final yearText = (album.year != null && album.year! > 0)
        ? context.localizeDigitsText(album.year.toString())
        : null;
    final tracksText =
        '${context.formatCountLocalized(ctrl.trackCount)} ${context.t('album.tracksCount')}';
    final durationText = ctrl.totalDurationMs > 0
        ? formatV2LibraryTotalDuration(context, ctrl.totalDurationMs)
        : '';

    final metaPieces = <String>[
      ?yearText,
      tracksText,
      if (durationText.isNotEmpty) durationText,
    ];

    final metaLine = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: V2Space.s1,
      runSpacing: 2.0,
      children: [
        Builder(
          builder: (anchorCtx) => _V2AlbumArtistLink(
            key: const Key('v2_album_detail_artist_link'),
            label: artistLabel,
            onTap: ctrl.canOpenArtist
                ? () => unawaited(_onArtistLinkPressed(context, anchorCtx))
                : null,
          ),
        ),
        if (metaPieces.isNotEmpty)
          Text(
            '· ${metaPieces.join(' · ')}',
            style: tokens.typography.bodyL.copyWith(
              color: tokens.textSecondary,
            ),
          ),
      ],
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
          album.album,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.display.copyWith(
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: V2Space.s1),
        metaLine,
        const SizedBox(height: V2Space.s5),
        Wrap(
          spacing: V2Space.s2,
          runSpacing: V2Space.s2,
          children: [
            V2Button(
              key: const Key('v2_album_detail_play_button'),
              label: context.t('album.playAlbum'),
              icon: Icons.play_arrow_rounded,
              variant: V2ButtonVariant.primary,
              size: V2ButtonSize.lg,
              onPressed: playable ? () => unawaited(ctrl.playAlbum()) : null,
            ),
            V2Button(
              key: const Key('v2_album_detail_shuffle_button'),
              label: context.t('album.shuffleAlbum'),
              icon: Icons.shuffle_rounded,
              variant: V2ButtonVariant.secondary,
              size: V2ButtonSize.lg,
              onPressed: playable ? () => unawaited(ctrl.shuffleAlbum()) : null,
            ),
            V2Button(
              key: const Key('v2_album_detail_add_queue_button'),
              label: context.t('menu.addToQueue'),
              icon: Icons.queue_music_rounded,
              variant: V2ButtonVariant.ghost,
              size: V2ButtonSize.lg,
              onPressed:
                  playable ? () => unawaited(ctrl.addAlbumToQueue()) : null,
            ),
          ],
        ),
      ],
    );

    final artwork = V2Artwork(
      key: const Key('v2_album_detail_cover'),
      name: album.album,
      size: coverSize,
      coverKey: album.coverKey,
      coversDirectory: widget.coversDirectory,
      radiusPreset: V2ArtworkRadius.grid,
      showShadow: true,
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2AlbumDetailTopPadding),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                artwork,
                const SizedBox(height: V2Space.s4),
                infoBlock,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                artwork,
                const SizedBox(width: kV2AlbumDetailHeaderGap),
                Expanded(child: infoBlock),
              ],
            ),
    );
  }

  Widget _buildTrackRow(BuildContext context, Track track, int flatIndex) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final unavailable = ctrl.isUnavailable(track);
    final unavailablePath = ctrl.unavailableFolderPath(track);
    final isNowPlaying = ctrl.isNowPlaying(track);
    final isSelected = ctrl.isSelected(flatIndex);
    final isFav = ctrl.isFavorite(track);

    final title = (track.title != null && track.title!.isNotEmpty)
        ? track.title!
        : context.t('library.unknownTitle');
    final artist = (track.artist != null && track.artist!.isNotEmpty)
        ? context.displayArtist(track.artist!)
        : context.t('library.unknownArtist');
    final durationLabel = context.formatDurationLocalized(
      Duration(milliseconds: track.durationMs),
    );

    final Widget? heartBtn = ctrl.collections != null
        ? V2Button.icon(
            key: ValueKey('v2_album_track_fav_$flatIndex'),
            icon:
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            semanticLabel: isFav
                ? context.t('menu.removeFromFavorites')
                : context.t('menu.addToFavorites'),
            variant: V2ButtonVariant.ghost,
            active: isFav,
            size: V2ButtonSize.md,
            onPressed: ctrl.isReadOnly
                ? null
                : () => unawaited(ctrl.toggleFavorite(track)),
          )
        : null;

    final Widget moreBtn = Builder(
      builder: (btnCtx) => V2Button.icon(
        key: ValueKey('v2_album_track_more_$flatIndex'),
        icon: Icons.more_horiz_rounded,
        semanticLabel: context.t('tracks.moreOptions'),
        tooltip: context.t('tracks.moreOptions'),
        variant: V2ButtonVariant.ghost,
        size: V2ButtonSize.md,
        onPressed: () {
          final box = btnCtx.findRenderObject() as RenderBox?;
          final pos = box != null
              ? box.localToGlobal(Offset(0.0, box.size.height))
              : Offset.zero;
          unawaited(
            showV2TrackContextMenu(
              context,
              controller: ctrl,
              track: track,
              index: flatIndex,
              globalPosition: pos,
            ),
          );
        },
      ),
    );

    final Widget actions = heartBtn != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              heartBtn,
              const SizedBox(width: V2Space.s1),
              moreBtn,
            ],
          )
        : moreBtn;

    Widget rowWidget = Padding(
      padding: const EdgeInsets.only(bottom: 2.0),
      child: ExcludeFocus(
        child: V2TrackRow(
          key: ValueKey('v2_album_track_row_$flatIndex'),
          index: track.trackNo ?? (flatIndex + 1),
          title: title,
          artist: artist,
          durationLabel: durationLabel,
          coverKey: track.coverKey ?? ctrl.album.coverKey,
          coversDirectory: widget.coversDirectory,
          rowHeight: kV2AlbumDetailRowHeight,
          showArtistColumn: false,
          showAlbum: false,
          showAdded: false,
          showQuality: false,
          showRating: false,
          isNowPlaying: isNowPlaying,
          isPlaying: isNowPlaying && ctrl.isPlaying,
          selected: isSelected,
          isUnavailable: unavailable,
          actions: actions,
          onTap: () => _handleRowTap(flatIndex),
          onDoubleTap: () => unawaited(ctrl.playAt(flatIndex)),
          onPlayPressed: () => unawaited(ctrl.playAt(flatIndex)),
          onSecondaryTapDown: (details) => unawaited(
            showV2TrackContextMenu(
              context,
              controller: ctrl,
              track: track,
              index: flatIndex,
              globalPosition: details.globalPosition,
            ),
          ),
        ),
      ),
    );

    if (unavailablePath != null && unavailablePath.isNotEmpty) {
      rowWidget = V2Tooltip(message: unavailablePath, child: rowWidget);
    }

    return RepaintBoundary(
      child: DefaultTextStyle.merge(
        style: tokens.typography.body,
        child: rowWidget,
      ),
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context, double maxWidth) {
    final compact = maxWidth < 640.0;
    final coverSize =
        compact ? kV2AlbumDetailCompactCoverSize : kV2AlbumDetailCoverSize;
    const headerInfo = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        V2SkeletonBlock(width: 60.0, height: 11.0, borderRadius: 4.0),
        SizedBox(height: 10.0),
        V2SkeletonBlock(width: 280.0, height: 40.0, borderRadius: 8.0),
        SizedBox(height: 12.0),
        FractionallySizedBox(
          widthFactor: 0.7,
          alignment: AlignmentDirectional.centerStart,
          child: V2SkeletonBlock(height: 14.0, borderRadius: 4.0),
        ),
        SizedBox(height: 20.0),
        Row(
          children: [
            V2SkeletonBlock(width: 92.0, height: 40.0, borderRadius: 10.0),
            SizedBox(width: 8.0),
            V2SkeletonBlock(width: 112.0, height: 40.0, borderRadius: 10.0),
          ],
        ),
      ],
    );

    return ListView(
      key: const Key('v2_album_detail_loading_skeleton'),
      padding: const EdgeInsets.only(
        top: kV2AlbumDetailTopPadding,
        bottom: kV2AlbumDetailBottomPadding,
      ),
      children: [
        if (compact) ...[
          V2SkeletonBlock(
            width: coverSize,
            height: coverSize,
            borderRadius: V2Radius.coverGrid,
          ),
          const SizedBox(height: V2Space.s4),
          headerInfo,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              V2SkeletonBlock(
                width: coverSize,
                height: coverSize,
                borderRadius: V2Radius.coverGrid,
              ),
              const SizedBox(width: kV2AlbumDetailHeaderGap),
              const Expanded(child: headerInfo),
            ],
          ),
        const SizedBox(height: kV2AlbumDetailTableTopGap),
        V2TrackTableHeader(
          indexLabel: context.t('tracks.headerNumber'),
          titleLabel: context.t('tracks.headerTitle'),
          artistLabel: context.t('tracks.headerArtist'),
          albumLabel: context.t('tracks.headerAlbum'),
          durationLabel: context.t('tracks.headerDuration'),
          showArtistColumn: false,
          showAlbum: false,
          showAdded: false,
          showActions: true,
        ),
        const SizedBox(height: V2Space.s1),
        for (var i = 0; i < 8; i++)
          const SizedBox(
            height: kV2AlbumDetailRowHeight,
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
              child: Row(
                children: [
                  SizedBox(
                    width: 32.0,
                    child: Center(
                      child: V2SkeletonBlock(
                        width: 14.0,
                        height: 10.0,
                        borderRadius: 4.0,
                      ),
                    ),
                  ),
                  SizedBox(width: V2Space.s4),
                  V2SkeletonBlock(
                    width: 40.0,
                    height: 40.0,
                    borderRadius: 6.0,
                  ),
                  SizedBox(width: V2Space.s4),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: 0.32,
                          child: V2SkeletonBlock(
                            height: 12.0,
                            borderRadius: 4.0,
                          ),
                        ),
                        SizedBox(height: 6.0),
                        FractionallySizedBox(
                          widthFactor: 0.2,
                          child: V2SkeletonBlock(
                            height: 10.0,
                            borderRadius: 4.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: V2Space.s4),
                  V2SkeletonBlock(
                    width: 32.0,
                    height: 10.0,
                    borderRadius: 4.0,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        return LayoutBuilder(
          key: const Key('v2_album_detail_screen'),
          builder: (context, constraints) {
            if (ctrl.isLoading) {
              return _buildLoadingSkeleton(context, constraints.maxWidth);
            }
            if (ctrl.errorMessageKey != null) {
              return V2ErrorState(
                key: const Key('v2_album_detail_error_state'),
                title: context.t('album.loadErrorTitle'),
                message: context.t(ctrl.errorMessageKey!),
                retryLabel: context.t('common.retry'),
                onRetry: () => unawaited(ctrl.load()),
              );
            }

            final groups = ctrl.discGroups;
            final multiDisc = ctrl.hasMultipleDiscs;

            return Focus(
              focusNode: _listFocusNode,
              onKeyEvent: _handleKeyEvent,
              child: V2Scrollbar(
                controller: _scrollController,
                child: CustomScrollView(
                  key: const Key('v2_album_detail_scroll'),
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _buildHeader(context, constraints.maxWidth),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: kV2AlbumDetailTableTopGap),
                    ),
                    if (ctrl.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: V2EmptyState(
                          key: const Key('v2_album_detail_empty_state'),
                          icon: Icons.music_note_outlined,
                          title: context.t('album.emptyTracks'),
                          description: '',
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: V2TrackTableHeader(
                          key: const Key('v2_album_detail_table_header'),
                          indexLabel: context.t('tracks.headerNumber'),
                          titleLabel: context.t('tracks.headerTitle'),
                          artistLabel: context.t('tracks.headerArtist'),
                          albumLabel: context.t('tracks.headerAlbum'),
                          durationLabel: context.t('tracks.headerDuration'),
                          showArtistColumn: false,
                          showAlbum: false,
                          showAdded: false,
                          showActions: true,
                        ),
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: V2Space.s1),
                      ),
                      for (final AlbumDiscGroup group in groups) ...[
                        if (multiDisc)
                          SliverPadding(
                            padding: EdgeInsetsDirectional.only(
                              top: group.startIndex == 0
                                  ? V2Space.s3
                                  : V2Space.s5,
                              bottom: V2Space.s2,
                              start: V2Space.s3,
                              end: V2Space.s3,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: V2SectionHeader(
                                key: ValueKey(
                                  'v2_album_disc_header_${group.discNumber}',
                                ),
                                title: context.t(
                                  'album.discHeader',
                                  args: {
                                    'disc': context.localizeDigitsText(
                                      '${group.discNumber}',
                                    ),
                                  },
                                ),
                                style: V2SectionHeaderStyle.overline,
                              ),
                            ),
                          ),
                        SliverFixedExtentList(
                          itemExtent: kV2AlbumDetailRowExtent,
                          delegate: SliverChildBuilderDelegate(
                            (ctx, i) => _buildTrackRow(
                              ctx,
                              group.tracks[i],
                              group.startIndex + i,
                            ),
                            childCount: group.tracks.length,
                          ),
                        ),
                      ],
                    ],
                    const SliverPadding(
                      padding:
                          EdgeInsets.only(bottom: kV2AlbumDetailBottomPadding),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Interactive artist link in the album header with hover/focus underline and
/// keyboard activation (`ShortcutSensitiveControl` so Enter/Space activate cleanly).
class _V2AlbumArtistLink extends StatefulWidget with ShortcutSensitiveControl {
  final String label;
  final VoidCallback? onTap;

  const _V2AlbumArtistLink({
    super.key,
    required this.label,
    this.onTap,
  });

  @override
  State<_V2AlbumArtistLink> createState() => _V2AlbumArtistLinkState();
}

class _V2AlbumArtistLinkState extends State<_V2AlbumArtistLink> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final baseStyle = tokens.typography.bodyL.copyWith(
      fontWeight: FontWeight.w600,
      color: tokens.textSecondary,
    );

    if (widget.onTap == null) {
      return BidiText(widget.label, style: baseStyle);
    }

    final active = _hovered || _focused;
    final activeStyle = baseStyle.copyWith(
      color: active ? tokens.accentText : tokens.textSecondary,
      decoration: active ? TextDecoration.underline : TextDecoration.none,
      decorationColor: active ? tokens.accentText : null,
    );

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          onFocusChange: (f) => setState(() => _focused = f),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: BidiText(widget.label, style: activeStyle),
          ),
        ),
      ),
    );
  }
}
