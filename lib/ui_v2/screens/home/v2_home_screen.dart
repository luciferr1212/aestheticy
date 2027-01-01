import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/home/home_presentation_controller.dart';
import '../../../features/home/home_presentation_state.dart';
import '../../../features/shell/shell_destination.dart';
import '../../../library/album_identity.dart';
import '../../../library/models.dart';
import '../../../features/smart_playlists/smart_playlist_models.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_scrollbar.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';
import 'v2_home_hero_card.dart';
import 'v2_home_section_row.dart';

/// Gap between Continue listening hero card and the first row (`Home.dc.html`: `28px`).
const double kV2HomeHeroToFirstRowGap = 28.0;

/// Eyebrow date font size (`Home.dc.html`: `12px`, `w700`, tracking `.12em`).
const double kV2HomeEyebrowDateFontSize = 12.0;

/// Height of the bottom vertical-scroll fade matching `Home.dc.html` (`56px`).
const double kV2HomeBottomFadeHeight = 56.0;

/// Solid portion of the bottom fade (`Home.dc.html`: `24px` solid ground, `32px` fade).
const double kV2HomeBottomFadeSolidStop = 24.0 / kV2HomeBottomFadeHeight;

/// UI v2 Home screen (`Home.dc.html`, `HomeScroll.dc.html`, `stage6-02`).
///
/// Renders purely from [V2ThemeTokens] with zero per-theme branches and zero
/// blur layers. Delegates all data loading and playback
/// actions to [HomePresentationController] and navigation to callbacks.
class V2HomeScreen extends StatefulWidget {
  /// Presentation controller exposing greeting, Continue listening, and rows.
  final HomePresentationController controller;

  /// Navigation callback for section `"See all"` and empty-state buttons.
  final ValueChanged<ShellDestination>? onNavigate;

  /// Optional callback when an album card is opened.
  final void Function(String albumId, AlbumSummary album)? onOpenAlbum;

  /// Optional callback when a playlist card is opened.
  final void Function(int playlistId, PlaylistSummary playlist)? onOpenPlaylist;

  /// Optional callback when a smart playlist card is opened.
  final void Function(String smartPlaylistId, SmartPlaylist smartPlaylist)?
      onOpenSmartPlaylist;

  /// Optional callback when an artist card is opened.
  final void Function(String artistKey, ArtistSummary artist)? onOpenArtist;

  /// Optional callback when tapping the active Now Playing hero card.
  final VoidCallback? onOpenNowPlaying;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Creates a [V2HomeScreen].
  const V2HomeScreen({
    super.key,
    required this.controller,
    this.onNavigate,
    this.onOpenAlbum,
    this.onOpenPlaylist,
    this.onOpenSmartPlaylist,
    this.onOpenArtist,
    this.onOpenNowPlaying,
    this.coversDirectory,
  });

  @override
  State<V2HomeScreen> createState() => _V2HomeScreenState();
}

class _V2HomeScreenState extends State<V2HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleItemTap(HomeSectionItem item) {
    if (item.unavailable) return;
    switch (item.kind) {
      case HomeCardKind.album:
        final album = item.album;
        if (album == null) return;
        if (widget.onOpenAlbum != null) {
          widget.onOpenAlbum!(AlbumIdentity.forSummary(album), album);
        } else {
          unawaited(widget.controller.playAlbum(album));
        }
      case HomeCardKind.track:
        final track = item.track;
        if (track != null) {
          unawaited(widget.controller.playTrack(track));
        }
      case HomeCardKind.playlist:
        final playlist = item.playlist;
        if (playlist == null) return;
        if (widget.onOpenPlaylist != null) {
          widget.onOpenPlaylist!(playlist.id, playlist);
        } else {
          unawaited(widget.controller.playPlaylist(playlist));
        }
      case HomeCardKind.smartPlaylist:
        final smart = item.smartPlaylist;
        if (smart == null) return;
        if (widget.onOpenSmartPlaylist != null) {
          widget.onOpenSmartPlaylist!(smart.id, smart);
        } else {
          unawaited(widget.controller.playSmartPlaylist(smart));
        }
      case HomeCardKind.artist:
        final artist = item.artist;
        if (artist == null) return;
        if (widget.onOpenArtist != null) {
          widget.onOpenArtist!(artist.key, artist);
        } else {
          unawaited(widget.controller.playArtist(artist));
        }
    }
  }

  String _formatEyebrowDate(BuildContext context, DateTime date) {
    final weekdayKey = switch (date.weekday) {
      1 => 'home.weekday.1',
      2 => 'home.weekday.2',
      3 => 'home.weekday.3',
      4 => 'home.weekday.4',
      5 => 'home.weekday.5',
      6 => 'home.weekday.6',
      _ => 'home.weekday.7',
    };
    final monthKey = switch (date.month) {
      1 => 'home.month.1',
      2 => 'home.month.2',
      3 => 'home.month.3',
      4 => 'home.month.4',
      5 => 'home.month.5',
      6 => 'home.month.6',
      7 => 'home.month.7',
      8 => 'home.month.8',
      9 => 'home.month.9',
      10 => 'home.month.10',
      11 => 'home.month.11',
      _ => 'home.month.12',
    };
    return context.t(
      'home.eyebrowDate',
      args: {
        'weekday': context.t(weekdayKey),
        'day': context.formatCountLocalized(date.day),
        'month': context.t(monthKey),
      },
    );
  }

  String _sectionTitle(BuildContext context, HomeSectionId id) {
    return switch (id) {
      HomeSectionId.continueListening => context.t('home.continueListening'),
      HomeSectionId.jumpBackIn => context.t('home.jumpBackIn'),
      HomeSectionId.recentlyAdded => context.t('home.row.recentlyAdded'),
      HomeSectionId.rediscover => context.t('home.rediscover'),
      HomeSectionId.smartPlaylists => context.t('smartPlaylists.sectionTitle'),
    };
  }

  String? _sectionCaption(BuildContext context, HomeSectionId id) {
    if (id == HomeSectionId.rediscover) {
      return context.t('home.row.forgottenFavoritesWhy');
    }
    return null;
  }

  ShellDestination? _seeAllDestination(HomeSectionId id) {
    return switch (id) {
      HomeSectionId.recentlyAdded => ShellDestination.albums,
      HomeSectionId.smartPlaylists => ShellDestination.playlists,
      HomeSectionId.jumpBackIn ||
      HomeSectionId.rediscover ||
      HomeSectionId.continueListening =>
        null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final visibleRows = state.visibleSections;
        final renderedRows = [
          for (final section in visibleRows)
            if (section.status != HomeSectionStatus.empty) section,
        ];

        return Stack(
          key: const Key('v2_home_screen'),
          children: [
            V2Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                key: const Key('v2_home_scroll_view'),
                controller: _scrollController,
                padding: const EdgeInsetsDirectional.only(
                  bottom: kV2HomeBottomFadeHeight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildGreetingHeader(context, tokens, state.greeting),
                    if (state.continueListeningVisible) ...[
                      const SizedBox(height: V2Space.s5),
                      V2HomeHeroCard(
                        state: state.continueState,
                        coversDirectory: widget.coversDirectory,
                        onResume: () =>
                            unawaited(widget.controller.resumeSavedSession()),
                        onTogglePlayPause: () =>
                            unawaited(widget.controller.togglePlayPause()),
                        onOpenNowPlaying: widget.onOpenNowPlaying ??
                            (widget.onNavigate != null
                                ? () => widget.onNavigate!(
                                      ShellDestination.nowPlaying,
                                    )
                                : null),
                        onShuffleLibrary: () =>
                            unawaited(widget.controller.shuffleLibrary()),
                        onBrowseAlbums: widget.onNavigate != null
                            ? () => widget.onNavigate!(ShellDestination.albums)
                            : null,
                        onUpNextTap: (item) =>
                            unawaited(widget.controller.playUpNextItem(item)),
                      ),
                    ],
                    if (state.errorMessageKey != null) ...[
                      const SizedBox(height: V2Space.s8),
                      V2ErrorState(
                        key: const Key('v2_home_full_error'),
                        title: context.t('home.loadErrorTitle'),
                        message: context.t(state.errorMessageKey!),
                        onRetry: () => unawaited(widget.controller.refresh()),
                      ),
                    ] else if (renderedRows.isNotEmpty) ...[
                      for (var i = 0; i < renderedRows.length; i++) ...[
                        SizedBox(
                          height: i == 0 && state.continueListeningVisible
                              ? kV2HomeHeroToFirstRowGap
                              : V2Space.s8,
                        ),
                        _buildSectionRow(context, state, renderedRows[i]),
                      ],
                    ] else if (state.isLibraryEmpty ||
                        state.hasAllVisibleRowsEmpty) ...[
                      const SizedBox(height: V2Space.s8),
                      V2EmptyState(
                        key: const Key('v2_home_empty_state'),
                        icon: Icons.library_music_outlined,
                        title: context.t('home.emptyHistoryTitle'),
                        description: context.t('home.emptyHistorySubtitle'),
                        actionLabel: widget.onNavigate != null
                            ? context.t('home.browseAlbums')
                            : null,
                        onAction: widget.onNavigate != null
                            ? () => widget.onNavigate!(ShellDestination.albums)
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Bottom fade above scrolling content (`Home.dc.html`: 56 px fade).
            PositionedDirectional(
              start: 0.0,
              end: 0.0,
              bottom: 0.0,
              height: kV2HomeBottomFadeHeight,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const Key('v2_home_bottom_fade'),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        tokens.ground,
                        tokens.ground,
                        tokens.ground.withValues(alpha: 0.0),
                      ],
                      stops: const [
                        0.0,
                        kV2HomeBottomFadeSolidStop,
                        1.0,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGreetingHeader(
    BuildContext context,
    V2ThemeTokens tokens,
    HomeGreetingData greeting,
  ) {
    final eyebrowRaw = _formatEyebrowDate(context, greeting.now);
    final eyebrow = tokens.typography.uppercaseOverline
        ? eyebrowRaw.toUpperCase()
        : eyebrowRaw;
    final greetingText = context.t(
      greeting.greetingKey,
      args: greeting.hasName ? {'name': greeting.userName} : null,
    );

    final eyebrowStyle = tokens.typography.overline.copyWith(
      fontSize: kV2HomeEyebrowDateFontSize,
      color: tokens.textTertiary,
    );

    return Column(
      key: const Key('v2_home_greeting_header'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          key: const Key('v2_home_eyebrow_date'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: eyebrowStyle,
        ),
        const SizedBox(height: V2Space.s2),
        BidiText(
          greetingText,
          key: const Key('v2_home_greeting_text'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.display.copyWith(
            color: tokens.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionRow(
    BuildContext context,
    HomePresentationState state,
    HomeSectionState section,
  ) {
    final seeAllDest = _seeAllDestination(section.id);
    return V2HomeSectionRow(
      section: section,
      title: _sectionTitle(context, section.id),
      caption: _sectionCaption(context, section.id),
      seeAllLabel: seeAllDest != null && widget.onNavigate != null
          ? context.t('home.seeAll')
          : null,
      onSeeAll: seeAllDest != null && widget.onNavigate != null
          ? () => widget.onNavigate!(seeAllDest)
          : null,
      now: state.greeting.now,
      coversDirectory: widget.coversDirectory,
      showTypeMark: section.id == HomeSectionId.jumpBackIn,
      onItemTap: _handleItemTap,
      onItemPlay: (item) => unawaited(widget.controller.playSectionItem(item)),
      onRetry: () => unawaited(widget.controller.refresh()),
    );
  }
}
