import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../library/album_identity.dart';
import '../../library/cover_cache.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/track_audio_source_mapper.dart';
import '../artist_names/artist_name_scope.dart';
import '../glass/glass_button.dart';
import '../l10n/app_strings.dart';
import '../l10n/number_format.dart';
import '../settings/settings_store.dart';
import '../shell/app_navigator.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'library_data_cache.dart';
import 'track_actions_menu.dart';

/// Album detail screen displaying large artwork, metadata header, Play & Shuffle buttons,
/// and full tracklist with currently-playing row animation.
class AlbumDetailView extends StatefulWidget {
  /// The album model summary.
  final AlbumSummary album;

  /// The library storage repository.
  final LibraryRepository repository;

  /// The audio playback controller.
  final PlaybackController controller;

  /// The settings store for checking reduceMotion.
  final SettingsStore settingsStore;

  /// The navigation coordinator.
  final AppNavigator navigator;

  /// Optional in-memory library data cache for automatic refresh after scans.
  final LibraryDataCache? dataCache;

  /// Creates an [AlbumDetailView].
  const AlbumDetailView({
    super.key,
    required this.album,
    required this.repository,
    required this.controller,
    required this.settingsStore,
    required this.navigator,
    this.dataCache,
  });

  @override
  State<AlbumDetailView> createState() => _AlbumDetailViewState();
}

class _AlbumDetailViewState extends State<AlbumDetailView> {
  late AlbumSummary _album;
  List<Track> _tracks = [];
  bool _isLoading = true;
  bool _refreshedFromCache = false;
  int _loadRequestId = 0;
  LibraryDataCache? _activeCache;

  @override
  void initState() {
    super.initState();
    _album = widget.album;
    _loadTracks();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cache = widget.dataCache ?? LibraryDataCacheScope.maybeOf(context);
    if (cache != _activeCache) {
      _activeCache?.removeListener(_onCacheChanged);
      _activeCache = cache;
      _activeCache?.addListener(_onCacheChanged);
    }
  }

  @override
  void didUpdateWidget(AlbumDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataCache != widget.dataCache) {
      final cache = widget.dataCache ?? LibraryDataCacheScope.maybeOf(context);
      if (cache != _activeCache) {
        _activeCache?.removeListener(_onCacheChanged);
        _activeCache = cache;
        _activeCache?.addListener(_onCacheChanged);
      }
    }
    if (AlbumIdentity.forSummary(oldWidget.album) !=
            AlbumIdentity.forSummary(widget.album) ||
        oldWidget.repository != widget.repository) {
      _album = widget.album;
      _refreshedFromCache = false;
      _isLoading = true;
      _loadTracks();
    } else if (oldWidget.album != widget.album) {
      _album = widget.album;
    }
  }

  @override
  void dispose() {
    _activeCache?.removeListener(_onCacheChanged);
    super.dispose();
  }

  void _onCacheChanged() {
    if (!mounted) return;
    _refreshedFromCache = true;
    final cachedAlbums = _activeCache?.albums;
    if (cachedAlbums != null) {
      final targetKey = AlbumIdentity.forSummary(_album);
      AlbumSummary? updated;
      for (final a in cachedAlbums) {
        if (AlbumIdentity.forSummary(a) == targetKey) {
          updated = a;
          break;
        }
      }
      if (updated != null && updated != _album) {
        setState(() {
          _album = updated!;
        });
      }
    }
    _loadTracks();
  }

  AlbumSummary _hydrateSummaryFromTracks(
    AlbumSummary current,
    List<Track> tracks,
  ) {
    if (tracks.isEmpty) return current;

    String? albumArtist = current.albumArtist;
    if (albumArtist == null || albumArtist.trim().isEmpty) {
      for (final t in tracks) {
        if (t.albumArtist != null && t.albumArtist!.trim().isNotEmpty) {
          albumArtist = t.albumArtist!.trim();
          break;
        }
      }
    }

    String? displayArtist = current.displayArtist;
    if (displayArtist == null || displayArtist.trim().isEmpty) {
      if (albumArtist != null && albumArtist.trim().isNotEmpty) {
        displayArtist = albumArtist;
      } else {
        final distinctArtists = tracks
            .map((t) => t.artist?.trim())
            .where((a) => a != null && a.isNotEmpty)
            .cast<String>()
            .toSet();
        if (distinctArtists.length == 1) {
          displayArtist = distinctArtists.first;
        } else if (distinctArtists.length > 1) {
          displayArtist = 'various';
        }
      }
    }

    String? coverKey = current.coverKey;
    if (coverKey == null || coverKey.isEmpty) {
      for (final t in tracks) {
        if (t.coverKey != null && t.coverKey!.isNotEmpty) {
          coverKey = t.coverKey;
          break;
        }
      }
    }

    int? year = current.year;
    if (year == null) {
      for (final t in tracks) {
        if (t.year != null && (year == null || t.year! > year)) {
          year = t.year;
        }
      }
    }

    final trackCount =
        current.trackCount > 0 ? current.trackCount : tracks.length;
    final identityKey = current.identityKey ??
        AlbumIdentity.key(
          album: current.album,
          albumArtist: albumArtist,
          artist: tracks.first.artist,
          trackPath: tracks.first.path,
        );

    return AlbumSummary(
      identityKey: identityKey,
      album: current.album,
      albumArtist: albumArtist,
      displayArtist: displayArtist,
      year: year,
      trackCount: trackCount,
      coverKey: coverKey,
      addedAt: current.addedAt,
    );
  }

  Future<void> _loadTracks() async {
    final reqId = ++_loadRequestId;
    final tracks = await widget.repository.tracksOfAlbum(
      _album.album,
      albumArtist: _album.albumArtist ??
          (_album.displayArtist != 'various' ? _album.displayArtist : null),
      albumKey: _album.identityKey,
    );
    if (mounted && reqId == _loadRequestId) {
      final hydrated = _hydrateSummaryFromTracks(_album, tracks);
      if (!listEquals(_tracks, tracks) || _isLoading || hydrated != _album) {
        setState(() {
          _tracks = tracks;
          _album = hydrated;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _playAlbum({bool shuffle = false, int startIndex = 0}) async {
    if (_tracks.isEmpty) return;
    final sources = _tracks.map((t) => t.toAudioSource()).toList();
    if (shuffle) {
      await widget.controller.playShuffled(sources, source: 'album');
    } else {
      await widget.controller.playQueue(
        sources,
        startIndex: startIndex,
        source: 'album',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = widget.settingsStore.settings.reduceMotion;

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 24, end: 24, top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Back navigation row
          Row(
            children: [
              GlassIconButton(
                key: const Key('album_detail_back_button'),
                icon: Icons.arrow_back,
                matchTextDirection: true,
                tooltip: context.t('common.back'),
                semanticLabel: context.t('common.back'),
                size: GlassButtonSize.small,
                onPressed: () => widget.navigator.goBack(),
              ),
              const SizedBox(width: 8),
              Text(
                context.t('common.back'),
                style: AppTypography.body.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Header: Cover (220) + Title + Artist + Year + Stats + Play / Shuffle buttons
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 220x220 cover
              _buildLargeCover(_album.coverKey),
              const SizedBox(width: 24),

              // Metadata details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    BidiText(
                      _album.album,
                      style: AppTypography.display.copyWith(letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 6),
                    Builder(
                      builder: (context) {
                        final artist = context.displayArtist(
                            _album.displayArtist ?? _album.albumArtist);
                        return BidiText(
                          artist,
                          style: AppTypography.title.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        final displayCount = (_tracks.isNotEmpty ||
                                _refreshedFromCache)
                            ? _tracks.length
                            : _album.trackCount;
                        final countStr = context.formatCountLocalized(displayCount);
                        final yearStr = _album.year != null
                            ? ' • ${context.localizeDigitsText(_album.year.toString())}'
                            : '';
                        final durStr = _tracks.isNotEmpty
                            ? ' • ${context.formatDurationLocalized(Duration(milliseconds: _tracks.fold(0, (sum, t) => sum + t.durationMs)))}'
                            : '';
                        return Text(
                          '$countStr ${context.t('album.tracksCount')}$yearStr$durStr',
                          style: AppTypography.body.copyWith(
                            color: AppColors.textMuted,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    // Play and Shuffle Buttons
                    Row(
                      children: [
                        GlassPillButton(
                          key: const Key('album_play_button'),
                          label: context.t('album.playAlbum'),
                          leadingIcon: Icons.play_arrow,
                          variant: GlassButtonVariant.primary,
                          size: GlassButtonSize.medium,
                          onPressed: _tracks.isEmpty ? null : () => _playAlbum(),
                        ),
                        const SizedBox(width: 12),
                        GlassPillButton(
                          key: const Key('album_shuffle_button'),
                          label: context.t('album.shuffleAlbum'),
                          leadingIcon: Icons.shuffle,
                          size: GlassButtonSize.medium,
                          onPressed: _tracks.isEmpty
                              ? null
                              : () => _playAlbum(shuffle: true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Tracklist
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : StreamBuilder<AudioSource?>(
                    stream: widget.controller.currentStream,
                    initialData: widget.controller.queue.current,
                    builder: (context, trackSnapshot) {
                      final activeSource = trackSnapshot.data;

                      return StreamBuilder<PlaybackState>(
                        stream: widget.controller.stateStream,
                        initialData: widget.controller.currentState,
                        builder: (context, stateSnapshot) {
                          final isPlaying =
                              stateSnapshot.data == PlaybackState.playing;

                          return ListView.builder(
                            key: const Key('album_tracks_list'),
                            padding: const EdgeInsets.only(bottom: 120),
                            itemCount: _tracks.length,
                            itemExtent: 48.0,
                            itemBuilder: (context, index) {
                              final track = _tracks[index];
                              final isCurrent = activeSource != null &&
                                  (activeSource.uri == track.path ||
                                      activeSource.uri == 'file://${track.path}');

                              return TrackActionsMenuAnchor(
                                track: track,
                                controller: widget.controller,
                                onPlay: () => _playAlbum(startIndex: index),
                                builder: (context, menuController) {
                                  return RepaintBoundary(
                                    child: Container(
                                      margin:
                                          const EdgeInsets.symmetric(vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isCurrent
                                            ? AppColors.accentFill
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(
                                            AppSpacing.r10),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(
                                            AppSpacing.r10),
                                        onTap: () =>
                                            _playAlbum(startIndex: index),
                                        onSecondaryTapUp: (details) =>
                                            menuController.open(
                                                position: details.localPosition),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 32,
                                                child: Center(
                                                  child: isCurrent
                                                      ? _AnimatedEqualizerMini(
                                                          isPlaying: isPlaying,
                                                          reduceMotion:
                                                              reduceMotion,
                                                        )
                                                      : Text(
                                                          context
                                                              .localizeDigitsText(
                                                                  '${track.trackNo ?? index + 1}'),
                                                          style: AppTypography
                                                              .caption
                                                              .copyWith(
                                                            color: AppColors
                                                                .textMuted,
                                                          ),
                                                        ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: BidiText(
                                                  track.title ??
                                                      context.t(
                                                          'library.unknownTitle'),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTypography.body
                                                      .copyWith(
                                                    color: isCurrent
                                                        ? AppColors.accent
                                                        : AppColors.text,
                                                    fontWeight: isCurrent
                                                        ? FontWeight.w600
                                                        : FontWeight.w400,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 56,
                                                child: Text(
                                                  context
                                                      .formatDurationLocalized(
                                                          Duration(
                                                              milliseconds:
                                                                  track
                                                                      .durationMs)),
                                                  textAlign: TextAlign.end,
                                                  style: AppTypography.caption
                                                      .copyWith(
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              SizedBox(
                                                width: 32,
                                                child: Center(
                                                  child: IconButton(
                                                    key: Key(
                                                        'album_track_more_button_$index'),
                                                    icon: const Icon(
                                                        Icons.more_horiz,
                                                        size: 18),
                                                    tooltip: context.t(
                                                        'tracks.moreOptions'),
                                                    onPressed: () {
                                                      if (menuController.isOpen) {
                                                        menuController.close();
                                                      } else {
                                                        menuController.open();
                                                      }
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLargeCover(String? coverKey) {
    Widget imageWidget;
    if (coverKey != null && CoverCache.hasCover(coverKey)) {
      final file = File(CoverCache.pathFor(coverKey));
      imageWidget = Image.file(
        file,
        width: 220,
        height: 220,
        fit: BoxFit.cover,
        cacheWidth: 440,
        cacheHeight: 440,
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      );
    } else {
      imageWidget = _buildPlaceholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.r16),
      child: Container(
        width: 220,
        height: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.r16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 18.0,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: imageWidget,
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: 220,
      height: 220,
      decoration: BoxDecoration(
        color: const Color(0xFF22212C),
        borderRadius: BorderRadius.circular(AppSpacing.r16),
      ),
      child: const Center(
        child: Icon(Icons.album, size: 72, color: Colors.white24),
      ),
    );
  }
}

class _AnimatedEqualizerMini extends StatelessWidget {
  final bool isPlaying;
  final bool reduceMotion;

  const _AnimatedEqualizerMini({
    required this.isPlaying,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _bar(8),
        const SizedBox(width: 2),
        _bar(12),
        const SizedBox(width: 2),
        _bar(6),
      ],
    );
  }

  Widget _bar(double height) {
    return Container(
      width: 2.5,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
