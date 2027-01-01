import 'dart:async';

import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../features/side_panel/queue_panel_controller.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_artwork.dart';
import '../components/v2_button.dart';
import '../components/v2_dialog.dart';
import '../components/v2_track_row.dart';
import '../patterns/v2_empty_error.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Compact Queue tab body for [V2SidePanel] (`RightPanel.dc.html`,
/// `PanelStates.dc.html`, `stage6-04` §4a).
///
/// Renders:
/// - Compact empty state when no tracks are queued.
/// - Optional collapsible earlier/history list when prior entries exist.
/// - Highlighted `NOW PLAYING` row (`height 56`, `accentSubtle` fill,
///   `V2PlayingIndicator`).
/// - `NEXT UP · N` header with a `Clear` action guarded by `V2ConfirmDialog`
///   (`V2ConfirmVariant.danger`).
/// - Reorderable upcoming rows (`height 52`, drag handle, 40×40 cover,
///   title/artist, trailing duration / remove button).
class V2QueuePanelTab extends StatefulWidget {
  /// Queue state & command controller.
  final QueuePanelController controller;

  /// Optional action callback shown on the empty state (e.g. Browse albums).
  final VoidCallback? onBrowseLibrary;

  /// Creates a [V2QueuePanelTab].
  const V2QueuePanelTab({
    super.key,
    required this.controller,
    this.onBrowseLibrary,
  });

  static const double _nowPlayingRowHeight = 56.0;
  static const double _queueRowHeight = 52.0;
  static const double _coverSize = 40.0;

  @override
  State<V2QueuePanelTab> createState() => _V2QueuePanelTabState();
}

class _V2QueuePanelTabState extends State<V2QueuePanelTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller.scrollToCurrentSignal.addListener(_onScrollToCurrent);
  }

  @override
  void didUpdateWidget(covariant V2QueuePanelTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.scrollToCurrentSignal
          .removeListener(_onScrollToCurrent);
      widget.controller.scrollToCurrentSignal.addListener(_onScrollToCurrent);
    }
  }

  @override
  void dispose() {
    widget.controller.scrollToCurrentSignal.removeListener(_onScrollToCurrent);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScrollToCurrent() {
    if (!mounted || !_scrollController.hasClients) return;
    _scrollController.jumpTo(0.0);
  }

  Future<void> _confirmClearUpcoming(BuildContext context) async {
    final confirmed = await showV2ConfirmDialog(
      context,
      variant: V2ConfirmVariant.danger,
      title: context.t('queue.clearUpcoming'),
      body: context.t('sidePanel.queueClearUpcomingConfirm'),
      confirmLabel: context.t('queue.clearUpcoming'),
    );
    if (confirmed == true) {
      await widget.controller.clearUpcoming();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (widget.controller.isEmpty) {
          return Center(
            key: const Key('v2_queue_panel_empty'),
            child: V2EmptyState.compact(
              icon: Icons.music_note_rounded,
              title: context.t('queue.emptyTitle'),
              description: context.t('queue.emptyHint'),
              actionLabel: widget.onBrowseLibrary != null
                  ? context.t('nav.albums')
                  : null,
              onAction: widget.onBrowseLibrary,
            ),
          );
        }

        final current = widget.controller.currentEntry;
        final earlier = widget.controller.earlierEntries;
        final upcoming = widget.controller.upcomingEntries;
        final baseUpcomingQueueIndex =
            widget.controller.currentIndex < 0
                ? 0
                : widget.controller.currentIndex + 1;

        return CustomScrollView(
          key: const Key('v2_queue_panel_list'),
          controller: _scrollController,
          slivers: [
            if (earlier.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: V2Space.s2,
                    end: V2Space.s2,
                    bottom: V2Space.s2,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: V2Button(
                      key: const Key('v2_queue_earlier_toggle'),
                      label: context.t(
                        'queue.earlierInQueue',
                        args: {
                          'count': context.formatCountLocalized(earlier.length),
                        },
                      ),
                      icon: widget.controller.showEarlier
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      variant: V2ButtonVariant.ghost,
                      size: V2ButtonSize.sm,
                      onPressed: widget.controller.toggleEarlier,
                    ),
                  ),
                ),
              ),
            if (earlier.isNotEmpty && widget.controller.showEarlier)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final entry = earlier[index];
                    return _V2CompactQueueRow(
                      key: ValueKey('v2_queue_earlier_${entry.id}'),
                      entry: entry,
                      index: index,
                      draggable: false,
                      onTap: () => unawaited(
                        widget.controller.jumpToIndex(index),
                      ),
                      onRemove: () => unawaited(
                        widget.controller.removeEntry(entry.id),
                      ),
                    );
                  },
                  childCount: earlier.length,
                ),
              ),
            if (current != null) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    V2Space.s2,
                    V2Space.s2,
                    V2Space.s2,
                    6.0,
                  ),
                  child: Text(
                    context.t('queue.groupNowPlaying').toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.overline.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _V2NowPlayingQueueRow(
                  key: const Key('v2_queue_now_playing_row'),
                  entry: current,
                  isPlaying: widget.controller.isPlaying,
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  V2Space.s2,
                  V2Space.s4,
                  V2Space.s2,
                  6.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${context.t('queue.upNext').toUpperCase()} · '
                        '${context.formatCountLocalized(upcoming.length)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.typography.overline.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                    ),
                    if (upcoming.isNotEmpty)
                      V2Button(
                        key: const Key('v2_queue_clear_button'),
                        label: context.t('queue.clearUpcoming'),
                        variant: V2ButtonVariant.ghost,
                        size: V2ButtonSize.sm,
                        onPressed: () =>
                            unawaited(_confirmClearUpcoming(context)),
                      ),
                  ],
                ),
              ),
            ),
            if (upcoming.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: V2Space.s2,
                    vertical: V2Space.s4,
                  ),
                  child: Text(
                    context.t('queue.noUpcoming'),
                    style: tokens.typography.body.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              )
            else
              SliverReorderableList(
                itemCount: upcoming.length,
                onReorderItem: (oldIndex, newIndex) {
                  unawaited(
                    widget.controller.reorderUpcoming(
                      oldIndex,
                      newIndex,
                      alreadyAdjusted: true,
                    ),
                  );
                },
                itemBuilder: (context, index) {
                  final entry = upcoming[index];
                  final queueIndex = baseUpcomingQueueIndex + index;
                  return _V2CompactQueueRow(
                    key: ValueKey('v2_queue_upcoming_${entry.id}'),
                    entry: entry,
                    index: index,
                    draggable: true,
                    onTap: () => unawaited(
                      widget.controller.jumpToIndex(queueIndex),
                    ),
                    onRemove: () => unawaited(
                      widget.controller.removeEntry(entry.id),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _V2NowPlayingQueueRow extends StatelessWidget {
  final QueueEntry entry;
  final bool isPlaying;

  const _V2NowPlayingQueueRow({
    super.key,
    required this.entry,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final extras = entry.source.extras;
    final title = (extras?['title']?.trim().isNotEmpty ?? false)
        ? extras!['title']!
        : context.t('library.unknownTitle');
    final artist = (extras?['artist']?.trim().isNotEmpty ?? false)
        ? extras!['artist']!
        : context.t('library.unknownArtist');

    return Container(
      height: V2QueuePanelTab._nowPlayingRowHeight,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s2),
      decoration: BoxDecoration(
        color: tokens.tintNowPlayingRow,
        borderRadius: BorderRadius.circular(V2Radius.control),
      ),
      child: Row(
        children: [
          V2Artwork(
            coverKey: extras?['coverKey'],
            name: title,
            size: V2QueuePanelTab._coverSize,
            radiusPreset: V2ArtworkRadius.row,
          ),
          const SizedBox(width: V2Space.s3),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BidiText(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.accentText,
                  ),
                ),
                BidiText(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.bodyS.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: V2Space.s2),
          V2PlayingIndicator(
            isPlaying: isPlaying,
            semanticLabel: context.t('queue.groupNowPlaying'),
          ),
        ],
      ),
    );
  }
}

class _V2CompactQueueRow extends StatefulWidget {
  final QueueEntry entry;
  final int index;
  final bool draggable;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _V2CompactQueueRow({
    super.key,
    required this.entry,
    required this.index,
    required this.draggable,
    required this.onTap,
    required this.onRemove,
  });

  @override
  State<_V2CompactQueueRow> createState() => _V2CompactQueueRowState();
}

class _V2CompactQueueRowState extends State<_V2CompactQueueRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final extras = widget.entry.source.extras;
    final title = (extras?['title']?.trim().isNotEmpty ?? false)
        ? extras!['title']!
        : context.t('library.unknownTitle');
    final artist = (extras?['artist']?.trim().isNotEmpty ?? false)
        ? extras!['artist']!
        : context.t('library.unknownArtist');

    return Material(
      type: MaterialType.transparency,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            height: V2QueuePanelTab._queueRowHeight,
            padding:
                const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s2),
            decoration: BoxDecoration(
              color: _hovered ? tokens.stateHover : null,
              borderRadius: BorderRadius.circular(V2Radius.control),
            ),
            child: Row(
              children: [
                if (widget.draggable)
                  ReorderableDragStartListener(
                    index: widget.index,
                    child: SizedBox(
                      width: 20.0,
                      height: 32.0,
                      child: Center(
                        child: Icon(
                          Icons.drag_indicator_rounded,
                          size: 16.0,
                          color: _hovered
                              ? tokens.textSecondary
                              : tokens.textTertiary.withValues(
                                  alpha: V2ComponentTokens.unavailableOpacity,
                                ),
                        ),
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 20.0),
                const SizedBox(width: 6.0),
                V2Artwork(
                  coverKey: extras?['coverKey'],
                  name: title,
                  size: V2QueuePanelTab._coverSize,
                  radiusPreset: V2ArtworkRadius.row,
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BidiText(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.typography.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      BidiText(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.typography.bodyS.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: V2Space.s2),
                V2Button.icon(
                  key: ValueKey('v2_queue_remove_${widget.entry.id}'),
                  icon: Icons.close_rounded,
                  semanticLabel: context.t('queue.remove'),
                  tooltip: context.t('queue.remove'),
                  variant: V2ButtonVariant.ghost,
                  size: V2ButtonSize.sm,
                  onPressed: widget.onRemove,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
