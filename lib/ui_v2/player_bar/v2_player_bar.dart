import 'dart:math' as math;

import 'package:flutter/material.dart' hide RepeatMode;

import '../../audio/playback_queue.dart';
import '../../features/player_bar/player_bar_controller.dart';
import '../../features/player_bar/player_bar_state.dart';
import '../../features/shell/shell_controller.dart';
import '../../features/shell/shell_destination.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_artwork.dart';
import '../components/v2_badges.dart';
import '../components/v2_button.dart';
import '../components/v2_seek_bar.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_player_quality_chip.dart';
import 'v2_volume_popup.dart';

/// Non-token player bar measurements from `PlayerBar.dc.html`, `Volume.dc.html`,
/// `RTL.dc.html`, and `stage6-02`.
const double kV2PlayerBarCenterMaxWidth = 520.0;
const double kV2PlayerBarCenterMinWidth = 300.0;
const double kV2PlayerBarSideReserveWidth = 460.0;
const double kV2PlayerBarArtworkSize = 52.0;
const double kV2PlayerBarPlayButtonSize = 44.0;
const double kV2PlayerBarStopAfterMinWidth = 1120.0;
const double kV2PlayerBarTimingBadgeMinWidth = 1180.0;
const double kV2PlayerBarMiniPlayerMinWidth = 1080.0;
const double kV2PlayerBarQualityChipMinWidth = 1040.0;
const double kV2PlayerBarPopupBottomOffset =
    V2Layout.gutter + V2Layout.playerBarHeight + V2Space.s3;

/// Floating `84 px` glass player bar for UI v2 (`PlayerBar.dc.html`,
/// `Volume.dc.html`, `RTL.dc.html`).
///
/// * Uses a single `V2Surface(kind: V2SurfaceKind.glass)` container (at most
///   one `BackdropFilter` for the bar, respecting `GlassScope` and the blur
///   budget).
/// * Mirrors track info and end clusters in RTL while keeping transport and
///   [V2SeekBar] strictly LTR.
/// * All interactive buttons use [V2Button.icon] (mixing in
///   `ShortcutSensitiveControl`) so global Space/Arrow shortcuts stay intact.
class V2PlayerBar extends StatelessWidget {
  /// View-model composing playback, collections, lyrics, and volume state.
  final PlayerBarController controller;

  /// Optional shell controller for docked side-panel toggles (Queue / Lyrics / EQ).
  final ShellController? shellController;

  /// Whether to render the Equalizer button in the end cluster (matches legacy
  /// `BottomBarEndControls` when `true`).
  final bool showEqualizerButton;

  /// Optional callback invoked when the user activates the quality chip
  /// (opens the Track info popover). Defaults to `null` (read-only chip).
  final VoidCallback? onQualityTap;

  /// Optional [FocusNode] attached to the quality chip so the Track info
  /// popover can restore keyboard focus to it when dismissed.
  final FocusNode? qualityChipFocusNode;

  /// Creates a [V2PlayerBar].
  const V2PlayerBar({
    super.key,
    required this.controller,
    this.shellController,
    this.showEqualizerButton = true,
    this.onQualityTap,
    this.qualityChipFocusNode,
  });

  void _openVolumePopup(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    showDialog<void>(
      context: context,
      barrierColor: tokens.ground.withValues(alpha: 0.0),
      builder: (dialogContext) {
        return Directionality(
          textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                end: V2Layout.gutter,
                bottom: kV2PlayerBarPopupBottomOffset,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: V2VolumePopup(controller: controller),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatLyricsOffset(BuildContext context, int offsetMs) {
    final seconds = offsetMs / 1000.0;
    final sign = seconds > 0 ? '+' : '';
    final formatted = '$sign${seconds.toStringAsFixed(1)}';
    final localized = localizeDigits(
      formatted,
      arabicIndic: context.usesArabicIndicDigits,
    );
    return context.t('lyrics.sync.secondsFormat', args: {'value': localized});
  }

  @override
  Widget build(BuildContext context) {
    final listenable = shellController != null
        ? Listenable.merge([controller, shellController!])
        : controller;

    return FocusTraversalGroup(
      child: V2Surface(
        key: const Key('v2_player_bar_surface'),
        kind: V2SurfaceKind.glass,
        elevation: V2SurfaceElevation.e3,
        height: V2Layout.playerBarHeight,
        borderRadius: V2Layout.sidebarCollapsedPanelRadius,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s5),
        child: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final state = controller.state;

            return LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final centerWidth = math.min(
                  kV2PlayerBarCenterMaxWidth,
                  math.max(
                    kV2PlayerBarCenterMinWidth,
                    width - kV2PlayerBarSideReserveWidth,
                  ),
                );
                final showStopAfter = state.isStopAfterArmed &&
                    width >= kV2PlayerBarStopAfterMinWidth;
                final showTimingBadge = state.showLyricsTimingBadge &&
                    width >= kV2PlayerBarTimingBadgeMinWidth;
                final showMiniPlayer =
                    width >= kV2PlayerBarMiniPlayerMinWidth;
                final showQualityChip = state.showQualityChip &&
                    width >= kV2PlayerBarQualityChipMinWidth;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Start zone: Cover + Title/Artist + Quality chip + Favourite + Stop-after
                    Expanded(
                      child: _V2PlayerBarTrackZone(
                        state: state,
                        showStopAfterBadge: showStopAfter,
                        showQualityChip: showQualityChip,
                        onOpenNowPlaying: controller.onOpenNowPlaying,
                        onToggleFavorite: controller.toggleFavorite,
                        onQualityTap: onQualityTap,
                        qualityChipFocusNode: qualityChipFocusNode,
                      ),
                    ),
                    const SizedBox(width: V2Space.s6),

                    // Center zone: Transport + Seek bar (strictly LTR even in AR)
                    SizedBox(
                      key: const Key('v2_player_bar_center'),
                      width: centerWidth,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: _V2PlayerBarCenterZone(
                          controller: controller,
                          state: state,
                        ),
                      ),
                    ),
                    const SizedBox(width: V2Space.s6),

                    // End zone: Badges + Panel toggles + Volume + Mini + Full screen
                    Expanded(
                      child: _V2PlayerBarEndZone(
                        state: state,
                        shellController: shellController,
                        showEqualizerButton: showEqualizerButton,
                        showMiniPlayer: showMiniPlayer,
                        timingBadgeLabel: showTimingBadge
                            ? _formatLyricsOffset(context, state.lyricsOffsetMs)
                            : null,
                        onOpenVolume: () => _openVolumePopup(context),
                        onEnterMiniPlayer: controller.onEnterMiniPlayer,
                        onOpenFullScreen: controller.onOpenFullScreen,
                        onOpenAudioPanels: controller.onOpenAudioPanels,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _V2PlayerBarTrackZone extends StatelessWidget {
  final PlayerBarState state;
  final bool showStopAfterBadge;
  final bool showQualityChip;
  final VoidCallback? onOpenNowPlaying;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onQualityTap;
  final FocusNode? qualityChipFocusNode;

  const _V2PlayerBarTrackZone({
    required this.state,
    required this.showStopAfterBadge,
    required this.showQualityChip,
    required this.onOpenNowPlaying,
    required this.onToggleFavorite,
    this.onQualityTap,
    this.qualityChipFocusNode,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    final titleText = state.hasTrack
        ? (state.title ?? context.t('library.unknownTitle'))
        : context.t('player.noTrack');
    final String subtitleText;
    final Color subtitleColor;
    if (state.isMissingFile) {
      subtitleText = context.t('playerBar.missingFile');
      subtitleColor = tokens.warning;
    } else if (state.hasError) {
      subtitleText = context.t('playerBar.playbackError');
      subtitleColor = tokens.danger;
    } else if (state.hasTrack) {
      subtitleText = state.artist ?? '—';
      subtitleColor = tokens.textSecondary;
    } else {
      subtitleText = '—';
      subtitleColor = tokens.textTertiary;
    }

    final favTooltip = !state.hasTrack
        ? context.t('track.favorite')
        : state.isTransient
            ? context.t('track.notInLibrary')
            : (state.isFavorite
                ? context.t('track.unfavorite')
                : context.t('track.favorite'));

    return Row(
      key: const Key('v2_player_bar_track_zone'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Semantics(
            button: onOpenNowPlaying != null && state.hasTrack,
            label: context.t('player.openNowPlaying'),
            child: GestureDetector(
              key: const Key('v2_player_bar_track_info'),
              behavior: HitTestBehavior.opaque,
              onTap: state.hasTrack ? onOpenNowPlaying : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  V2Artwork(
                    coverKey: state.coverKey,
                    name: titleText,
                    size: kV2PlayerBarArtworkSize,
                    radiusPreset: V2ArtworkRadius.bar,
                  ),
                  const SizedBox(width: V2Space.s3),
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BidiText(
                          titleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.typography.titleS.copyWith(
                            color: state.hasTrack && !state.isMissingFile
                                ? tokens.textPrimary
                                : tokens.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(
                              child: BidiText(
                                subtitleText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.typography.bodyS.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: subtitleColor,
                                ),
                              ),
                            ),
                            if (showQualityChip &&
                                state.streamInfo != null) ...[
                              const SizedBox(width: V2Space.s2),
                              Flexible(
                                flex: 0,
                                child: V2PlayerQualityChip(
                                  key: const Key('v2_player_quality_chip'),
                                  streamInfo: state.streamInfo!,
                                  tier: state.qualityTier,
                                  focusNode: qualityChipFocusNode,
                                  onTap: onQualityTap,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: V2Space.s2),
        V2Button.icon(
          key: const Key('v2_player_favorite_button'),
          icon: state.isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          semanticLabel: favTooltip,
          tooltip: favTooltip,
          variant: state.isFavorite
              ? V2ButtonVariant.secondary
              : V2ButtonVariant.ghost,
          size: V2ButtonSize.md,
          onPressed: state.canFavorite ? onToggleFavorite : null,
        ),
        if (showStopAfterBadge) ...[
          const SizedBox(width: V2Space.s2),
          V2Badge.stopAfter(
            key: const Key('v2_player_stop_after_badge'),
            label: context.t('playerBar.stopAfterBadge'),
            semanticLabel: context.t('player.stopAfterTooltip'),
          ),
        ],
      ],
    );
  }
}

class _V2PlayerBarCenterZone extends StatelessWidget {
  final PlayerBarController controller;
  final PlayerBarState state;

  const _V2PlayerBarCenterZone({
    required this.controller,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final repeatTooltip = switch (state.repeatMode) {
      RepeatMode.off => context.t('player.repeatOff'),
      RepeatMode.all => context.t('player.repeatAll'),
      RepeatMode.one => context.t('player.repeatOne'),
    };
    final repeatIcon = state.repeatMode == RepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final playTooltip = state.isPlaying
        ? context.t('common.pause')
        : context.t('common.play');

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: kV2PlayerBarPlayButtonSize,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              V2Button.icon(
                key: const Key('v2_player_shuffle_button'),
                icon: Icons.shuffle_rounded,
                semanticLabel: context.t('player.shuffle'),
                tooltip: context.t('player.shuffle'),
                variant: state.isShuffled
                    ? V2ButtonVariant.secondary
                    : V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: controller.toggleShuffle,
              ),
              const SizedBox(width: V2Space.s2),
              V2Button.icon(
                key: const Key('v2_player_prev_button'),
                icon: Icons.skip_previous_rounded,
                semanticLabel: context.t('common.previous'),
                tooltip: context.t('common.previous'),
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: state.hasTrack ? controller.skipPrevious : null,
              ),
              const SizedBox(width: V2Space.s2),
              SizedBox(
                width: kV2PlayerBarPlayButtonSize,
                height: kV2PlayerBarPlayButtonSize,
                child: V2Button.icon(
                  key: const Key('v2_player_play_pause_button'),
                  icon: state.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  semanticLabel: playTooltip,
                  tooltip: playTooltip,
                  variant: V2ButtonVariant.primary,
                  size: V2ButtonSize.lg,
                  circular: true,
                  onPressed: state.canControlPlayback
                      ? controller.togglePlayPause
                      : null,
                ),
              ),
              const SizedBox(width: V2Space.s2),
              V2Button.icon(
                key: const Key('v2_player_next_button'),
                icon: Icons.skip_next_rounded,
                semanticLabel: context.t('common.next'),
                tooltip: context.t('common.next'),
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: state.hasTrack ? controller.skipNext : null,
              ),
              const SizedBox(width: V2Space.s2),
              V2Button.icon(
                key: const Key('v2_player_repeat_button'),
                icon: repeatIcon,
                semanticLabel: repeatTooltip,
                tooltip: repeatTooltip,
                variant: state.repeatMode != RepeatMode.off
                    ? V2ButtonVariant.secondary
                    : V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: controller.cycleRepeatMode,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2.0),
        ValueListenableBuilder<Duration>(
          valueListenable: controller.positionListenable,
          builder: (context, position, _) {
            final totalMs = state.duration.inMilliseconds;
            final progress = (totalMs > 0)
                ? (position.inMilliseconds / totalMs).clamp(0.0, 1.0)
                : 0.0;

            return V2SeekBar(
              key: const Key('v2_player_seek_bar'),
              progress: progress,
              showTimeLabels: true,
              position: state.hasTrack ? position : Duration.zero,
              duration: state.hasTrack ? state.duration : Duration.zero,
              semanticLabel: context.t('fullScreen.seekBarLabel'),
              onSeekEnd: state.canControlPlayback
                  ? controller.seekToFraction
                  : null,
            );
          },
        ),
      ],
    );
  }
}

class _V2PlayerBarEndZone extends StatelessWidget {
  final PlayerBarState state;
  final ShellController? shellController;
  final bool showEqualizerButton;
  final bool showMiniPlayer;
  final String? timingBadgeLabel;
  final VoidCallback onOpenVolume;
  final VoidCallback? onEnterMiniPlayer;
  final VoidCallback? onOpenFullScreen;
  final VoidCallback? onOpenAudioPanels;

  const _V2PlayerBarEndZone({
    required this.state,
    required this.shellController,
    required this.showEqualizerButton,
    required this.showMiniPlayer,
    required this.timingBadgeLabel,
    required this.onOpenVolume,
    required this.onEnterMiniPlayer,
    required this.onOpenFullScreen,
    required this.onOpenAudioPanels,
  });

  @override
  Widget build(BuildContext context) {
    final panel = shellController;
    final isLyricsOpen = panel != null &&
        panel.sidePanelOpen &&
        panel.sidePanelTab == ShellSidePanelTab.lyrics;
    final isQueueOpen = panel != null &&
        panel.sidePanelOpen &&
        panel.sidePanelTab == ShellSidePanelTab.queue;
    final isEqOpen = panel != null &&
        panel.sidePanelOpen &&
        panel.sidePanelTab == ShellSidePanelTab.eq;

    final lyricsLabel = panel != null
        ? (isLyricsOpen
            ? context.t('sidePanel.closeLyrics')
            : context.t('sidePanel.openLyrics'))
        : context.t('common.lyrics');
    final queueLabel = panel != null
        ? (isQueueOpen
            ? context.t('sidePanel.closeQueue')
            : context.t('sidePanel.openQueue'))
        : context.t('common.queue');
    final eqLabel = panel != null
        ? (isEqOpen
            ? context.t('playerBar.closeEq')
            : context.t('playerBar.openEq'))
        : context.t('common.equalizer');

    return Row(
      key: const Key('v2_player_bar_end_zone'),
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (timingBadgeLabel != null) ...[
          V2Badge.neutral(
            key: const Key('v2_player_lyrics_timing_badge'),
            label: timingBadgeLabel!,
            forceLtr: true,
          ),
          const SizedBox(width: V2Space.s2),
        ],
        V2Button.icon(
          key: const Key('v2_player_lyrics_button'),
          icon: Icons.lyrics_outlined,
          semanticLabel: lyricsLabel,
          tooltip: lyricsLabel,
          variant: isLyricsOpen
              ? V2ButtonVariant.secondary
              : V2ButtonVariant.ghost,
          size: V2ButtonSize.md,
          onPressed: panel != null
              ? () => panel.toggleSidePanelTab(ShellSidePanelTab.lyrics)
              : null,
        ),
        const SizedBox(width: V2Space.s1),
        V2Button.icon(
          key: const Key('v2_player_queue_button'),
          icon: Icons.queue_music_rounded,
          semanticLabel: queueLabel,
          tooltip: queueLabel,
          variant: isQueueOpen
              ? V2ButtonVariant.secondary
              : V2ButtonVariant.ghost,
          size: V2ButtonSize.md,
          onPressed: panel != null
              ? () => panel.toggleSidePanelTab(ShellSidePanelTab.queue)
              : null,
        ),
        if (showEqualizerButton) ...[
          const SizedBox(width: V2Space.s1),
          V2Button.icon(
            key: const Key('v2_player_eq_button'),
            icon: Icons.equalizer_rounded,
            semanticLabel: eqLabel,
            tooltip: eqLabel,
            variant: isEqOpen
                ? V2ButtonVariant.secondary
                : V2ButtonVariant.ghost,
            size: V2ButtonSize.md,
            onPressed: panel != null
                ? () => panel.toggleSidePanelTab(ShellSidePanelTab.eq)
                : onOpenAudioPanels,
          ),
        ],
        const SizedBox(width: V2Space.s1),
        V2Button.icon(
          key: const Key('v2_player_volume_button'),
          icon: V2VolumePopup.iconForVolume(state.volume),
          semanticLabel: context.t('common.volume'),
          tooltip: context.t('common.volume'),
          variant: V2ButtonVariant.ghost,
          size: V2ButtonSize.md,
          onPressed: onOpenVolume,
        ),
        if (showMiniPlayer) ...[
          const SizedBox(width: V2Space.s1),
          V2Button.icon(
            key: const Key('v2_player_mini_player_button'),
            icon: Icons.picture_in_picture_alt_rounded,
            semanticLabel: context.t('player.miniPlayer'),
            tooltip: context.t('player.miniPlayer'),
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.md,
            onPressed: onEnterMiniPlayer,
          ),
        ],
        const SizedBox(width: V2Space.s1),
        V2Button.icon(
          key: const Key('v2_player_fullscreen_button'),
          icon: Icons.fullscreen_rounded,
          semanticLabel: context.t('common.fullScreen'),
          tooltip: context.t('common.fullScreen'),
          variant: V2ButtonVariant.ghost,
          size: V2ButtonSize.md,
          onPressed: onOpenFullScreen,
        ),
      ],
    );
  }
}
