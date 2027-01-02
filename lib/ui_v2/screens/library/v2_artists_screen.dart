import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;

import '../../../features/library/artists/artists_controller.dart';
import '../../../features/library/artists/artists_models.dart';
import '../../../library/models.dart';
import '../../../ui/glass/glass_scope.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../../ui/settings/app_shortcuts.dart';
import '../../components/v2_artist_card.dart';
import '../../components/v2_artwork.dart';
import '../../components/v2_button.dart';
import '../../components/v2_inputs.dart';
import '../../components/v2_menu.dart';
import '../../components/v2_scrollbar.dart';
import '../../components/v2_tooltip.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import '../../tokens/v2_motion.dart';
import 'v2_library_header.dart';

/// Non-token layout constants sourced from `ArtistsList.dc.html` & `stage6-03` §2.
const double kV2ArtistsHeaderTopPadding = 20.0;
const double kV2ArtistsGridTopGap = 24.0;
const double kV2ArtistsGridCrossSpacing = 20.0;
const double kV2ArtistsGridMainSpacing = 24.0;
const double kV2ArtistsGridColUnit = 170.0;
const double kV2ArtistsCardFooterHeight = 58.0;
const double kV2ArtistsListTopGap = 20.0;
const double kV2ArtistsListHeaderHeight = 36.0;
const double kV2ArtistsListRowHeight = 56.0;
const double kV2ArtistsListRowGap = 2.0;
const double kV2ArtistsListRowExtent =
    kV2ArtistsListRowHeight + kV2ArtistsListRowGap;
const double kV2ArtistsListAvatarSize = 40.0;
const double kV2ArtistsListCountColWidth = 100.0;
const double kV2ArtistsListColGap = 16.0;
const double kV2ArtistsListHorizontalPad = 12.0;
const double kV2ArtistsBottomPadding = 120.0;

/// UI v2 Artists library screen (`ArtistsList.dc.html`, `stage6-03` §2).
///
/// Supports three view modes persisted via [ArtistsController]:
/// - Circle avatar grid (default, `V2ArtistCardShape.circle`)
/// - Rounded-square avatar grid (`V2ArtistCardShape.square`)
/// - Compact list rows (`56 px` height, `40 px` circular avatar, name, albums,
///   tracks; the board's `TIME` column is omitted because `ArtistSummary` does
///   not carry duration data)
///
/// Note: Artist Merge and Artist Rules (`ArtistMerge.dc.html`) are deferred to
/// a dedicated later prompt.
class V2ArtistsScreen extends StatefulWidget {
  /// Backing artists controller.
  final ArtistsController controller;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Optional external [FocusNode] for keyboard list/grid navigation.
  final FocusNode? listFocusNode;

  /// Creates a [V2ArtistsScreen].
  const V2ArtistsScreen({
    super.key,
    required this.controller,
    this.coversDirectory,
    this.scrollController,
    this.listFocusNode,
  });

  @override
  State<V2ArtistsScreen> createState() => _V2ArtistsScreenState();
}

class _V2ArtistsScreenState extends State<V2ArtistsScreen> {
  ScrollController? _ownedScrollController;
  FocusNode? _ownedFocusNode;

  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());

  FocusNode get _listFocusNode =>
      widget.listFocusNode ??
      (_ownedFocusNode ??= FocusNode(debugLabel: 'V2ArtistsListFocus'));

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Space stays global playback.
    if (isSpaceKey(event)) return KeyEventResult.ignored;

    if (isArrowDownKey(event)) {
      widget.controller.moveSelection(1);
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      widget.controller.moveSelection(-1);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && isEnterKey(event)) {
      widget.controller.openSelectedArtist();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        matchesShortcut(event, AppShortcutId.back) &&
        widget.controller.selectedArtistKey != null) {
      widget.controller.selectArtist(null);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _openSortMenu(BuildContext context, BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;
    final tokens = V2ThemeTokens.of(context);
    final current = widget.controller.sortField;

    unawaited(
      showV2Menu(
        context,
        globalPosition: origin,
        entries: [
          for (final field in ArtistSortField.values)
            V2MenuItem(
              label: context.t(field.labelKey),
              trailing: field == current
                  ? Icon(
                      Icons.check_rounded,
                      size: 14.0,
                      color: tokens.accent,
                    )
                  : null,
              onSelected: () => widget.controller.setSortField(field),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderAndControls(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    final tokens = V2ThemeTokens.of(context);
    final eyebrow = tokens.typography.uppercaseOverline
        ? context.t('nav.library').toUpperCase()
        : context.t('nav.library');
    final metaText =
        '${context.formatCountLocalized(ctrl.artistCount)} ${context.t('artists.count')}';

    final titleBlock = Column(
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
        Text(
          context.t('nav.artists'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.display.copyWith(color: tokens.textPrimary),
        ),
        const SizedBox(height: 2.0),
        Text(
          metaText,
          key: const Key('v2_artists_meta'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyL.copyWith(color: tokens.textSecondary),
        ),
      ],
    );

    final controls = Padding(
      padding: const EdgeInsetsDirectional.only(
        bottom: kV2LibraryHeaderActionsBottomPad,
      ),
      child: Wrap(
        spacing: V2Space.s2,
        runSpacing: V2Space.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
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
            builder: (anchorCtx) => _V2ArtistSortChipButton(
              key: const Key('v2_artists_sort_button'),
              label: context.t(ctrl.sortField.labelKey),
              onPressed: () => _openSortMenu(context, anchorCtx),
            ),
          ),
          V2Tooltip(
            message: ctrl.sortReversed
                ? context.t('common.sortDescending')
                : context.t('common.sortAscending'),
            child: SizedBox(
              width: kV2LibrarySortDirectionWidth,
              height: kV2LibrarySortChipHeight,
              child: V2Button.icon(
                key: const Key('v2_artists_sort_direction'),
                icon: ctrl.sortReversed
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                semanticLabel: ctrl.sortReversed
                    ? context.t('common.sortDescending')
                    : context.t('common.sortAscending'),
                variant: V2ButtonVariant.secondary,
                size: V2ButtonSize.sm,
                onPressed: ctrl.toggleSortDirection,
              ),
            ),
          ),
          const SizedBox(width: V2Space.s1),
          V2SegmentedControl<ArtistViewMode>(
            key: const Key('v2_artists_view_toggle'),
            value: ctrl.viewMode,
            semanticLabel: context.t('nav.artists'),
            options: [
              V2SegmentedOption(
                value: ArtistViewMode.circle,
                icon: Icons.circle_outlined,
                semanticLabel: context.t('view.circle'),
              ),
              V2SegmentedOption(
                value: ArtistViewMode.square,
                icon: Icons.crop_square_rounded,
                semanticLabel: context.t('view.square'),
              ),
              V2SegmentedOption(
                value: ArtistViewMode.list,
                icon: Icons.format_list_bulleted_rounded,
                semanticLabel: context.t('view.list'),
              ),
            ],
            onChanged: ctrl.setViewMode,
          ),
        ],
      ),
    );

    final narrow = maxWidth < 680.0;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistsHeaderTopPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow) ...[
            titleBlock,
            const SizedBox(height: V2Space.s3),
            controls,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titleBlock),
                const SizedBox(width: V2Space.s4),
                controls,
              ],
            ),
          const SizedBox(height: V2Space.s3),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2LibraryFilterField(
              fieldKey: const Key('v2_artists_search_field'),
              clearKey: const Key('v2_artists_search_clear'),
              query: ctrl.searchQuery,
              hintText: context.t('artists.filterHint'),
              onChanged: (val) => unawaited(ctrl.setSearchQuery(val)),
            ),
          ),
        ],
      ),
    );
  }

  int _columnCountForWidth(double width) {
    final minCols = width < 480.0 ? 2 : 3;
    return ((width + kV2ArtistsGridCrossSpacing) / kV2ArtistsGridColUnit)
        .floor()
        .clamp(minCols, 6);
  }

  Widget _buildGridView(
    BuildContext context,
    double maxWidth,
    V2ArtistCardShape shape,
  ) {
    final ctrl = widget.controller;
    final artists = ctrl.artists;
    final cols = _columnCountForWidth(maxWidth);
    final totalGaps = kV2ArtistsGridCrossSpacing * (cols - 1);
    final cardWidth = math.max(96.0, (maxWidth - totalGaps) / cols);
    final mainAxisExtent = cardWidth + kV2ArtistsCardFooterHeight;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistsGridTopGap),
      child: V2Scrollbar(
        controller: _scrollController,
        child: GridView.builder(
          key: Key('v2_artists_grid_${shape.name}'),
          controller: _scrollController,
          padding: const EdgeInsetsDirectional.only(
            bottom: kV2ArtistsBottomPadding,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: kV2ArtistsGridCrossSpacing,
            mainAxisSpacing: kV2ArtistsGridMainSpacing,
            mainAxisExtent: mainAxisExtent,
          ),
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            final displayName = ctrl.displayNameFor(artist);
            final subtitle = context.t(
              'artists.albumsAndTracks',
              args: {
                'albums': context.formatCountLocalized(artist.albumCount),
                'tracks': context.formatCountLocalized(artist.trackCount),
              },
            );
            return V2ArtistCard(
              key: ValueKey<String>('v2_artist_card_${artist.key}'),
              name: displayName,
              subtitle: subtitle,
              shape: shape,
              coversDirectory: widget.coversDirectory,
              selected: ctrl.isSelected(artist),
              onTap: () => ctrl.openArtist(artist),
            );
          },
        ),
      ),
    );
  }

  Widget _buildListView(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    final artists = ctrl.artists;
    final showCompactCols = maxWidth < 460.0;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistsListTopGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _V2ArtistsListHeader(
            sortField: ctrl.sortField,
            sortReversed: ctrl.sortReversed,
            compact: showCompactCols,
            onSortColumn: ctrl.onColumnHeaderTap,
          ),
          const SizedBox(height: V2Space.s1),
          Expanded(
            child: V2Scrollbar(
              controller: _scrollController,
              child: ListView.builder(
                key: const Key('v2_artists_list_view'),
                controller: _scrollController,
                itemExtent: kV2ArtistsListRowExtent,
                padding: const EdgeInsetsDirectional.only(
                  bottom: kV2ArtistsBottomPadding,
                ),
                itemCount: artists.length,
                itemBuilder: (context, index) {
                  final artist = artists[index];
                  final displayName = ctrl.displayNameFor(artist);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: kV2ArtistsListRowGap),
                    child: _V2ArtistListRow(
                      key: ValueKey<String>('v2_artist_row_${artist.key}'),
                      artist: artist,
                      displayName: displayName,
                      selected: ctrl.isSelected(artist),
                      compact: showCompactCols,
                      coversDirectory: widget.coversDirectory,
                      onTap: () {
                        _listFocusNode.requestFocus();
                        ctrl.selectArtist(artist.key);
                      },
                      onDoubleTap: () => ctrl.openArtist(artist),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    if (ctrl.viewMode == ArtistViewMode.list) {
      return Padding(
        key: const Key('v2_artists_loading_skeleton'),
        padding: const EdgeInsetsDirectional.only(top: kV2ArtistsListTopGap),
        child: V2Skeleton.listRows(count: 8),
      );
    }

    final cols = _columnCountForWidth(maxWidth);
    final totalGaps = kV2ArtistsGridCrossSpacing * (cols - 1);
    final cardWidth = math.max(96.0, (maxWidth - totalGaps) / cols);
    final isCircle = ctrl.viewMode == ArtistViewMode.circle;

    return Padding(
      key: const Key('v2_artists_loading_skeleton'),
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistsGridTopGap),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: kV2ArtistsGridCrossSpacing,
          mainAxisSpacing: kV2ArtistsGridMainSpacing,
          mainAxisExtent: cardWidth + kV2ArtistsCardFooterHeight,
        ),
        itemCount: cols * 2,
        itemBuilder: (_, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              isCircle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            V2SkeletonBlock(
              width: cardWidth,
              height: cardWidth,
              borderRadius: isCircle ? cardWidth * 0.5 : V2Radius.coverGrid,
            ),
            const SizedBox(height: 10.0),
            V2SkeletonBlock(
              width: cardWidth * 0.65,
              height: 14.0,
              borderRadius: V2Radius.xs,
            ),
            const SizedBox(height: 6.0),
            V2SkeletonBlock(
              width: cardWidth * 0.45,
              height: 12.0,
              borderRadius: V2Radius.xs,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, double maxWidth) {
    final ctrl = widget.controller;
    if (ctrl.isLoading) {
      return _buildLoadingSkeleton(context, maxWidth);
    }
    if (ctrl.errorMessageKey != null) {
      return Center(
        child: V2ErrorState(
          key: const Key('v2_artists_error_state'),
          title: context.t(ctrl.errorMessageKey!),
          message: context.t('artists.emptyDescription'),
          retryLabel: context.t('common.retry'),
          onRetry: () => unawaited(ctrl.load()),
        ),
      );
    }
    if (ctrl.isEmpty) {
      return Center(
        child: V2EmptyState(
          key: const Key('v2_artists_empty_state'),
          icon: Icons.person_outline_rounded,
          title: ctrl.isSearchActive
              ? context.t(
                  'artists.emptySearch',
                  args: {'query': ctrl.searchQuery},
                )
              : context.t('artists.emptyLibrary'),
          description: ctrl.isSearchActive
              ? ''
              : context.t('artists.emptyDescription'),
          actionLabel: ctrl.isSearchActive ? context.t('common.clear') : null,
          onAction: ctrl.isSearchActive
              ? () => unawaited(ctrl.clearSearch())
              : null,
        ),
      );
    }

    return switch (ctrl.viewMode) {
      ArtistViewMode.circle =>
        _buildGridView(context, maxWidth, V2ArtistCardShape.circle),
      ArtistViewMode.square =>
        _buildGridView(context, maxWidth, V2ArtistCardShape.square),
      ArtistViewMode.list => _buildListView(context, maxWidth),
    };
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
            return ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderAndControls(context, maxWidth),
                  Expanded(child: _buildBody(context, maxWidth)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Pill-shaped sort selector matching `ArtistsList.dc.html` (`height: 28`,
/// `border-radius: 14`, `surface.2`, `1px` `border.subtle`).
class _V2ArtistSortChipButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _V2ArtistSortChipButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  State<_V2ArtistSortChipButton> createState() =>
      _V2ArtistSortChipButtonState();
}

class _V2ArtistSortChipButtonState extends State<_V2ArtistSortChipButton> {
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

/// Column header row for Artists list view (`ArtistsList.dc.html` frame 3).
class _V2ArtistsListHeader extends StatelessWidget {
  final ArtistSortField sortField;
  final bool sortReversed;
  final bool compact;
  final ValueChanged<ArtistSortField> onSortColumn;

  const _V2ArtistsListHeader({
    required this.sortField,
    required this.sortReversed,
    required this.compact,
    required this.onSortColumn,
  });

  Widget _headerCell(
    BuildContext context, {
    required String label,
    required ArtistSortField field,
    required Key cellKey,
  }) {
    final tokens = V2ThemeTokens.of(context);
    final active = sortField == field;
    final display =
        tokens.typography.uppercaseOverline ? label.toUpperCase() : label;
    return GestureDetector(
      key: cellKey,
      behavior: HitTestBehavior.opaque,
      onTap: () => onSortColumn(field),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                display,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.overline.copyWith(
                  color: active ? tokens.textPrimary : tokens.textTertiary,
                ),
              ),
            ),
            if (active) ...[
              const SizedBox(width: V2Space.s1),
              Icon(
                sortReversed
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 14.0,
                color: tokens.textPrimary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final countWidth = compact ? 76.0 : kV2ArtistsListCountColWidth;

    return Container(
      key: const Key('v2_artists_list_header'),
      height: kV2ArtistsListHeaderHeight,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: kV2ArtistsListHorizontalPad,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Row(
        children: [
          const SizedBox(width: kV2ArtistsListAvatarSize),
          const SizedBox(width: kV2ArtistsListColGap),
          Expanded(
            child: _headerCell(
              context,
              label: context.t('artists.headerArtist'),
              field: ArtistSortField.name,
              cellKey: const Key('v2_artists_col_name'),
            ),
          ),
          const SizedBox(width: kV2ArtistsListColGap),
          SizedBox(
            width: countWidth,
            child: _headerCell(
              context,
              label: context.t('artists.headerAlbums'),
              field: ArtistSortField.mostAlbums,
              cellKey: const Key('v2_artists_col_albums'),
            ),
          ),
          const SizedBox(width: kV2ArtistsListColGap),
          SizedBox(
            width: countWidth,
            child: _headerCell(
              context,
              label: context.t('artists.headerTracks'),
              field: ArtistSortField.mostSongs,
              cellKey: const Key('v2_artists_col_tracks'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact list row matching `ArtistsList.dc.html` frame 3 (`56 px` height,
/// `40 px` circular avatar, name, albums count, tracks count).
class _V2ArtistListRow extends StatefulWidget {
  final ArtistSummary artist;
  final String displayName;
  final bool selected;
  final bool compact;
  final String? coversDirectory;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  const _V2ArtistListRow({
    super.key,
    required this.artist,
    required this.displayName,
    required this.selected,
    required this.compact,
    required this.coversDirectory,
    required this.onTap,
    required this.onDoubleTap,
  });

  @override
  State<_V2ArtistListRow> createState() => _V2ArtistListRowState();
}

class _V2ArtistListRowState extends State<_V2ArtistListRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );
    final countWidth = widget.compact ? 76.0 : kV2ArtistsListCountColWidth;

    final Color bg;
    if (widget.selected) {
      bg = tokens.tintSelectedRow;
    } else if (_hovered) {
      bg = tokens.stateHover;
    } else {
      bg = Colors.transparent;
    }

    final albumsText =
        '${context.formatCountLocalized(widget.artist.albumCount)} ${context.t('albums.count')}';
    final tracksText =
        '${context.formatCountLocalized(widget.artist.trackCount)} ${context.t('tracks.count')}';

    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${widget.displayName}, $albumsText, $tracksText',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (!_hovered) setState(() => _hovered = true);
        },
        onExit: (_) {
          if (_hovered) setState(() => _hovered = false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onDoubleTap: widget.onDoubleTap,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: bg),
            duration: motion.duration,
            curve: motion.curve,
            builder: (context, color, child) => Container(
              height: kV2ArtistsListRowHeight,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: kV2ArtistsListHorizontalPad,
              ),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(V2Radius.sm),
                border: widget.selected
                    ? Border.all(color: tokens.tintSelectedRowRing)
                    : null,
              ),
              child: child,
            ),
            child: Row(
              children: [
                V2Artwork.round(
                  name: widget.displayName,
                  size: kV2ArtistsListAvatarSize,
                  coversDirectory: widget.coversDirectory,
                ),
                const SizedBox(width: kV2ArtistsListColGap),
                Expanded(
                  child: BidiText(
                    widget.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.bodyL.copyWith(
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: kV2ArtistsListColGap),
                SizedBox(
                  width: countWidth,
                  child: Text(
                    albumsText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: kV2ArtistsListColGap),
                SizedBox(
                  width: countWidth,
                  child: Text(
                    tracksText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
