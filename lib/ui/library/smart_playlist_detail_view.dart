import 'package:flutter/material.dart';

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../diagnostics/app_logger.dart';
import '../../features/collections/user_collections.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/models.dart';
import '../../library/track_audio_source_mapper.dart';
import '../glass/glass_button.dart';
import '../l10n/app_strings.dart';
import '../l10n/number_format.dart';
import '../settings/settings_store.dart';
import '../shell/app_navigator.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'library_data_cache.dart';
import 'smart_playlist_editor_sheet.dart';
import 'track_table.dart';

/// Detail view for a single [SmartPlaylist], showing dynamically evaluated tracks
/// with play, shuffle, and add-to-queue actions.
class SmartPlaylistDetailView extends StatefulWidget {
  /// Target smart playlist identifier.
  final String smartPlaylistId;

  /// Optional initial smart playlist summary.
  final SmartPlaylist? initialSmartPlaylist;

  /// Collections state coordinator.
  final UserCollections collections;

  /// Audio playback controller.
  final PlaybackController controller;

  /// Persistent settings store.
  final SettingsStore settingsStore;

  /// Navigation coordinator.
  final AppNavigator navigator;

  /// Optional library data cache to refresh when library changes.
  final LibraryDataCache? dataCache;

  /// Creates a [SmartPlaylistDetailView].
  const SmartPlaylistDetailView({
    super.key,
    required this.smartPlaylistId,
    this.initialSmartPlaylist,
    required this.collections,
    required this.controller,
    required this.settingsStore,
    required this.navigator,
    this.dataCache,
  });

  @override
  State<SmartPlaylistDetailView> createState() =>
      _SmartPlaylistDetailViewState();
}

class _SmartPlaylistDetailViewState extends State<SmartPlaylistDetailView> {
  List<Track> _tracks = const [];
  bool _isLoading = true;
  int _evalSeq = 0;
  LibraryDataCache? _activeCache;
  int _lastCacheRevision = -1;

  @override
  void initState() {
    super.initState();
    _loadTracks();
    widget.collections.addListener(_onCollectionsChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cache = widget.dataCache ?? LibraryDataCacheScope.maybeOf(context);
    if (cache != _activeCache) {
      _activeCache?.removeListener(_onCacheChanged);
      _activeCache = cache;
      _activeCache?.addListener(_onCacheChanged);
      _lastCacheRevision = _activeCache?.revision ?? -1;
    }
  }

  @override
  void didUpdateWidget(SmartPlaylistDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collections != widget.collections) {
      oldWidget.collections.removeListener(_onCollectionsChanged);
      widget.collections.addListener(_onCollectionsChanged);
    }
    if (oldWidget.smartPlaylistId != widget.smartPlaylistId) {
      _isLoading = true;
      _loadTracks();
    }
  }

  void _onCollectionsChanged() {
    if (mounted) _loadTracks();
  }

  void _onCacheChanged() {
    final cache = _activeCache;
    if (!mounted || cache == null) return;
    if (cache.revision != _lastCacheRevision) {
      _lastCacheRevision = cache.revision;
      _loadTracks();
    }
  }

  @override
  void dispose() {
    widget.collections.removeListener(_onCollectionsChanged);
    _activeCache?.removeListener(_onCacheChanged);
    super.dispose();
  }

  Future<void> _loadTracks() async {
    final seq = ++_evalSeq;
    try {
      final result =
          await widget.collections.evaluateSmartPlaylist(widget.smartPlaylistId);
      if (!mounted || _evalSeq != seq) return;
      setState(() {
        _tracks = result;
        _isLoading = false;
      });
    } catch (e, st) {
      AppLogger.instance.warn(
        'SmartPlaylistDetail',
        'Failed evaluating smart playlist ${widget.smartPlaylistId}',
        e,
        st,
      );
      if (!mounted || _evalSeq != seq) return;
      setState(() {
        _tracks = const [];
        _isLoading = false;
      });
    }
  }

  Future<void> _play({bool shuffle = false, int startIndex = 0}) async {
    if (_tracks.isEmpty) return;
    final sources = _tracks.map((t) => t.toAudioSource()).toList();
    if (shuffle) {
      await widget.controller.playShuffled(
        sources,
        source: 'smart_playlist',
      );
    } else {
      final safeIndex = startIndex.clamp(0, sources.length - 1);
      await widget.controller.playQueue(
        sources,
        startIndex: safeIndex,
        source: 'smart_playlist',
      );
    }
  }

  Future<void> _addAllToQueue() async {
    if (_tracks.isEmpty) return;
    final sources = _tracks.map((t) => t.toAudioSource()).toList();
    await widget.controller.addToQueue(sources);
  }

  Future<void> _editSmartPlaylist(SmartPlaylist sp) async {
    final saved = await SmartPlaylistEditorSheet.show(
      context,
      collections: widget.collections,
      existing: sp,
    );
    if (saved == true && mounted) {
      await _loadTracks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sp = widget.collections.smartPlaylistById(widget.smartPlaylistId) ??
        widget.initialSmartPlaylist;
    final displayName = sp != null
        ? localizedSmartPlaylistName(context, sp)
        : widget.smartPlaylistId;
    final isInvalid = sp?.hasInvalidRules ?? false;
    final isReadOnly = widget.collections.isReadOnly;

    var totalDurationMs = 0;
    for (final t in _tracks) {
      totalDurationMs += t.durationMs;
    }

    final rows = [
      for (var i = 0; i < _tracks.length; i++)
        TrackTableRow(track: _tracks[i], indexOverride: i),
    ];

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 24, end: 24, top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlassIconButton(
                key: const Key('smart_playlist_detail_back_button'),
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
                style:
                    AppTypography.body.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: AppColors.fillGlass,
                  borderRadius: BorderRadius.circular(AppSpacing.r16),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Icon(
                  isInvalid
                      ? Icons.warning_amber_rounded
                      : Icons.auto_awesome_rounded,
                  size: 48,
                  color: isInvalid ? AppColors.textMuted : AppColors.accentSoft,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    BidiText(
                      displayName,
                      style: AppTypography.display
                          .copyWith(letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isInvalid
                          ? context.t('smartPlaylists.cantLoadRules')
                          : '${context.t('playlist.trackCount', args: {
                              'count':
                                  context.formatCountLocalized(rows.length),
                            })}${totalDurationMs > 0 ? ' • ${context.formatDurationLocalized(Duration(milliseconds: totalDurationMs))}' : ''}',
                      style:
                          AppTypography.body.copyWith(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        GlassPillButton(
                          key: const Key('smart_playlist_play_button'),
                          label: context.t('album.playAlbum'),
                          leadingIcon: Icons.play_arrow,
                          variant: GlassButtonVariant.primary,
                          size: GlassButtonSize.medium,
                          onPressed:
                              rows.isEmpty ? null : () => _play(),
                        ),
                        GlassPillButton(
                          key: const Key('smart_playlist_shuffle_button'),
                          label: context.t('album.shuffleAlbum'),
                          leadingIcon: Icons.shuffle,
                          size: GlassButtonSize.medium,
                          onPressed: rows.isEmpty
                              ? null
                              : () => _play(shuffle: true),
                        ),
                        GlassPillButton(
                          key: const Key('smart_playlist_add_to_queue_button'),
                          label: context.t('smartPlaylists.addToQueue'),
                          leadingIcon: Icons.playlist_add,
                          size: GlassButtonSize.medium,
                          onPressed: rows.isEmpty ? null : _addAllToQueue,
                        ),
                        if (sp != null && !sp.isBuiltIn && !isInvalid && !isReadOnly)
                          GlassPillButton(
                            key: const Key('smart_playlist_edit_button'),
                            label: context.t('smartPlaylists.edit'),
                            leadingIcon: Icons.tune_rounded,
                            size: GlassButtonSize.medium,
                            onPressed: () => _editSmartPlaylist(sp),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : isInvalid
                    ? Center(
                        child: Text(
                          context.t('smartPlaylists.cantLoadRules'),
                          style: AppTypography.body
                              .copyWith(color: AppColors.textMuted),
                        ),
                      )
                    : rows.isEmpty
                        ? Center(
                            child: Text(
                              context.t('smartPlaylists.emptyMatches'),
                              style: AppTypography.body
                                  .copyWith(color: AppColors.textMuted),
                            ),
                          )
                        : StreamBuilder<AudioSource?>(
                            stream: widget.controller.currentStream,
                            initialData: widget.controller.queue.current,
                            builder: (context, trackSnapshot) {
                              final activeSource = trackSnapshot.data;
                              return StreamBuilder<PlaybackState>(
                                stream: widget.controller.stateStream,
                                initialData: widget.controller.currentState,
                                builder: (context, stateSnapshot) {
                                  final isPlaying = stateSnapshot.data ==
                                      PlaybackState.playing;
                                  return TrackTable(
                                    rows: rows,
                                    currentPlayingPath: activeSource?.uri,
                                    isPlaying: isPlaying,
                                    reduceMotion:
                                        widget.settingsStore.settings.reduceMotion,
                                    userCollections: widget.collections,
                                    onPlay: (i, _) => _play(startIndex: i),
                                    controller: widget.controller,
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
}
