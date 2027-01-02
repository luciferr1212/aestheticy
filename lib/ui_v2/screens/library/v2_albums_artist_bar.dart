import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent;

import '../../../features/library/albums/albums_controller.dart';
import '../../../features/library/albums/albums_models.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../../ui/settings/app_shortcuts.dart';
import '../../components/v2_button.dart';
import '../../components/v2_chip_and_tabs.dart';
import '../../components/v2_inputs.dart';
import '../../components/v2_menu.dart';
import '../../components/v2_scrollbar.dart';
import '../../components/v2_surface.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Non-token layout constants traced to `AlbumsWide.dc.html` & `stage6-15`.
const double kV2ArtistBarTopGap = V2Space.s6;
const double kV2ArtistBarHeight = 34.0;
const double kV2AllArtistsDialogWidth = 480.0;
const double kV2AllArtistsDialogMaxHeight = 520.0;
const double kV2AllArtistsDialogRowHeight = 40.0;
const double kV2AllArtistsDialogPadding = V2Space.s6;

/// Horizontal artist filter chip bar matching `AlbumsWide.dc.html`:
/// - Leading `"All artists ▾"` chip opening [showV2AllArtistsDialog]
/// - Horizontally scrollable, drag-reorderable artist filter chips (`V2Chip`,
///   selected = sand tint + border) with mouse-wheel scroll and subtle end fade
/// - Trailing `…` button opening a `V2Menu` with `"Reset order"` (and `"Show all"`
///   when an artist filter is active)
class V2AlbumsArtistBar extends StatefulWidget {
  /// Backing albums controller.
  final AlbumsController controller;

  /// Creates a [V2AlbumsArtistBar].
  const V2AlbumsArtistBar({
    super.key,
    required this.controller,
  });

  @override
  State<V2AlbumsArtistBar> createState() => _V2AlbumsArtistBarState();
}

class _V2AlbumsArtistBarState extends State<V2AlbumsArtistBar> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _scrollController.hasClients) {
      final delta = event.scrollDelta.dy != 0.0
          ? event.scrollDelta.dy
          : event.scrollDelta.dx;
      final target = (_scrollController.offset + delta).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    }
  }

  void _openAllArtistsDialog(BuildContext context) {
    unawaited(
      showV2AllArtistsDialog(
        context,
        artists: widget.controller.allArtists,
        selectedKeys: widget.controller.selectedArtistKeys,
        onApply: (next) => unawaited(
          widget.controller.setSelectedArtistKeys(next),
        ),
      ),
    );
  }

  void _openOverflowMenu(BuildContext context, BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;
    final ctrl = widget.controller;

    showV2Menu(
      context,
      globalPosition: origin,
      entries: [
        if (ctrl.hasArtistFilter)
          V2MenuItem(
            label: context.t('albums.showAll'),
            icon: Icons.filter_alt_off_rounded,
            onSelected: () => unawaited(ctrl.clearArtistFilter()),
          ),
        V2MenuItem(
          label: context.t('albums.resetArtistOrder'),
          icon: Icons.refresh_rounded,
          onSelected: ctrl.resetArtistChipsOrder,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final displayed = ctrl.displayedArtistChips;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2ArtistBarTopGap),
      child: SizedBox(
        key: const Key('v2_albums_artist_bar'),
        height: kV2ArtistBarHeight,
        child: Row(
          children: [
            V2Chip(
              key: const Key('v2_albums_all_artists_chip'),
              label: context.t('albums.allArtistsButton'),
              selected: !ctrl.hasArtistFilter,
              trailingIcon: Icons.keyboard_arrow_down_rounded,
              onPressed: () => _openAllArtistsDialog(context),
            ),
            const SizedBox(width: V2Space.s2),
            Expanded(
              child: Listener(
                onPointerSignal: _onPointerSignal,
                child: ReorderableListView.builder(
                  scrollController: _scrollController,
                  scrollDirection: Axis.horizontal,
                  buildDefaultDragHandles: false,
                  itemCount: displayed.length,
                  onReorderItem: ctrl.reorderArtistChips,
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      type: MaterialType.transparency,
                      child: child,
                    );
                  },
                  itemBuilder: (context, index) {
                    final artist = displayed[index];
                    final selected =
                        ctrl.selectedArtistKeys.contains(artist.key);
                    return ReorderableDragStartListener(
                      key: ValueKey('v2_artist_chip_${artist.key}'),
                      index: index,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: V2Space.s2,
                        ),
                        child: Center(
                          child: V2Chip(
                            key: ValueKey('v2_artist_chip_btn_${artist.key}'),
                            label: artist.name,
                            selected: selected,
                            onPressed: () =>
                                unawaited(ctrl.toggleArtistKey(artist.key)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: V2Space.s1),
            Builder(
              builder: (anchorCtx) => V2Button.icon(
                key: const Key('v2_albums_artist_bar_more'),
                icon: Icons.more_horiz_rounded,
                semanticLabel: context.t('albums.resetArtistOrder'),
                tooltip: context.t('albums.resetArtistOrder'),
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: () => _openOverflowMenu(context, anchorCtx),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the glass "All artists" multi-select filter dialog matching
/// `AlbumsWide.dc.html` frame 4 (`width: 480`, `padding: 24`, `radius: 22`,
/// `V2GlassTier.floating`, search field, `40 px` checkbox rows with track counts,
/// `Clear` / `Cancel` / `Done` footer).
Future<void> showV2AllArtistsDialog(
  BuildContext context, {
  required List<AlbumArtistChip> artists,
  required Set<String> selectedKeys,
  required ValueChanged<Set<String>> onApply,
}) async {
  await showDialog<void>(
    context: context,
    barrierColor: V2SystemUi.searchScrim,
    builder: (dialogCtx) => V2AllArtistsDialog(
      artists: artists,
      selectedKeys: selectedKeys,
      onApply: (next) {
        Navigator.of(dialogCtx).pop();
        onApply(next);
      },
    ),
  );
}

/// Glass All-artists multi-select filter dialog (`AlbumsWide.dc.html` frame 4).
class V2AllArtistsDialog extends StatefulWidget {
  /// All artists available for selection.
  final List<AlbumArtistChip> artists;

  /// Initially selected canonical artist keys.
  final Set<String> selectedKeys;

  /// Called with the confirmed selection when the user presses Done.
  final ValueChanged<Set<String>> onApply;

  /// Creates a [V2AllArtistsDialog].
  const V2AllArtistsDialog({
    super.key,
    required this.artists,
    required this.selectedKeys,
    required this.onApply,
  });

  @override
  State<V2AllArtistsDialog> createState() => _V2AllArtistsDialogState();
}

class _V2AllArtistsDialogState extends State<V2AllArtistsDialog> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late Set<String> _draft;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _draft = Set<String>.from(widget.selectedKeys);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _toggle(String key) {
    setState(() {
      if (!_draft.remove(key)) {
        _draft.add(key);
      }
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && matchesShortcut(event, AppShortcutId.back)) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.artists
        : [
            for (final a in widget.artists)
              if (a.name.toLowerCase().contains(q)) a,
          ];

    return Focus(
      onKeyEvent: _handleKey,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(V2Space.s4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: kV2AllArtistsDialogWidth,
              maxHeight: kV2AllArtistsDialogMaxHeight,
            ),
            child: V2Surface(
              key: const Key('v2_all_artists_dialog'),
              kind: V2SurfaceKind.glass,
              glassTier: V2GlassTier.floating,
              borderRadius: V2Radius.lg,
              padding: const EdgeInsets.all(kV2AllArtistsDialogPadding),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.t('albums.allArtistsButton'),
                      style: tokens.typography.titleS.copyWith(
                        fontSize: 17.0,
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14.0),
                    V2TextField(
                      key: const Key('v2_all_artists_search_field'),
                      controller: _searchController,
                      height: 36.0,
                      hintText: context.t('albums.searchArtists'),
                      leading: Icon(
                        Icons.search_rounded,
                        size: 16.0,
                        color: tokens.textSecondary,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    const SizedBox(height: V2Space.s3),
                    Flexible(
                      child: filtered.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: V2Space.s6,
                                ),
                                child: Text(
                                  context.t('albums.noArtistsFound'),
                                  style: tokens.typography.body.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            )
                          : V2Scrollbar(
                              controller: _scrollController,
                              child: ListView.builder(
                                controller: _scrollController,
                                shrinkWrap: true,
                                itemCount: filtered.length,
                                itemExtent: kV2AllArtistsDialogRowHeight + 2.0,
                                itemBuilder: (context, index) {
                                  final artist = filtered[index];
                                  final selected = _draft.contains(artist.key);
                                  return _V2AllArtistsRow(
                                    key: ValueKey(
                                      'v2_all_artists_row_${artist.key}',
                                    ),
                                    artist: artist,
                                    selected: selected,
                                    onToggle: () => _toggle(artist.key),
                                  );
                                },
                              ),
                            ),
                    ),
                    const SizedBox(height: V2Space.s5),
                    Row(
                      children: [
                        V2Button(
                          key: const Key('v2_all_artists_clear'),
                          label: context.t('common.clear'),
                          variant: V2ButtonVariant.ghost,
                          size: V2ButtonSize.md,
                          onPressed: _draft.isEmpty
                              ? null
                              : () => setState(() => _draft.clear()),
                        ),
                        const Spacer(),
                        V2Button(
                          key: const Key('v2_all_artists_cancel'),
                          label: context.t('common.cancel'),
                          variant: V2ButtonVariant.ghost,
                          size: V2ButtonSize.md,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: V2Space.s2),
                        V2Button(
                          key: const Key('v2_all_artists_done'),
                          label: context.t('common.done'),
                          variant: V2ButtonVariant.primary,
                          size: V2ButtonSize.md,
                          onPressed: () => widget.onApply(
                            Set<String>.unmodifiable(_draft),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _V2AllArtistsRow extends StatefulWidget {
  final AlbumArtistChip artist;
  final bool selected;
  final VoidCallback onToggle;

  const _V2AllArtistsRow({
    super.key,
    required this.artist,
    required this.selected,
    required this.onToggle,
  });

  @override
  State<_V2AllArtistsRow> createState() => _V2AllArtistsRowState();
}

class _V2AllArtistsRowState extends State<_V2AllArtistsRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2.0),
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onToggle,
          child: Container(
            height: kV2AllArtistsDialogRowHeight,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 10.0),
            decoration: BoxDecoration(
              color: _hovered ? tokens.stateHover : Colors.transparent,
              borderRadius: BorderRadius.circular(V2Radius.control),
            ),
            child: Row(
              children: [
                V2Checkbox(
                  value: widget.selected,
                  semanticLabel: widget.artist.name,
                  onChanged: (_) => widget.onToggle(),
                ),
                const SizedBox(width: V2Space.s3),
                Expanded(
                  child: BidiText(
                    widget.artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: V2Space.s2),
                Text(
                  context.formatCountLocalized(widget.artist.songCount),
                  style: tokens.typography.bodyS.copyWith(
                    color: tokens.textSecondary,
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
