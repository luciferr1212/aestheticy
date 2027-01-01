import 'package:flutter/material.dart';

import '../../ui/glass/glass_quality.dart';
import '../../ui/glass/glass_scope.dart';
import '../components/v2_album_card.dart';
import '../components/v2_artist_card.dart';
import '../components/v2_button.dart';
import '../components/v2_chip_and_tabs.dart';
import '../components/v2_inputs.dart';
import '../components/v2_playlist_card.dart';
import '../components/v2_radio.dart';
import '../components/v2_scrollbar.dart';
import '../components/v2_section_header.dart';
import '../components/v2_seek_bar.dart';
import '../components/v2_surface.dart';
import '../components/v2_track_row.dart';
import '../theme/v2_theme_builder.dart';
import '../theme/v2_theme_extension.dart';
import '../theme/v2_theme_id.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_gallery_host.dart';

part 'v2_components_gallery_copy.dart';

/// Visual gallery showcasing every P3 UI v2 data-display and navigation
/// component across all states, EN/LTR and AR/RTL, and all 5 themes.
///
/// Gated by [V2GalleryHost] (enabled in release builds only from the
/// standalone `lib/main_v2_gallery.dart` entry point, or in debug/test runs)
/// and never referenced from the production application entry point.
class V2ComponentsGallery extends StatefulWidget {
  /// Initial theme displayed in the gallery.
  final V2ThemeId initialTheme;

  /// Initial language (`'en'` or `'ar'`).
  final String initialLanguage;

  /// Creates a [V2ComponentsGallery].
  const V2ComponentsGallery({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.initialLanguage = 'en',
  });

  @override
  State<V2ComponentsGallery> createState() => _V2ComponentsGalleryState();
}

class _V2ComponentsGalleryState extends State<V2ComponentsGallery> {
  late V2ThemeId _themeId;
  late String _language;
  final ScrollController _scrollController = ScrollController();

  // Interactive demo state
  V2TrackColumn _sortColumn = V2TrackColumn.title;
  bool _sortAscending = true;
  int _editableRating = 4;
  bool _chipSelected = true;
  String _activeTab = 'tracks';
  String _segmentValue = 'grid';
  double _sliderValue = 0.62;
  double _seekProgress = 0.38;
  bool _switchValue = true;
  bool _checkboxValue = true;
  String _radioValue = 'lossless';
  String _dropdownValue = 'year';

  @override
  void initState() {
    super.initState();
    _themeId = widget.initialTheme;
    _language = widget.initialLanguage;
  }

  @override
  void didUpdateWidget(covariant V2ComponentsGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTheme != widget.initialTheme) {
      _themeId = widget.initialTheme;
    }
    if (oldWidget.initialLanguage != widget.initialLanguage) {
      _language = widget.initialLanguage;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!V2GalleryHost.isAllowed(context)) {
      return const SizedBox.shrink();
    }

    final isArabic = _language == 'ar';
    final copy = isArabic ? _GalleryCopy.ar : _GalleryCopy.en;
    final theme = buildV2Theme(
      themeId: _themeId,
      language: _language,
      hue: _themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
    );

    return Theme(
      data: theme,
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: Builder(
            builder: (context) {
              final tokens = V2ThemeTokens.of(context);
              return V2ScrollbarTheme(
                child: ColoredBox(
                  color: tokens.ground,
                  child: V2Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      padding: const EdgeInsetsDirectional.all(V2Space.s6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildControlsBar(tokens, copy),
                          const SizedBox(height: V2Space.s6),
                          _buildTrackSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildAlbumSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildPlaylistSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildArtistSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildChipsAndTabsSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildSliderAndSeekSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildFormControlsSection(copy),
                          const SizedBox(height: V2Space.s6),
                          _buildSectionHeaderAndDividerDemo(copy),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildControlsBar(V2ThemeTokens tokens, _GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Wrap(
        spacing: V2Space.s3,
        runSpacing: V2Space.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(copy.galleryTitle, style: tokens.typography.headline),
          V2SegmentedControl<V2ThemeId>(
            value: _themeId,
            semanticLabel: copy.themeSwitcherLabel,
            options: [
              V2SegmentedOption(
                value: V2ThemeId.defaultTheme,
                label: copy.themeDefault,
              ),
              V2SegmentedOption(
                value: V2ThemeId.dark,
                label: copy.themeDark,
              ),
              V2SegmentedOption(
                value: V2ThemeId.light,
                label: copy.themeLight,
              ),
              V2SegmentedOption(
                value: V2ThemeId.song,
                label: copy.themeSong,
              ),
              V2SegmentedOption(
                value: V2ThemeId.vivid,
                label: copy.themeVivid,
              ),
            ],
            onChanged: (next) => setState(() => _themeId = next),
          ),
          V2SegmentedControl<String>(
            value: _language,
            semanticLabel: copy.directionSwitcherLabel,
            options: [
              V2SegmentedOption(value: 'en', label: copy.langEn),
              V2SegmentedOption(value: 'ar', label: copy.langAr),
            ],
            onChanged: (next) => setState(() => _language = next),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionTracks,
            count: 5,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s3),
          V2TrackTableHeader(
            titleLabel: copy.colTitle,
            artistLabel: copy.colArtist,
            albumLabel: copy.colAlbum,
            addedLabel: copy.colAdded,
            qualityLabel: copy.colQuality,
            durationLabel: copy.colTime,
            showQuality: true,
            showRating: true,
            showActions: true,
            sortColumn: _sortColumn,
            sortAscending: _sortAscending,
            onSort: (col) => setState(() {
              if (_sortColumn == col) {
                _sortAscending = !_sortAscending;
              } else {
                _sortColumn = col;
                _sortAscending = true;
              }
            }),
          ),
          const SizedBox(height: V2Space.s1),
          V2TrackRow(
            index: 1,
            title: copy.trackOneTitle,
            artist: copy.artistOne,
            album: copy.albumOne,
            addedLabel: copy.addedTwoDays,
            qualityLabel: copy.qualityFlac,
            durationLabel: copy.durThreeFortyTwo,
            showQuality: true,
            showRating: true,
            rating: _editableRating,
            onRatingChanged: (r) => setState(() => _editableRating = r),
            stopAfterLabel: copy.stopAfterBadge,
            lyricsTimingLabel: copy.lyricsSyncedBadge,
            isNowPlaying: true,
            isPlaying: true,
            onTap: () {},
            actions: V2Button.icon(
              icon: Icons.more_horiz_rounded,
              semanticLabel: copy.moreAction,
              size: V2ButtonSize.sm,
              onPressed: () {},
            ),
          ),
          V2TrackRow(
            index: 2,
            title: copy.trackTwoTitle,
            artist: copy.artistOne,
            album: copy.albumTwo,
            addedLabel: copy.addedWeek,
            qualityLabel: copy.qualityFlac,
            durationLabel: copy.durFourOhFive,
            showQuality: true,
            showRating: true,
            rating: 3,
            isNowPlaying: true,
            isPlaying: false,
            onTap: () {},
          ),
          V2TrackRow(
            index: 3,
            title: copy.trackThreeTitle,
            artist: copy.artistTwo,
            album: copy.albumTwo,
            addedLabel: copy.addedWeek,
            durationLabel: copy.durFourOhFive,
            selected: true,
            onTap: () {},
          ),
          V2TrackRow(
            index: 4,
            title: copy.trackFourTitle,
            artist: copy.artistTwo,
            album: copy.albumOne,
            addedLabel: copy.addedWeek,
            durationLabel: copy.durThreeFortyTwo,
            onTap: () {},
          ),
          V2TrackRow(
            index: 5,
            title: copy.trackMissingTitle,
            artist: copy.artistOne,
            album: copy.albumOne,
            addedLabel: copy.addedWeek,
            durationLabel: copy.durThreeFortyTwo,
            isUnavailable: true,
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionAlbums,
            countText: copy.albumsCountText,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s4),
          Wrap(
            spacing: V2Space.s5,
            runSpacing: V2Space.s4,
            children: [
              SizedBox(
                width: 170,
                child: V2AlbumCard(
                  title: copy.albumOne,
                  subtitle: copy.albumSubtitleOne,
                  onTap: () {},
                  onPlayPressed: () {},
                  onMorePressed: () {},
                  playSemanticLabel: copy.playAction,
                  moreSemanticLabel: copy.moreAction,
                ),
              ),
              SizedBox(
                width: 170,
                child: V2AlbumCard(
                  title: copy.albumTwo,
                  subtitle: copy.albumSubtitleTwo,
                  selected: true,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
              SizedBox(
                width: 170,
                child: V2AlbumCard(
                  title: copy.trackMissingTitle,
                  subtitle: copy.albumSubtitleTwo,
                  unavailable: true,
                ),
              ),
              SizedBox(
                width: 300,
                child: V2AlbumCard(
                  title: copy.albumOne,
                  subtitle: copy.albumSubtitleOne,
                  variant: V2AlbumCardVariant.wide,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
            ],
          ),
          const SizedBox(height: V2Space.s4),
          V2AlbumListRow(
            title: copy.albumOne,
            artist: copy.artistOne,
            yearLabel: copy.year2024,
            tracksLabel: copy.tracksEight,
            qualityLabel: copy.qualityFlac,
            durationLabel: copy.durThirtyTwoMin,
            isNowPlaying: true,
            onTap: () {},
            onMorePressed: () {},
            moreSemanticLabel: copy.moreAction,
          ),
          V2AlbumListRow(
            title: copy.albumTwo,
            artist: copy.artistTwo,
            yearLabel: copy.year2023,
            tracksLabel: copy.tracksTen,
            qualityLabel: copy.qualityMp3,
            durationLabel: copy.durThirtyEightMin,
            selected: true,
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistSection(_GalleryCopy copy) {
    final covers = [
      V2PlaylistCoverRef(name: copy.albumOne),
      V2PlaylistCoverRef(name: copy.albumTwo),
      V2PlaylistCoverRef(name: copy.artistOne),
      V2PlaylistCoverRef(name: copy.artistTwo),
    ];

    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionPlaylists,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s4),
          Wrap(
            spacing: V2Space.s5,
            runSpacing: V2Space.s4,
            children: [
              SizedBox(
                width: 170,
                child: V2PlaylistCard(
                  title: copy.playlistOne,
                  subtitle: copy.tracksTwentyEight,
                  covers: covers,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
              SizedBox(
                width: 170,
                child: V2PlaylistCard(
                  title: copy.playlistSmart,
                  subtitle: copy.tracksEightySix,
                  covers: covers,
                  isSmart: true,
                  smartBadgeLabel: copy.smartBadge,
                  selected: true,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
              SizedBox(
                width: 300,
                child: V2PlaylistCard(
                  title: copy.playlistSmart,
                  subtitle: copy.tracksEightySix,
                  covers: covers,
                  variant: V2PlaylistCardVariant.wide,
                  isSmart: true,
                  smartBadgeLabel: copy.smartBadge,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArtistSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionArtists,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s4),
          Wrap(
            spacing: V2Space.s5,
            runSpacing: V2Space.s4,
            children: [
              SizedBox(
                width: 160,
                child: V2ArtistCard(
                  name: copy.artistOne,
                  subtitle: copy.artistSubtitleOne,
                  shape: V2ArtistCardShape.circle,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
              SizedBox(
                width: 160,
                child: V2ArtistCard(
                  name: copy.artistTwo,
                  subtitle: copy.artistSubtitleTwo,
                  shape: V2ArtistCardShape.circle,
                  selected: true,
                  onTap: () {},
                ),
              ),
              SizedBox(
                width: 160,
                child: V2ArtistCard(
                  name: copy.artistOne,
                  subtitle: copy.artistSubtitleOne,
                  shape: V2ArtistCardShape.square,
                  onTap: () {},
                  onPlayPressed: () {},
                  playSemanticLabel: copy.playAction,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChipsAndTabsSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionChipsTabs,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s3),
          Wrap(
            spacing: V2Space.s2,
            runSpacing: V2Space.s2,
            children: [
              V2Chip(
                label: copy.chipAll,
                selected: _chipSelected,
                showCheckWhenSelected: true,
                count: 184,
                onPressed: () => setState(() => _chipSelected = !_chipSelected),
              ),
              V2Chip(
                label: copy.chipLossless,
                selected: !_chipSelected,
                count: 64,
                onPressed: () => setState(() => _chipSelected = !_chipSelected),
              ),
              V2Chip(
                label: copy.chipDisabled,
                selected: false,
                onPressed: null,
              ),
            ],
          ),
          const SizedBox(height: V2Space.s4),
          V2Tabs<String>(
            value: _activeTab,
            semanticLabel: copy.sectionChipsTabs,
            items: [
              V2TabItem(value: 'tracks', label: copy.sectionTracks, count: 48),
              V2TabItem(value: 'albums', label: copy.sectionAlbums, count: 12),
              V2TabItem(value: 'artists', label: copy.sectionArtists),
            ],
            onChanged: (v) => setState(() => _activeTab = v),
          ),
          const SizedBox(height: V2Space.s4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: V2SegmentedControl<String>(
              value: _segmentValue,
              options: [
                V2SegmentedOption(value: 'grid', label: copy.segGrid),
                V2SegmentedOption(value: 'wide', label: copy.segWide),
                V2SegmentedOption(value: 'list', label: copy.segList),
              ],
              onChanged: (v) => setState(() => _segmentValue = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderAndSeekSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionSliders,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s3),
          V2Slider(
            value: _sliderValue,
            semanticLabel: copy.sliderLabel,
            onChanged: (v) => setState(() => _sliderValue = v),
          ),
          const SizedBox(height: V2Space.s3),
          V2SeekBar(
            progress: _seekProgress,
            showTimeLabels: true,
            position: const Duration(minutes: 1, seconds: 36),
            duration: const Duration(minutes: 4, seconds: 12),
            semanticLabel: copy.seekThinLabel,
            onChanged: (v) => setState(() => _seekProgress = v),
            onSeekEnd: (v) => setState(() => _seekProgress = v),
          ),
          const SizedBox(height: V2Space.s3),
          V2SeekBar(
            progress: _seekProgress,
            thick: true,
            showTimeLabels: true,
            position: const Duration(minutes: 1, seconds: 36),
            duration: const Duration(minutes: 4, seconds: 12),
            semanticLabel: copy.seekThickLabel,
            onChanged: (v) => setState(() => _seekProgress = v),
            onSeekEnd: (v) => setState(() => _seekProgress = v),
          ),
        ],
      ),
    );
  }

  Widget _buildFormControlsSection(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.sectionControls,
            style: V2SectionHeaderStyle.overline,
            showDivider: true,
          ),
          const SizedBox(height: V2Space.s3),
          Wrap(
            spacing: V2Space.s5,
            runSpacing: V2Space.s3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              V2Switch(
                value: _switchValue,
                semanticLabel: copy.switchLabel,
                onChanged: (v) => setState(() => _switchValue = v),
              ),
              V2Checkbox(
                value: _checkboxValue,
                label: copy.checkboxLabel,
                onChanged: (v) => setState(() => _checkboxValue = v),
              ),
              V2Radio<String>(
                value: 'lossless',
                groupValue: _radioValue,
                label: copy.radioOne,
                onChanged: (v) => setState(() => _radioValue = v),
              ),
              V2Radio<String>(
                value: 'all',
                groupValue: _radioValue,
                label: copy.radioTwo,
                onChanged: (v) => setState(() => _radioValue = v),
              ),
              V2Dropdown<String>(
                width: 180,
                value: _dropdownValue,
                semanticLabel: copy.dropdownLabel,
                items: [
                  V2DropdownItem(value: 'year', label: copy.sortYear),
                  V2DropdownItem(value: 'name', label: copy.sortName),
                ],
                onChanged: (v) => setState(() => _dropdownValue = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeaderAndDividerDemo(_GalleryCopy copy) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      padding: const EdgeInsetsDirectional.all(V2Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          V2SectionHeader(
            title: copy.year2024,
            countText: copy.albumsCountText,
            trailing: V2Button(
              label: copy.seeAllAction,
              variant: V2ButtonVariant.ghost,
              size: V2ButtonSize.sm,
              onPressed: () {},
            ),
          ),
          const SizedBox(height: V2Space.s3),
          const V2Divider(),
          const SizedBox(height: V2Space.s3),
          const V2Divider(strong: true, indent: V2Space.s4),
        ],
      ),
    );
  }
}
