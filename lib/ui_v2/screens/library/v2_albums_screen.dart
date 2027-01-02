import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/library/albums/albums_controller.dart';
import '../../../features/library/albums/albums_models.dart';
import '../../../library/album_identity.dart';
import '../../../library/models.dart';
import '../../../ui/artist_names/artist_name_scope.dart';
import '../../../ui/common/shortcut_sensitive_control.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_album_card.dart';
import '../../components/v2_inputs.dart';
import '../../components/v2_menu.dart';
import '../../components/v2_scrollbar.dart';
import '../../components/v2_tooltip.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import 'v2_albums_artist_bar.dart';
import 'v2_library_header.dart';

/// Non-token layout constants traced to `AlbumsWide.dc.html`, `AlbumsList.dc.html`,
/// `Library.dc.html`, `stage6-03`, and `stage6-15`.
const double kV2AlbumsToolbarGap = V2Space.s6;
const double kV2AlbumsYearHeaderTopGap = 28.0;
const double kV2AlbumsYearHeaderBottomGap = 14.0;
const double kV2AlbumsWideGridGap = V2Space.s6;
const double kV2AlbumsSquareGridColGap = V2Space.s5;
const double kV2AlbumsSquareGridRowGap = V2Space.s6;
const double kV2AlbumsListHeaderHeight = 36.0;
const double kV2AlbumsListRowExtent = V2AlbumListRow.rowHeight + 2.0;
const double kV2AlbumsContentTopGap = V2Space.s5;
const double kV2AlbumsBottomPadding = 120.0;
const double kV2AlbumsCardTextHeight = 56.0;

/// UI v2 Albums screen (`AlbumsWide.dc.html`, `AlbumsList.dc.html` REFERENCE,
/// `Library.dc.html`, `stage6-03`, `stage6-15`).
///
/// Supports:
/// - Header with totals line and `Play all` / `Shuffle` (when playback wired)
/// - Artist filter chips row with drag reorder, `"All artists"` glass dialog,
///   and `"Reset order"` menu (`AlbumsWide.dc.html`)
/// - Toolbar with in-view filter field, Sort `V2Menu`, direction toggle, and
///   3-way view toggle (`square` / `wide` / `list`)
/// - Wide 16:9 3-column grid, Square 1:1 responsive grid, and List view with
///   sortable header + `V2AlbumListRow`
/// - Release-year grouping when sorted by `year` (unknown year last)
/// - Loading skeleton, error state, and empty states (library / artist / search)
class V2AlbumsScreen extends StatefulWidget {
  /// Backing albums controller.
  final AlbumsController controller;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Creates a [V2AlbumsScreen].
  const V2AlbumsScreen({
    super.key,
    required this.controller,
    this.coversDirectory,
    this.scrollController,
  });

  @override
  State<V2AlbumsScreen> createState() => _V2AlbumsScreenState();
}

class _V2AlbumsScreenState extends State<V2AlbumsScreen> {
  ScrollController? _ownedScrollController;

  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    super.dispose();
  }

  String _resolveArtistDisplay(BuildContext context, AlbumSummary album) {
    final raw = album.displayArtist ?? album.albumArtist;
    if (raw == null || raw.trim().isEmpty) {
      return context.t('library.unknownArtist');
    }
    if (raw.trim() == 'various') {
      return context.t('library.variousArtists');
    }
    return context.displayArtist(raw);
  }

  String _buildMetaLine(BuildContext context) {
    final ctrl = widget.controller;
    final albumPart =
        '${context.formatCountLocalized(ctrl.albumCount)} ${context.t('albums.count')}';
    final parts = <String>[albumPart];
    if (ctrl.hasArtistFilter) {
      parts.add(
        context.t(
          'albums.artistsSelectedCount',
          args: {
            'count': context.formatCountLocalized(ctrl.selectedArtistCount),
          },
        ),
      );
    }
    if (ctrl.totalTrackCount > 0) {
      parts.add(
        '${context.formatCountLocalized(ctrl.totalTrackCount)} ${context.t('tracks.count')}',
      );
    }
    return parts.join(' · ');
  }

  int _wideColumnsForWidth(double width) {
    if (width >= 880.0) return 3;
    if (width >= 540.0) return 2;
    return 1;
  }

  int _squareColumnsForWidth(double width) {
    return ((width + kV2AlbumsSquareGridColGap) ~/ 170.0).clamp(2, 6);
  }

  SliverGridDelegate _gridDelegateFor(AlbumViewMode mode, double width) {
    if (mode == AlbumViewMode.wide) {
      final cols = _wideColumnsForWidth(width);
      final tileW =
          ((width - (cols - 1) * kV2AlbumsWideGridGap) / cols).clamp(120.0, 900.0);
      final tileH = (tileW * 9.0 / 16.0) + kV2AlbumsCardTextHeight;
      return SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: kV2AlbumsWideGridGap,
        mainAxisSpacing: kV2AlbumsWideGridGap,
        mainAxisExtent: tileH,
      );
    }
    final cols = _squareColumnsForWidth(width);
    final tileW = ((width - (cols - 1) * kV2AlbumsSquareGridColGap) / cols)
        .clamp(110.0, 420.0);
    final tileH = tileW + kV2AlbumsCardTextHeight;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: cols,
      crossAxisSpacing: kV2AlbumsSquareGridColGap,
      mainAxisSpacing: kV2AlbumsSquareGridRowGap,
      mainAxisExtent: tileH,
    );
  }

  Widget _buildCard(BuildContext context, AlbumSummary album, AlbumViewMode mode) {
    final ctrl = widget.controller;
    final artist = _resolveArtistDisplay(context, album);
    final tracksText =
        '${context.formatCountLocalized(album.trackCount)} ${context.t('album.tracksCount')}';
    final subtitle = mode == AlbumViewMode.wide
        ? '$artist · $tracksText'
        : (album.year != null && album.year! > 0
            ? '$artist · ${context.localizeDigitsText(album.year.toString())}'
            : artist);

    return RepaintBoundary(
      child: V2AlbumCard(
        key: ValueKey('v2_album_card_${AlbumIdentity.forSummary(album)}'),
        title: album.album,
        subtitle: subtitle,
        coverKey: album.coverKey,
        coversDirectory: widget.coversDirectory,
        variant: mode == AlbumViewMode.wide
            ? V2AlbumCardVariant.wide
            : V2AlbumCardVariant.square,
        selected: ctrl.isAlbumSelected(album),
        onTap: () => ctrl.openAlbum(album),
        onDoubleTap: ctrl.playbackController != null
            ? () => unawaited(ctrl.playAlbum(album))
            : null,
        onPlayPressed: ctrl.playbackController != null
            ? () => unawaited(ctrl.playAlbum(album))
            : null,
        playSemanticLabel: context.t('album.playAlbum'),
      ),
    );
  }

  Widget _buildListRow(BuildContext context, AlbumSummary album) {
    final ctrl = widget.controller;
    final artist = _resolveArtistDisplay(context, album);
    final yearLabel = (album.year != null && album.year! > 0)
        ? context.localizeDigitsText(album.year.toString())
        : '—';
    final tracksLabel =
        '${context.formatCountLocalized(album.trackCount)} ${context.t('album.tracksCount')}';

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 2.0),
        child: V2AlbumListRow(
          key: ValueKey('v2_album_row_${AlbumIdentity.forSummary(album)}'),
          title: album.album,
          artist: artist,
          yearLabel: yearLabel,
          tracksLabel: tracksLabel,
          coverKey: album.coverKey,
          coversDirectory: widget.coversDirectory,
          selected: ctrl.isAlbumSelected(album),
          isNowPlaying: ctrl.isAlbumNowPlaying(album),
          onTap: () => ctrl.openAlbum(album),
          onDoubleTap: ctrl.playbackController != null
              ? () => unawaited(ctrl.playAlbum(album))
              : null,
        ),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    final ctrl = widget.controller;
    if (ctrl.viewMode == AlbumViewMode.list) {
      return KeyedSubtree(
        key: const Key('v2_albums_loading_skeleton'),
        child: V2Skeleton.listRows(count: 8),
      );
    }
    return LayoutBuilder(
      key: const Key('v2_albums_loading_skeleton'),
      builder: (context, constraints) {
        final isWide = ctrl.viewMode == AlbumViewMode.wide;
        final cols = isWide
            ? _wideColumnsForWidth(constraints.maxWidth)
            : _squareColumnsForWidth(constraints.maxWidth);
        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(
            top: kV2AlbumsContentTopGap,
            bottom: kV2AlbumsBottomPadding,
          ),
          gridDelegate: _gridDelegateFor(ctrl.viewMode, constraints.maxWidth),
          itemCount: isWide ? 6 : cols * 2,
          itemBuilder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: isWide ? 16.0 / 9.0 : 1.0,
                child: LayoutBuilder(
                  builder: (_, c) => V2SkeletonBlock(
                    height: c.maxHeight.isFinite ? c.maxHeight : 140.0,
                    borderRadius: V2Radius.coverGrid,
                  ),
                ),
              ),
              const SizedBox(height: 10.0),
              const FractionallySizedBox(
                widthFactor: 0.62,
                alignment: AlignmentDirectional.centerStart,
                child: V2SkeletonBlock(height: 14.0, borderRadius: 4.0),
              ),
              const SizedBox(height: 6.0),
              const FractionallySizedBox(
                widthFactor: 0.42,
                alignment: AlignmentDirectional.centerStart,
                child: V2SkeletonBlock(height: 12.0, borderRadius: 4.0),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final ctrl = widget.controller;
    if (ctrl.hasArtistFilter) {
      final msg = ctrl.selectedArtistCount == 1
          ? context.t('albums.noAlbumsForArtist')
          : context.t('albums.noAlbumsForArtists');
      return V2EmptyState(
        key: const Key('v2_albums_empty_artist_filter'),
        icon: Icons.album_outlined,
        title: msg,
        description: '',
        actionLabel: context.t('albums.showAll'),
        onAction: () => unawaited(ctrl.clearArtistFilter()),
      );
    }
    if (ctrl.isSearchActive) {
      return V2EmptyState(
        key: const Key('v2_albums_empty_search'),
        icon: Icons.search_rounded,
        title: context.t('albums.noMatches', args: {'query': ctrl.searchQuery}),
        description: '',
        actionLabel: context.t('common.clear'),
        onAction: () => unawaited(ctrl.clearSearch()),
      );
    }
    return V2EmptyState(
      key: const Key('v2_albums_empty_state'),
      icon: Icons.album_outlined,
      title: context.t('albums.empty'),
      description: context.t('albums.emptyDescription'),
    );
  }

  Widget _buildContent(BuildContext context) {
    final ctrl = widget.controller;
    if (ctrl.isLoading) {
      return _buildLoading(context);
    }
    if (ctrl.errorMessageKey != null) {
      return V2ErrorState(
        key: const Key('v2_albums_error_state'),
        title: context.t('albums.loadErrorTitle'),
        message: context.t(ctrl.errorMessageKey!),
        retryLabel: context.t('common.retry'),
        onRetry: () => unawaited(ctrl.load()),
      );
    }
    if (ctrl.isEmpty) {
      return _buildEmpty(context);
    }

    final mode = ctrl.viewMode;
    final albums = ctrl.albums;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (ctrl.isGroupedByYear) {
          final groups = ctrl.yearGroups;
          return V2Scrollbar(
            controller: _scrollController,
            child: CustomScrollView(
              key: const Key('v2_albums_year_grouped_scroll'),
              controller: _scrollController,
              slivers: [
                if (mode == AlbumViewMode.list)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: V2Space.s4),
                      child: _V2AlbumsListHeader(
                        sortField: ctrl.sortField,
                        sortReversed: ctrl.sortReversed,
                        onSort: ctrl.onListColumnHeaderTap,
                      ),
                    ),
                  ),
                for (var i = 0; i < groups.length; i++) ...[
                  SliverPadding(
                    padding: EdgeInsetsDirectional.only(
                      top: i == 0
                          ? kV2AlbumsYearHeaderTopGap
                          : kV2AlbumsYearHeaderTopGap,
                      bottom: kV2AlbumsYearHeaderBottomGap,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _V2AlbumYearHeader(group: groups[i]),
                    ),
                  ),
                  if (mode == AlbumViewMode.list)
                    SliverFixedExtentList(
                      itemExtent: kV2AlbumsListRowExtent,
                      delegate: SliverChildBuilderDelegate(
                        (ctx, idx) => _buildListRow(ctx, groups[i].albums[idx]),
                        childCount: groups[i].albums.length,
                      ),
                    )
                  else
                    SliverGrid(
                      gridDelegate: _gridDelegateFor(mode, width),
                      delegate: SliverChildBuilderDelegate(
                        (ctx, idx) =>
                            _buildCard(ctx, groups[i].albums[idx], mode),
                        childCount: groups[i].albums.length,
                      ),
                    ),
                ],
                const SliverPadding(
                  padding: EdgeInsets.only(bottom: kV2AlbumsBottomPadding),
                ),
              ],
            ),
          );
        }

        if (mode == AlbumViewMode.list) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: V2Space.s4),
              _V2AlbumsListHeader(
                sortField: ctrl.sortField,
                sortReversed: ctrl.sortReversed,
                onSort: ctrl.onListColumnHeaderTap,
              ),
              const SizedBox(height: V2Space.s1),
              Expanded(
                child: V2Scrollbar(
                  controller: _scrollController,
                  child: ListView.builder(
                    key: const Key('v2_albums_list_view'),
                    controller: _scrollController,
                    padding: const EdgeInsets.only(
                      bottom: kV2AlbumsBottomPadding,
                    ),
                    itemCount: albums.length,
                    itemExtent: kV2AlbumsListRowExtent,
                    itemBuilder: (ctx, idx) => _buildListRow(ctx, albums[idx]),
                  ),
                ),
              ),
            ],
          );
        }

        return V2Scrollbar(
          controller: _scrollController,
          child: GridView.builder(
            key: ValueKey('v2_albums_${mode.settingsKey}_grid'),
            controller: _scrollController,
            padding: const EdgeInsets.only(
              top: kV2AlbumsContentTopGap,
              bottom: kV2AlbumsBottomPadding,
            ),
            gridDelegate: _gridDelegateFor(mode, width),
            itemCount: albums.length,
            itemBuilder: (ctx, idx) => _buildCard(ctx, albums[idx], mode),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final hasPlayActions =
            ctrl.playbackController != null && ctrl.albumCount > 0;

        return Column(
          key: const Key('v2_albums_screen'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V2LibraryHeader(
              eyebrow: context.t('nav.library'),
              title: context.t('nav.albums'),
              meta: _buildMetaLine(context),
              showActions: hasPlayActions,
              playAllKey: const Key('v2_albums_play_all_button'),
              shuffleKey: const Key('v2_albums_shuffle_button'),
              onPlayAll: hasPlayActions ? () => unawaited(ctrl.playAll()) : null,
              onShuffle:
                  hasPlayActions ? () => unawaited(ctrl.shuffleAll()) : null,
            ),
            if (ctrl.artistChips.isNotEmpty)
              V2AlbumsArtistBar(controller: ctrl),
            _V2AlbumsToolbar(
              controller: ctrl,
            ),
            Expanded(
              child: _buildContent(context),
            ),
          ],
        );
      },
    );
  }
}

/// Toolbar row (`AlbumsWide.dc.html` + legacy filter field):
/// in-view filter on start; Sort label + `V2Menu` pill + direction button +
/// 3-way `V2SegmentedControl` (`square` / `wide` / `list`) on end.
class _V2AlbumsToolbar extends StatelessWidget {
  final AlbumsController controller;

  const _V2AlbumsToolbar({required this.controller});

  void _openSortMenu(BuildContext context, BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;
    final tokens = V2ThemeTokens.of(context);

    showV2Menu(
      context,
      globalPosition: origin,
      entries: [
        for (final field in AlbumSortField.values)
          V2MenuItem(
            label: context.t(field.labelKey),
            icon: field == controller.sortField ? Icons.check_rounded : null,
            trailing: field == controller.sortField
                ? Icon(Icons.circle, size: 6.0, color: tokens.accent)
                : null,
            onSelected: () => controller.setSortField(field),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final dirTooltip = controller.sortReversed
        ? context.t('common.sortDescending')
        : context.t('common.sortAscending');

    final filterField = V2LibraryFilterField(
      query: controller.searchQuery,
      hintText: context.t('albums.filterHint'),
      fieldKey: const Key('v2_albums_filter_field'),
      clearKey: const Key('v2_albums_filter_clear'),
      onChanged: (q) => unawaited(controller.setSearchQuery(q)),
    );

    final sortAndView = Wrap(
      spacing: V2Space.s2,
      runSpacing: V2Space.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          context.t('common.sort'),
          style: tokens.typography.bodyS.copyWith(
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        Builder(
          builder: (anchorCtx) => _V2AlbumSortButton(
            key: const Key('v2_albums_sort_button'),
            label: context.t(controller.sortField.labelKey),
            onPressed: () => _openSortMenu(context, anchorCtx),
          ),
        ),
        V2Tooltip(
          message: dirTooltip,
          child: _V2AlbumDirectionButton(
            key: const Key('v2_albums_sort_direction_button'),
            reversed: controller.sortReversed,
            semanticLabel: dirTooltip,
            onPressed: controller.toggleSortDirection,
          ),
        ),
        V2SegmentedControl<AlbumViewMode>(
          key: const Key('v2_albums_view_toggle'),
          value: controller.viewMode,
          onChanged: controller.setViewMode,
          options: [
            V2SegmentedOption(
              value: AlbumViewMode.square,
              icon: Icons.grid_view_rounded,
              semanticLabel: context.t('view.square'),
            ),
            V2SegmentedOption(
              value: AlbumViewMode.wide,
              icon: Icons.crop_16_9_rounded,
              semanticLabel: context.t('view.wide'),
            ),
            V2SegmentedOption(
              value: AlbumViewMode.list,
              icon: Icons.view_list_rounded,
              semanticLabel: context.t('view.list'),
            ),
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2AlbumsToolbarGap),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 680.0) {
            return Wrap(
              spacing: V2Space.s3,
              runSpacing: V2Space.s2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [filterField, sortAndView],
            );
          }
          return Row(
            children: [
              filterField,
              const Spacer(),
              sortAndView,
            ],
          );
        },
      ),
    );
  }
}

/// Year group section header matching `AlbumsWide.dc.html`:
/// `20/26/800` year label (`textPrimary`) + `12 px` gap + `13` count (`textSecondary`).
class _V2AlbumYearHeader extends StatelessWidget {
  final V2AlbumYearGroup group;

  const _V2AlbumYearHeader({required this.group});

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final yearText = group.year != null
        ? context.localizeDigitsText(group.year.toString())
        : context.t('albums.unknownYear');
    final countText =
        '${context.formatCountLocalized(group.albums.length)} ${context.t('albums.count')}';

    return Semantics(
      header: true,
      child: Row(
        key: ValueKey('v2_album_year_header_${group.year ?? 'unknown'}'),
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              yearText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.title.copyWith(
                fontSize: 20.0,
                height: 26.0 / 20.0,
                fontWeight: FontWeight.w800,
                color: tokens.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: V2Space.s3),
          Text(
            countText,
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.body.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Column header row for Albums List view (`AlbumsList.dc.html` REFERENCE),
/// matching `V2AlbumListRow` column widths and responsive breakpoints.
class _V2AlbumsListHeader extends StatelessWidget {
  final AlbumSortField sortField;
  final bool sortReversed;
  final ValueChanged<AlbumSortField> onSort;

  const _V2AlbumsListHeader({
    required this.sortField,
    required this.sortReversed,
    required this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final showYear = width >= 820;
        final showTracks = width >= 600;
        final showSeparateArtist = width >= 460;
        final gap = width >= 520 ? V2AlbumListRow.colGap : V2Space.s3;

        return Container(
          key: const Key('v2_albums_list_header'),
          height: kV2AlbumsListHeaderHeight,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: tokens.borderDefault, width: 1.0),
            ),
          ),
          child: Row(
            children: [
              const SizedBox(width: V2AlbumListRow.coverSize),
              SizedBox(width: gap),
              Expanded(
                flex: 15,
                child: _V2AlbumHeaderCell(
                  label: context.t('tracks.headerAlbum'),
                  active: sortField == AlbumSortField.title,
                  descending: sortReversed,
                  onTap: () => onSort(AlbumSortField.title),
                ),
              ),
              if (showSeparateArtist) ...[
                SizedBox(width: gap),
                Expanded(
                  flex: 10,
                  child: _V2AlbumHeaderCell(
                    label: context.t('tracks.headerArtist'),
                    active: sortField == AlbumSortField.artist,
                    descending: sortReversed,
                    onTap: () => onSort(AlbumSortField.artist),
                  ),
                ),
              ],
              if (showYear) ...[
                SizedBox(width: gap),
                SizedBox(
                  width: V2AlbumListRow.yearColWidth,
                  child: _V2AlbumHeaderCell(
                    label: context.t('albums.headerYear'),
                    active: sortField == AlbumSortField.year,
                    descending: sortReversed,
                    onTap: () => onSort(AlbumSortField.year),
                  ),
                ),
              ],
              if (showTracks) ...[
                SizedBox(width: gap),
                SizedBox(
                  width: V2AlbumListRow.tracksColWidth,
                  child: _V2AlbumHeaderCell(
                    label: context.t('albums.headerTracks'),
                    active: false,
                    descending: false,
                  ),
                ),
              ],
              const SizedBox(width: V2Space.s2),
              const SizedBox(width: V2AlbumListRow.actionsColWidth),
            ],
          ),
        );
      },
    );
  }
}

class _V2AlbumHeaderCell extends StatelessWidget {
  final String label;
  final bool active;
  final bool descending;
  final VoidCallback? onTap;

  const _V2AlbumHeaderCell({
    required this.label,
    required this.active,
    required this.descending,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final text =
        tokens.typography.uppercaseOverline ? label.toUpperCase() : label;
    final color = active ? tokens.textPrimary : tokens.textTertiary;

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.overline.copyWith(color: color),
          ),
        ),
        if (active) ...[
          const SizedBox(width: V2Space.s1),
          Icon(
            descending
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded,
            size: 14.0,
            color: tokens.textPrimary,
          ),
        ],
      ],
    );

    if (onTap == null) return row;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: kV2AlbumsListHeaderHeight,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: row,
          ),
        ),
      ),
    );
  }
}

class _V2AlbumSortButton extends StatelessWidget with ShortcutSensitiveControl {
  final String label;
  final VoidCallback onPressed;

  const _V2AlbumSortButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          height: V2Layout.controlHeightSm,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(kV2LibrarySortChipRadius),
            border: Border.all(color: tokens.borderDefault, width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: tokens.typography.bodyS.copyWith(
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

class _V2AlbumDirectionButton extends StatelessWidget
    with ShortcutSensitiveControl {
  final bool reversed;
  final String semanticLabel;
  final VoidCallback onPressed;

  const _V2AlbumDirectionButton({
    super.key,
    required this.reversed,
    required this.semanticLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          width: V2Layout.controlHeightMd,
          height: V2Layout.controlHeightSm,
          decoration: BoxDecoration(
            color: tokens.surface2,
            borderRadius: BorderRadius.circular(V2Radius.control),
            border: Border.all(color: tokens.borderDefault, width: 1.0),
          ),
          child: Center(
            child: Icon(
              reversed
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              size: 16.0,
              color: tokens.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
