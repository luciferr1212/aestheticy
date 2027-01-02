import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/library/tracks/tracks_controller.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../patterns/v2_empty_error.dart';
import 'v2_library_header.dart';
import 'v2_track_context_menu.dart';
import 'v2_track_list_view.dart';

/// UI v2 Tracks screen (`Tracks.dc.html`, `Library.dc.html`,
/// `LibraryLight.dc.html`, `stage6-03` §4).
///
/// Purely presentational over [TracksController]: zero business logic, zero
/// blur layers, virtualised `ListView.builder` with fixed extent, sticky
/// column header (`#`, Cover, `TITLE`, `ARTIST`, `ALBUM`, `TIME`, reserved
/// actions — no `ADDED` column), selection bar, `V2Menu` sort + row context
/// menus, in-view filter field, and empty/loading/error patterns.
class V2TracksScreen extends StatelessWidget {
  /// Controller providing track list, sorting, selection, search, and commands.
  final TracksController controller;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Optional external [ScrollController].
  final ScrollController? scrollController;

  /// Optional external [FocusNode] for keyboard list navigation.
  final FocusNode? listFocusNode;

  /// Creates a [V2TracksScreen].
  const V2TracksScreen({
    super.key,
    required this.controller,
    this.coversDirectory,
    this.scrollController,
    this.listFocusNode,
  });

  String _buildMetaLine(BuildContext context) {
    final countText = context.formatCountLocalized(controller.trackCount);
    final label = context.t('tracks.count');
    final duration =
        formatV2LibraryTotalDuration(context, controller.totalDurationMs);
    if (duration.isEmpty) {
      return '$countText $label';
    }
    return '$countText $label · $duration';
  }

  void _openSelectionPlaylistMenu(
    BuildContext context,
    BuildContext anchorContext,
  ) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final pos = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height))
        : Offset.zero;
    unawaited(
      showV2AddToPlaylistMenu(
        context,
        controller: controller,
        targets: controller.selectedTracks,
        globalPosition: pos,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final hasTracks = controller.trackCount > 0;
        final selectedTracks = controller.selectedTracks;
        final hasPlayableSelection =
            selectedTracks.any((t) => !controller.isUnavailable(t));

        return Column(
          key: const Key('v2_tracks_screen'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            V2LibraryHeader(
              eyebrow: context.t('nav.library'),
              title: context.t('nav.tracks'),
              meta: _buildMetaLine(context),
              showActions: !controller.isLoading,
              playAllKey: const Key('v2_tracks_play_all_button'),
              shuffleKey: const Key('v2_tracks_shuffle_button'),
              onPlayAll:
                  hasTracks ? () => unawaited(controller.playAll()) : null,
              onShuffle:
                  hasTracks ? () => unawaited(controller.shuffleAll()) : null,
            ),
            if (controller.hasSelection)
              V2TrackSelectionBar(
                selectedCount: controller.selectedCount,
                hasPlayableSelection: hasPlayableSelection,
                hasCollections: controller.collections != null,
                onPlayNext: () =>
                    unawaited(controller.playNextTracks(selectedTracks)),
                onAddToQueue: () =>
                    unawaited(controller.addTracksToQueue(selectedTracks)),
                onAddToPlaylist: controller.collections != null
                    ? (anchor) => _openSelectionPlaylistMenu(context, anchor)
                    : null,
                onToggleFavorite: controller.collections != null
                    ? () => unawaited(controller.toggleFavoriteForSelection())
                    : null,
                onClearSelection: controller.clearSelection,
              )
            else if (!controller.isLoading)
              V2LibrarySortToolbar(
                leading: V2LibraryFilterField(
                  query: controller.searchQuery,
                  onChanged: (q) => unawaited(controller.setSearchQuery(q)),
                ),
                sortOptions: controller.sortOptions,
                currentSort: controller.sortField,
                sortReversed: controller.sortReversed,
                onSortFieldChanged: controller.setSortField,
                onToggleSortDirection: controller.toggleSortDirection,
                sortButtonKey: const Key('v2_tracks_sort_button'),
                directionButtonKey: const Key('v2_tracks_sort_direction_button'),
              ),
            Expanded(
              child: V2TrackListView(
                controller: controller,
                listViewKey: const Key('v2_tracks_list_view'),
                showInlineFavoriteHeart: false,
                coversDirectory: coversDirectory,
                scrollController: scrollController,
                listFocusNode: listFocusNode,
                emptyState: Center(
                  key: const Key('v2_tracks_empty_state'),
                  child: V2EmptyState(
                    icon: controller.isSearchActive
                        ? Icons.search_off_rounded
                        : Icons.music_note_rounded,
                    title: controller.isSearchActive
                        ? context.t(
                            'tracks.emptySearch',
                            args: {'query': controller.searchQuery},
                          )
                        : context.t('tracks.emptyLibrary'),
                    description: '',
                    actionLabel: controller.isSearchActive
                        ? context.t('common.clear')
                        : null,
                    onAction: controller.isSearchActive
                        ? () => unawaited(controller.clearSearch())
                        : null,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
