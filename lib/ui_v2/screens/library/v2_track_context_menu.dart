import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/library/tracks/tracks_models.dart';
import '../../../library/models.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_dialog.dart';
import '../../components/v2_menu.dart';
import '../../theme/v2_theme_extension.dart';

/// Opens the UI v2 floating glass context menu (`V2Menu`) for [track] at row
/// [index], driven strictly by [TracksController.contextActionsFor].
Future<void> showV2TrackContextMenu(
  BuildContext context, {
  required TrackActionsHost controller,
  required Track track,
  required int index,
  required Offset globalPosition,
  List<V2MenuEntry> extraEntries = const [],
}) async {
  final tokens = V2ThemeTokens.of(context);
  final actions = controller.contextActionsFor(track);
  final entries = <V2MenuEntry>[];

  for (final action in actions) {
    if (!action.visible) continue;
    switch (action.id) {
      case TrackContextActionId.play:
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: Icons.play_arrow_rounded,
            enabled: action.enabled,
            onSelected: () => unawaited(controller.playAt(index)),
          ),
        );
      case TrackContextActionId.playNext:
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: Icons.playlist_play_rounded,
            enabled: action.enabled,
            onSelected: () => unawaited(controller.playNextTracks([track])),
          ),
        );
      case TrackContextActionId.addToQueue:
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: Icons.queue_music_rounded,
            enabled: action.enabled,
            onSelected: () => unawaited(controller.addTracksToQueue([track])),
          ),
        );
      case TrackContextActionId.addToPlaylist:
        entries.add(const V2MenuSeparator());
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: Icons.playlist_add_rounded,
            enabled: action.enabled,
            trailing: Icon(
              Icons.chevron_right_rounded,
              size: 16.0,
              color: tokens.textTertiary,
            ),
            onSelected: () {
              // Schedule after current menu closes so the playlist picker
              // opens cleanly at the same anchor.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                unawaited(
                  showV2AddToPlaylistMenu(
                    context,
                    controller: controller,
                    targets: [track],
                    globalPosition: globalPosition,
                  ),
                );
              });
            },
          ),
        );
      case TrackContextActionId.toggleFavorite:
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: action.isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            enabled: action.enabled,
            onSelected: () => unawaited(controller.toggleFavorite(track)),
          ),
        );
      case TrackContextActionId.rate:
        entries.add(
          V2MenuItem(
            label: context.t(action.labelKey),
            icon: action.currentRating > 0
                ? Icons.star_rounded
                : Icons.star_border_rounded,
            enabled: action.enabled,
            trailing: Icon(
              Icons.chevron_right_rounded,
              size: 16.0,
              color: tokens.textTertiary,
            ),
            onSelected: () {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                unawaited(
                  showV2RateTrackMenu(
                    context,
                    controller: controller,
                    track: track,
                    globalPosition: globalPosition,
                  ),
                );
              });
            },
          ),
        );
    }
  }

  if (extraEntries.isNotEmpty) {
    if (entries.isNotEmpty) {
      entries.add(const V2MenuSeparator());
    }
    entries.addAll(extraEntries);
  }

  if (entries.isEmpty) return;
  await showV2Menu(
    context,
    globalPosition: globalPosition,
    entries: entries,
  );
}

/// Opens the playlist picker `V2Menu` for adding [targets] to an existing
/// playlist or creating a new playlist via [V2ConfirmDialog].
Future<void> showV2AddToPlaylistMenu(
  BuildContext context, {
  required TrackActionsHost controller,
  required List<Track> targets,
  required Offset globalPosition,
}) async {
  final playlists = controller.playlists;
  final entries = <V2MenuEntry>[
    for (final pl in playlists)
      V2MenuItem(
        label: pl.name,
        icon: Icons.queue_music_rounded,
        onSelected: () => unawaited(controller.addTracksToPlaylist(pl.id, targets)),
      ),
    if (playlists.isNotEmpty) const V2MenuSeparator(),
    V2MenuItem(
      label: context.t('playlist.newPlaylist'),
      icon: Icons.add_rounded,
      onSelected: () {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          unawaited(
            showV2CreatePlaylistDialog(
              context,
              controller: controller,
              targets: targets,
            ),
          );
        });
      },
    ),
  ];

  await showV2Menu(
    context,
    globalPosition: globalPosition,
    entries: entries,
  );
}

/// Opens the Rate submenu (`1..5 stars` + `Clear rating` when rated) matching
/// legacy `TrackActionsMenu`.
Future<void> showV2RateTrackMenu(
  BuildContext context, {
  required TrackActionsHost controller,
  required Track track,
  required Offset globalPosition,
}) async {
  final tokens = V2ThemeTokens.of(context);
  final currentRating = controller.ratingOf(track);
  final entries = <V2MenuEntry>[
    for (var s = 1; s <= 5; s++)
      V2MenuItem(
        label: context.t(
          'rating.stars',
          args: {'stars': context.localizeDigitsText('$s')},
        ),
        icon: currentRating >= s ? Icons.star_rounded : Icons.star_border_rounded,
        trailing: currentRating == s
            ? Icon(Icons.check_rounded, size: 14.0, color: tokens.accent)
            : null,
        onSelected: () => unawaited(controller.setRating(track, s)),
      ),
    if (currentRating > 0) ...[
      const V2MenuSeparator(),
      V2MenuItem(
        label: context.t('rating.clear'),
        icon: Icons.close_rounded,
        onSelected: () => unawaited(controller.setRating(track, 0)),
      ),
    ],
  ];

  await showV2Menu(
    context,
    globalPosition: globalPosition,
    entries: entries,
  );
}

/// Prompts for a new playlist name using [V2ConfirmDialog] (`withField`) with
/// the exact legacy validation rules (`validateNewPlaylistName`).
Future<void> showV2CreatePlaylistDialog(
  BuildContext context, {
  required TrackActionsHost controller,
  required List<Track> targets,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => V2ConfirmDialog(
      variant: V2ConfirmVariant.withField,
      title: dialogContext.t('playlist.createTitle'),
      body: '',
      confirmLabel: dialogContext.t('common.create'),
      fieldHintText: dialogContext.t('playlist.nameHint'),
      maxLength: kMaxPlaylistNameLength,
      validator: (raw) {
        final key = validateNewPlaylistName(raw, controller.playlists);
        return key != null ? dialogContext.t(key) : null;
      },
      onConfirmWithValue: (name) {
        unawaited(controller.createPlaylistAndAdd(name, targets));
        Navigator.of(dialogContext).pop();
      },
    ),
  );
}
